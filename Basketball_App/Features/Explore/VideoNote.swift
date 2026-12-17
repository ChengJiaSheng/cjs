import AVFoundation
import SwiftUI

/// Uses the original post for every action, including replies sent from the map.
struct VideoNote: View {
  let id: UUID
  let url: URL
  let poster: UIImage?
  let close: () -> Void
  @EnvironmentObject private var demo: Demo
  @EnvironmentObject private var nav: Router
  @Environment(\.scenePhase) private var phase
  @State private var player: AVPlayer?
  @State private var duration = 0.0
  @State private var failed = false
  @State private var firstFrame = false
  @State private var paused = false
  @State private var seeking = false
  @State private var replying = false
  @State private var reply = ""

  private var active: Bool {
    !paused && !seeking && !replying && phase == .active && nav.path.isEmpty
  }

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if let post = demo.posts.first(where: { $0.id == id }) {
        playback
        // Keep the cover visible through the zoom while AVPlayer decodes its first frame.
        if let poster, !failed {
          GeometryReader { proxy in
            let size = proxy.size
            let width = max(size.width, size.height * poster.size.width / poster.size.height)
            let focus = SampleFraming(url: url)?.firstCenter ?? 0.5
            Image(uiImage: poster).resizable().scaledToFill()
              .frame(width: width, height: size.height)
              .offset(x: max(size.width - width, min(0, size.width / 2 - width * focus)))
          }.ignoresSafeArea().allowsHitTesting(false)
            .opacity(firstFrame ? 0 : 1)
            .animation(.easeOut(duration: 0.15).delay(0.20), value: firstFrame)
        }
        VStack(spacing: 0) {
          HStack {
            Button(action: close) {
              Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel("返回")
            Spacer()
            Menu {
              Button("查看原帖", systemImage: "arrow.up.right") { nav.go(.sharedPost(id)) }
              Button("球员主页", systemImage: "person") { nav.go(post.authorRoute) }
              if let c = post.c {
                Button("球场详情", systemImage: "mappin") { nav.go(.court(c)) }
              }
            } label: {
              Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel("更多")
          }.font(.title3.weight(.semibold)).padding(.horizontal, 8)
          Spacer(minLength: 0)
          details(post)
          if let player {
            NoteProgress(player: player, duration: duration, running: active, seeking: $seeking)
              .padding(.horizontal, 16)
          }
          actions(post)
        }
        .foregroundStyle(.white).tint(.white).buttonStyle(CourtPress())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .background {
          LinearGradient(stops: [
            .init(color: .black.opacity(0.42), location: 0),
            .init(color: .clear, location: 0.20),
            .init(color: .clear, location: 0.48),
            .init(color: .black.opacity(0.70), location: 0.76),
            .init(color: .black.opacity(0.94), location: 1)
          ], startPoint: .top, endPoint: .bottom)
          .ignoresSafeArea().allowsHitTesting(false)
        }
      }
    }
    .toolbar(.hidden, for: .navigationBar)
    .task(id: url) {
      if let player {
        if active { player.play() }
        return
      }
      let asset = AVURLAsset(url: url)
      guard let length = try? await asset.load(.duration),
            length.seconds.isFinite, length.seconds > 0, !Task.isCancelled else {
        if !Task.isCancelled { failed = true }
        return
      }
      duration = length.seconds
      let item = AVPlayerItem(asset: asset)
      if let framing = SampleFraming(url: url) {
        item.videoComposition = await framing.portrait(asset: asset, duration: length)
      }
      guard !Task.isCancelled else { return }
      let movie = AVPlayer(playerItem: item)
      player = movie
      if active { movie.play() }
    }
    .onChange(of: active) {
      if active { player?.play() } else { player?.pause() }
    }
    .onDisappear { player?.pause() }
    .sheet(isPresented: $replying) { PostDiscussion(id: id, reply: $reply) }
  }

  @ViewBuilder private var playback: some View {
    if failed {
      Label("视频暂时无法播放", systemImage: "video.slash").foregroundStyle(.white)
    } else if let player, let item = player.currentItem {
      Button {
        paused.toggle()
      } label: {
        NoteSurface(player: player) {
          firstFrame = true
        }
          .overlay {
            if paused && !seeking {
              Image(systemName: "play.fill").font(.system(size: 36))
                .foregroundStyle(.white).shadow(radius: 6)
            }
          }.contentShape(Rectangle())
      }
      .buttonStyle(.plain).ignoresSafeArea()
      .accessibilityLabel(paused ? "播放视频" : "暂停视频")
      .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime,
                                                      object: player.currentItem)) { _ in
        guard active else { return }
        player.seek(to: .zero)
        player.play()
      }
      .onReceive(item.publisher(for: \.status).receive(on: RunLoop.main)) { status in
        if status == .failed { failed = true }
      }
    } else if poster == nil {
      ProgressView().tint(.white)
    }
  }

  private func details(_ post: Post) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Button {
        nav.go(post.authorRoute)
      } label: {
        HStack(spacing: 10) {
          Avatar(i: post.author, size: 36)
          VStack(alignment: .leading, spacing: 2) {
            Text(demo.playerName(post.author)).font(.subheadline.bold())
            Text(post.time + (SampleFraming(url: url) != nil ? " · 示例照片剪辑" : ""))
              .font(.caption).foregroundStyle(.white.opacity(0.82))
          }
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.accessibilityLabel(demo.playerName(post.author) + "的主页")
      Text(post.noteTitle).font(.title3.bold()).lineLimit(2)
      if let body = post.caption.split(separator: "\n", maxSplits: 1).dropFirst().first {
        Text(body).font(.body).lineLimit(3).foregroundStyle(.white.opacity(0.94))
      }
      if let court = post.c, let place = post.location(in: demo) {
        Button {
          nav.go(.court(court))
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "mappin")
            Text(place)
            Image(systemName: "chevron.right").font(.caption2)
          }.font(.subheadline).frame(minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel("球场详情，" + courts[court].name)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16)
  }

  private func actions(_ post: Post) -> some View {
    HStack(spacing: 12) {
      Button { replying = true } label: {
        Text("说点什么…").font(.subheadline).foregroundStyle(.white.opacity(0.76))
          .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
          .background(.white.opacity(0.13), in: Capsule()).contentShape(Capsule())
      }.accessibilityLabel("写评论")
      let likes = post.likes + (post.liked ? 1 : 0)
      Button {
        demo.like(id)
      } label: {
        HStack(spacing: 5) {
          Image(systemName: post.liked ? "heart.fill" : "heart")
            .foregroundStyle(post.liked ? Color.red : Color.white)
          Text("\(likes)").font(.subheadline.monospacedDigit())
        }.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }.accessibilityLabel(post.liked ? "取消点赞" : "点赞").accessibilityValue(String(likes))
        .sensoryFeedback(.selection, trigger: post.liked)
      Button { replying = true } label: {
        HStack(spacing: 5) {
          Image(systemName: "bubble.left")
          Text("\(post.replies.count)").font(.subheadline.monospacedDigit())
        }.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }.accessibilityLabel("评论").accessibilityValue(String(post.replies.count))
      PostShareButton(post: post, symbol: "arrowshape.turn.up.right")
    }
    .font(.title2).padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
  }
}

