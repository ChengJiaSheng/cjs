import AVFoundation
import Photos
import PhotosUI
import SwiftUI

@MainActor final class VoiceSession: ObservableObject {
  @Published var error: String?
  @Published private(set) var started: Date?
  @Published var cancel = false
  private var recorder: AVAudioRecorder?
  private var timeout: Task<Void, Never>?
  private var file: URL?
  func prepare() {
    #if !targetEnvironment(simulator)
      if AVAudioApplication.shared.recordPermission == .undetermined {
        Task {
          if !(await AVAudioApplication.requestRecordPermission()) { error = "请在系统设置中允许使用麦克风。" }
        }
      }
    #endif
  }
  func begin() {
    guard started == nil else { return }
    #if !targetEnvironment(simulator)
      guard AVAudioApplication.shared.recordPermission == .granted else {
        error = "请在系统设置中允许使用麦克风。"
        return
      }
      do {
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try audio.setActive(true)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(
          UUID().uuidString + ".m4a")
        file = url
        let r = try AVAudioRecorder(
          url: url,
          settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24000, AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 48000,
          ])
        recorder = r
        guard r.record() else { throw CocoaError(.fileWriteUnknown) }
      } catch {
        stop()
        self.error = "录音未开始，请检查麦克风。"
        return
      }
    #endif
    started = Date()
    timeout = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(60)) } catch { return }
      self?.stop()
      self?.error = "语音超过 60 秒，未发送。"
    }
  }
  func finish() -> Bubble? {
    defer { stop() }
    guard let started, !cancel else { return nil }
    let length = recorder?.currentTime ?? Date().timeIntervalSince(started)
    guard length >= 0.6 else {
      error = "说话时间太短，请重新录制。"
      return nil
    }
    var data = Data()
    #if !targetEnvironment(simulator)
      guard let recorder, recorder.isRecording, let file else {
        error = "录音中断，未发送。"
        return nil
      }
      recorder.stop()
      guard let audio = try? Data(contentsOf: file), !audio.isEmpty else {
        error = "录音失败，未发送。"
        return nil
      }
      data = audio
    #endif
    return .voice(data, max(1, Int(length.rounded())))
  }
  func stop() {
    timeout?.cancel()
    timeout = nil
    recorder?.stop()
    recorder = nil
    if let file {
      try? FileManager.default.removeItem(at: file)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      self.file = nil
    }
    started = nil
    cancel = false
  }
}

struct HoldToSpeak: View {
  @ObservedObject var session: VoiceSession
  let send: (Bubble) -> Void
  @State private var tracking = false
  @GestureState private var touching = false
  var body: some View {
    Text(session.started == nil ? "按住说话" : session.cancel ? "松开取消" : "松开发送")
      .font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 44)
      .foregroundStyle(session.cancel ? Color.red : Color.primary)
      .contentShape(Rectangle())
      .overlay(alignment: .bottom) {
        if let start = session.started {
          VStack(spacing: 8) {
            TimelineView(.periodic(from: start, by: 0.2)) { clock in
              HStack {
                Image(systemName: "waveform")
                Text("\(max(0,Int(clock.date.timeIntervalSince(start)))) 秒").monospacedDigit()
              }
            }
            Text(session.cancel ? "松开取消" : "上滑取消").font(.caption)
            #if targetEnvironment(simulator)
              Text("模拟录音").font(.caption2)
            #endif
          }.fixedSize().padding(18).foregroundStyle(.white).background(
            session.cancel ? Color.red : Color.black.opacity(0.82),
            in: RoundedRectangle(cornerRadius: 20)
          ).offset(y: -72).allowsHitTesting(false)
        }
      }
      .gesture(
        DragGesture(minimumDistance: 0, coordinateSpace: .global).updating($touching) { _, v, _ in
          v = true
        }
        .onChanged { v in
          if !tracking {
            tracking = true
            session.begin()
          }
          session.cancel = v.translation.height < -54
        }.onEnded { v in
          session.cancel = v.translation.height < -54
          if let audio = session.finish() { send(audio) }
          tracking = false
        }
      )
      .onChange(of: touching) {
        if !touching && tracking {
          session.stop()
          tracking = false
        }
      }
      .onDisappear { session.stop() }
      .sensoryFeedback(.impact(weight: .light), trigger: session.started != nil)
      .sensoryFeedback(.selection, trigger: session.cancel)
      .accessibilityAddTraits(.isButton)
  }
}

