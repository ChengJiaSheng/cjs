import AVKit
import PhotosUI
import SwiftUI

struct GroupPhoto: Identifiable {
    let id = UUID()
    let date: Date
    let image: UIImage
    var movie: URL?
    var seconds: Int?

    static func load(_ item: PhotosPickerItem, date: Date) async throws -> GroupPhoto {
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }),
           let file = try await item.loadTransferable(type: MovieFile.self) {
            let asset = AVURLAsset(url: file.url)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite else { throw CocoaError(.fileReadCorruptFile) }
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 720, height: 720)
            // Skip the opening fade without seeking past the end of a short clip.
            generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 12)
            generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 12)
            let time = CMTime(seconds: min(1, duration / 3), preferredTimescale: 600)
            let frame = try await generator.image(at: time)
            return GroupPhoto(date: date, image: UIImage(cgImage: frame.image), movie: file.url,
                              seconds: max(1, Int(duration.rounded())))
        }
        guard let data = try await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
        return GroupPhoto(date: date, image: image)
    }

    static func samples() -> [GroupPhoto] {
        let days = [["sideline2", "film0", "angle0", "court2", "sideline0"],
                    ["court0", "angle2", "film2", "sideline3"],
                    ["angle1", "court1", "film1", "sideline1"]]
        return days.enumerated().flatMap { offset, names in
            let day = Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
            return names.compactMap { name -> GroupPhoto? in
                guard let image = PhotoLibrary.image(name, extension: name.hasPrefix("court") ? "png" : "jpg")
                    else { return nil }
                if name.hasPrefix("film"), let url = PhotoLibrary.url("memory" + name.suffix(1), extension: "mp4") {
                    return GroupPhoto(date: day, image: image, movie: url, seconds: name == "film0" ? 12 : 9)
                }
                return GroupPhoto(date: day, image: image)
            }
        }
    }
}

struct GroupAlbumLink: View {
    let room: Int
    @EnvironmentObject private var demo: Demo

    var body: some View {
        let items = demo.groupAlbums[room] ?? []
        NavigationLink(value: Route.groupAlbum(room)) {
            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text("群相册").font(.title3.bold())
                    Spacer()
                    Text("\(items.count)").font(.subheadline).foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption.weight(.medium)).foregroundStyle(.tertiary)
                }
                if !items.isEmpty {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 4), spacing: 0) {
                        ForEach(items.prefix(4)) { item in AlbumTile(item: item) }
                    }.clipShape(RoundedRectangle(cornerRadius: 9))
                }
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(CourtPress()).accessibilityLabel("群相册").accessibilityValue("\(items.count) 项")
    }
}

private struct AlbumTile: View {
    let item: GroupPhoto
    var body: some View {
        Color.clear.aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(uiImage: item.image).resizable().scaledToFill()
            }.clipped()
            .overlay(alignment: .bottomTrailing) {
                if let seconds = item.seconds {
                    LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 40)
                    Label(String(format: "%d:%02d", seconds / 60, seconds % 60), systemImage: "play.fill")
                        .font(.caption2.monospacedDigit().weight(.semibold)).foregroundStyle(.white).padding(6)
                }
            }.contentShape(Rectangle())
    }
}

struct GroupAlbum: View {
    let room: Int
    @EnvironmentObject private var demo: Demo
    @State private var selection: [PhotosPickerItem] = []
    @State private var loading = false
    @State private var failed = false
    @State private var preview: AlbumSelection?
    @State private var lastViewed: UUID?
    private var items: [GroupPhoto] { demo.groupAlbums[room] ?? [] }

    private func title(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        return date.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))
    }

    var body: some View {
        let sections = Dictionary(grouping: items.indices) { Calendar.current.startOfDay(for: items[$0].date) }
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                    ForEach(sections.keys.sorted(by: >), id: \.self) { date in
                        Section {
                            ForEach(sections[date] ?? [], id: \.self) { index in
                                let item = items[index]
                                Button {
                                    lastViewed = item.id
                                    preview = AlbumSelection(id: index)
                                } label: { AlbumTile(item: item) }
                                .buttonStyle(CourtPress())
                                .accessibilityLabel("\(item.movie == nil ? "照片" : "视频") \(index + 1)")
                                .id(item.id)
                            }
                        } header: {
                            Text(title(date)).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 8)
                        }
                    }
                }.padding(.bottom, 16)
            }
            .overlay {
                if items.isEmpty && !loading {
                    ContentUnavailableView("群相册还是空的", systemImage: "photo.on.rectangle",
                                           description: Text("点右上角的加号，上传照片或视频。"))
                }
            }
            .fullScreenCover(item: $preview, onDismiss: {
                if let lastViewed { proxy.scrollTo(lastViewed) }
            }) { start in
                AlbumViewer(items: items, start: start.id) { lastViewed = $0 }
            }
            .task(id: selection) {
                guard !selection.isEmpty else { return }
                loading = true
                defer { loading = false; selection = [] }
                var batch = [GroupPhoto]()
                let date = Date()
                for item in selection {
                    do { batch.append(try await GroupPhoto.load(item, date: date)) }
                    catch { failed = true }
                    if Task.isCancelled { return }
                }
                guard let first = batch.first else { return }
                demo.groupAlbums[room, default: []].insert(contentsOf: batch, at: 0)
                proxy.scrollTo(first.id)
            }
        }.navigationTitle("群相册")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if loading { ProgressView() }
                else {
                    PhotosPicker(selection: $selection, selectionBehavior: .ordered, matching: .any(of: [.images, .videos])) {
                        Image(systemName: "plus").frame(width: 44, height: 44)
                    }.accessibilityLabel("添加照片或视频")
                }
            }
        }
        .alert("部分照片或视频无法读取", isPresented: $failed) { Button("好") {} }
    }
}