private struct NoteSurface: UIViewRepresentable {
  let player: AVPlayer
  let ready: () -> Void
  final class Surface: UIView {
    var observation: NSKeyValueObservation?
    override class var layerClass: AnyClass { AVPlayerLayer.self }
  }
  func makeUIView(context: Context) -> Surface {
    let view = Surface()
    let layer = view.layer as? AVPlayerLayer
    layer?.videoGravity = .resizeAspectFill
    view.observation = layer?.observe(\.isReadyForDisplay, options: [.new]) { [ready] layer, _ in
      if layer.isReadyForDisplay { DispatchQueue.main.async { ready() } }
    }
    layer?.player = player
    return view
  }
  func updateUIView(_ view: Surface, context: Context) {}
}

private struct NoteProgress: View {
  let player: AVPlayer
  let duration: Double
  let running: Bool
  @Binding var seeking: Bool
  @State private var preview: Double?

  private func seek(_ time: Double) {
    // Keep the last frame playable if a paused scrub reaches the right edge.
    let end = max(0, duration - 1.0 / 600)
    player.seek(to: CMTime(seconds: min(time, end), preferredTimescale: 600),
                toleranceBefore: .zero, toleranceAfter: .zero)
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !running)) { _ in
      let time = preview ?? max(0, min(player.currentTime().seconds, duration))
      HStack(spacing: 12) {
        Text(clipTime(time))
        GeometryReader { geo in
          let width = geo.size.width
          let filled = width * time / duration
          ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.34)).frame(height: seeking ? 5 : 3)
            Capsule().fill(Color.courtYellow).frame(width: filled, height: seeking ? 5 : 3)
            Circle().fill(.white).frame(width: 10, height: 10).offset(x: filled - 5)
          }.frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
              .onChanged { value in
                seeking = true
                let target = min(1, max(0, value.location.x / width)) * duration
                preview = target
                seek(target)
              }
              .onEnded { _ in preview = nil; seeking = false })
        }
        Text(clipTime(duration))
      }.font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.82))
        .frame(height: 44)
        .accessibilityElement(children: .ignore).accessibilityLabel("视频进度")
        .accessibilityValue(clipTime(time) + " / " + clipTime(duration))
        .accessibilityAdjustableAction { direction in
          seek(min(duration, max(0, time + (direction == .increment ? 1 : -1))))
        }
    }
  }
}

/// The bundled landscape montages cut every three seconds. Keep the shooter or hoop
/// in the portrait crop for each shot, without changing the files or imported videos.
struct SampleFraming {
  private let centers: [CGFloat]
  var firstCenter: CGFloat { centers[0] }
  var cover: Alignment { firstCenter > 0.7 ? .trailing : .center }

  init?(url: URL) {
    guard url.deletingLastPathComponent() == Bundle.main.resourceURL?.appendingPathComponent("Photos", isDirectory: true)
    else { return nil }
    switch url.lastPathComponent {
    case "memory0.mp4": centers = [0.33, 0.51, 0.29, 0.60]
    case "memory1.mp4": centers = [0.50, 0.35, 0.34]
    case "memory2.mp4": centers = [0.791, 0.79, 0.32]
    default: return nil
    }
  }

  func portrait(asset: AVAsset, duration: CMTime) async -> AVVideoComposition? {
    guard let track = try? await asset.loadTracks(withMediaType: .video).first,
          let size = try? await track.load(.naturalSize) else { return nil }
    let width = (size.height * 9 / 32).rounded() * 2
    var layer = AVVideoCompositionLayerInstruction.Configuration(assetTrack: track)
    for (index, center) in centers.enumerated() {
      let time = CMTime(value: Int64(index * 3), timescale: 1)
      layer.setTransform(.init(translationX: width / 2 - size.width * center, y: 0), at: time)
    }
    let instruction = AVVideoCompositionInstruction(configuration: .init(
      layerInstructions: [AVVideoCompositionLayerInstruction(configuration: layer)],
      timeRange: .init(start: .zero, duration: duration)))
    return AVVideoComposition(configuration: .init(
      frameDuration: CMTime(value: 1, timescale: 24), instructions: [instruction],
      renderSize: CGSize(width: width, height: size.height)))
  }
}