struct VoiceNote: View {
  let data: Data
  let duration: Int
  let own: Bool
  @State private var player: AVAudioPlayer?
  @State private var playing = false
  var body: some View {
    Button {
      if playing {
        stop()
        return
      }
      if !data.isEmpty {
        player = try? AVAudioPlayer(data: data)
        guard player?.play() == true else { return }
      }
      playing = true
    } label: {
      HStack(spacing: 10) {
        Image(systemName: playing ? "pause.fill" : "play.fill").font(.footnote)
        Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: playing)
        if data.isEmpty { Text("演示").font(.caption) }
        Text("\(duration)″").monospacedDigit()
      }.padding(.horizontal, 14).frame(height: 44).foregroundStyle(
        own ? Color.white : Color.primary
      ).background(
        own ? brand : Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 16))
    }.accessibilityLabel(playing ? "停止语音" : "播放语音")
      .task(id: playing) {
        guard playing else { return }
        do { try await Task.sleep(for: .seconds(player?.duration ?? Double(duration))) } catch {
          return
        }
        stop()
      }.onDisappear { stop() }
  }
  func stop() {
    player?.stop()
    player = nil
    playing = false
  }
}

struct RecentPhotos: View {
  @Binding var selected: Bubble?
  @State private var images: [Bubble] = []
  @State private var access = false
  @State private var picker: PhotosPickerItem?
  @State private var loading = true
  @State private var failed = false
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 6) {
        if loading { ProgressView().frame(width: 60, height: 66) }
        if access {
          Button("允许显示最近照片") {
            Task {
              _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
              await load()
            }
          }.buttonStyle(.bordered)
        }
        ForEach(images.indices, id: \.self) { idx in
          let item = images[idx]
          Button {
            selected = selected == item ? nil : item
          } label: {
            AttachmentThumbnail(item: item).frame(width: 68, height: 68).clipShape(
              RoundedRectangle(cornerRadius: 10)
            )
            .overlay {
              if selected == item {
                RoundedRectangle(cornerRadius: 10).strokeBorder(brand, lineWidth: 3)
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(
                  .white, brand)
              }
            }
          }.buttonStyle(CourtPress()).accessibilityLabel("最近照片\(idx+1)")
        }
        #if !targetEnvironment(simulator)
          PhotosPicker(selection: $picker, matching: .images) {
            Label("选择照片", systemImage: "photo.badge.plus").padding(12)
          }
        #endif
        if failed { Text("照片暂时无法加载").font(.caption) }
      }
    }.frame(height: 70)
      .task { await load() }
      .task(id: picker) {
        guard let picker else { return }
        if let data = try? await picker.loadTransferable(type: Data.self),
          let img = UIImage(data: data)
        {
          selected = .localPhoto(img)
          images.insert(.localPhoto(img), at: 0)
        } else {
          failed = true
        }
      }
  }
  @MainActor func load() async {
    loading = true
    defer { loading = false }
    #if targetEnvironment(simulator)
      images = [
        .picture("sideline0"), .photo(0), .picture("angle0"), .picture("sideline3"), .photo(2),
        .picture("film0"), .photo(1),
      ]
    #else
      let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
      access = status == .notDetermined
      guard status == .authorized || status == .limited else {
        images = []
        return
      }
      let options = PHFetchOptions()
      options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
      options.fetchLimit = 12
      let assets = PHAsset.fetchAssets(with: .image, options: options)
      images = []
      let request = PHImageRequestOptions()
      request.deliveryMode = .highQualityFormat
      request.resizeMode = .fast
      for index in 0..<assets.count {
        guard !Task.isCancelled else { return }
        let image: UIImage? = await withCheckedContinuation { completion in
          PHImageManager.default().requestImage(
            for: assets.object(at: index), targetSize: CGSize(width: 1024, height: 1024),
            contentMode: .aspectFit, options: request
          ) { img, _ in completion.resume(returning: img) }
        }
        if let image { images.append(.localPhoto(image)) }
      }
    #endif
  }
}
