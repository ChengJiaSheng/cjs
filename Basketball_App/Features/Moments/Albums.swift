import AVKit
import SwiftUI

struct AlbumSelection: Identifiable { let id: Int }

struct CourtMoment {
    let clip: Clip
    let author: Int
    let title: String
    let poster: UIImage?
    let demo: Bool
    var kind: String {
        if case .video = clip { return "视频" }
        return clip.panorama ? "全景" : "照片"
    }
    var credit: String {
        guard demo else { return "仅本机可见" }
        return kind == "视频" ? "示例短片 · 照片剪辑" : "AI 示例图"
    }
}

private enum SampleAlbums {
    static func resource(_ name: String, _ ext: String) -> URL? {
        PhotoLibrary.url(name, extension: ext)
    }
    static func image(_ name: String, _ ext: String = "jpg") -> UIImage? {
        PhotoLibrary.image(name, extension: ext)
    }
    static func cover(_ i: Int) -> UIImage? { image("court\(i)", "png") }
    static let all: [[CourtMoment]] = nearbyCourts.map { court in
        let i = court.id
        let cover = Self.cover(i)
        let friends = image("sideline\([0,2,3][i])")
        let detail = image("angle\(i)")
        var items: [CourtMoment] = []
        func photo(_ image: UIImage?, _ author: Int, _ title: String) {
            guard let image else { return }
            items.append(.init(clip: .pic(image), author: author, title: title, poster: image, demo: true))
        }
        photo(friends, [1, 2, 2][i], ["散场前再来一局", "好球！", "坐树下歇会儿"][i])
        photo(cover, [2, 0, 1][i], ["江边的晚场", "周末包了全场", "树荫下的半场"][i])
        if let url = resource("memory\(i)", "mp4") {
            items.append(
                .init(
                    clip: .video(url), author: 1, title: ["滨江这一晚", "周六的球馆", "树下练投"][i],
                    poster: image("film\(i)") ?? cover, demo: true))
        }
        photo(detail, 3, ["灯亮了", "从看台往下看", "一个人的投篮课"][i])
        if i == 0 { photo(image("sideline1"), 2, "沿江两片场") }
        return items
    }
}

extension Demo {
    func moments(at i: Int) -> [CourtMoment] {
        let samples = SampleAlbums.all.indices.contains(i) ? SampleAlbums.all[i] : posts.compactMap { post -> CourtMoment? in
            guard post.c == i, post.author != 0, let clip = post.clip else { return nil }
            return CourtMoment(clip: clip, author: post.author, title: post.noteTitle, poster: post.poster, demo: true)
        }
        let local = (media[i] ?? []).reversed().map { clip -> CourtMoment in
            let poster: UIImage?
            switch clip {
            case .pic(let im): poster = im
            case .sample: poster = SampleAlbums.cover(i)
            case .video: poster = nil
            }
            return CourtMoment(clip: clip, author: 0, title: "我的分享", poster: poster, demo: clip.isCover)
        }
        return local + samples
    }
}

struct MomentTile: View {
    @State private var playerPage=false
    let moment: CourtMoment
    var showAuthor = true
    var showKind = true
    var posterAlignment: Alignment = .center
    var hero = false
    var inBubble = false
    @State private var thumbnail: UIImage?
    var body: some View {
        Color(.secondarySystemFill)
            .overlay(alignment: posterAlignment) {
                if let poster = moment.poster ?? thumbnail {
                    Image(uiImage: poster).resizable().scaledToFill()
                }
            }.clipped()
            .overlay(alignment: .bottomLeading) {
                if showAuthor {
                    HStack(spacing: 6) {
                        Avatar(i: moment.author, size: 24).overlay(Circle().stroke(.white.opacity(0.8))).highPriorityGesture(TapGesture().onEnded{playerPage=true}).sheet(isPresented:$playerPage){Flow{Profile(i:moment.author)}}
                        Text(names[moment.author]).font(.subheadline.bold())
                    }
                    .foregroundStyle(.white).padding(11).frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                }
            }
            .overlay(alignment: inBubble ? .center : .topTrailing) {
                if showKind && moment.kind != "照片" {
                    Image(systemName: moment.clip.panorama ? "pano.fill" : "play.fill")
                        .font(hero ? .title3 : (showAuthor ? .subheadline : .caption2))
                        .foregroundStyle(.white).shadow(color: .black.opacity(0.55), radius: 3)
                        .padding(hero ? 16 : (showAuthor ? 10 : 4))
                }
            }
            .task(id: videoURL) {
                thumbnail = nil
                guard let url = videoURL, moment.poster == nil else { return }
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 850, height: 850)
                if let result = try? await generator.image(at: .zero), !Task.isCancelled {
                    thumbnail = UIImage(cgImage: result.image)
                }
            }
    }
    private var videoURL: URL? {
        if case .video(let url) = moment.clip { return url }
        return nil
    }
}

struct AlbumGrid: View {
    let c: Court
    @EnvironmentObject private var d: Demo
    @Environment(\.dismiss) private var dismiss
    @State private var filter = "全部"
    @State private var compose = false
    @State private var viewer: AlbumSelection?
    private var items: [CourtMoment] { d.moments(at: c.id) }
    private var filtered: [CourtMoment] { items.filter { filter == "全部" || $0.kind == filter } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 2) {
                    HStack(spacing: 24) {
                        ForEach(
                            ["全部", "照片", "视频", "全景"].filter { kind in
                                kind == "全部" || items.contains(where: { $0.kind == kind })
                            }, id: \.self
                        ) { kind in
                            Button {
                                filter = kind
                            } label: {
                                Text(kind).font(.subheadline.weight(filter == kind ? .semibold : .regular))
                                    .foregroundStyle(filter == kind ? Color.primary : Color.secondary)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .overlay(alignment: .bottom) {
                                        if filter == kind { Capsule().frame(width: 18, height: 2) }
                                    }.contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityAddTraits(filter == kind ? .isSelected : [])
                        }
                    }.padding(.bottom, 6)
                    if filtered.isEmpty {
                        ContentUnavailableView("还没有影像", systemImage: "photo")
                    } else {
                        if filtered.count % 2 == 1 { tile(0).aspectRatio(1.65, contentMode: .fit) }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 2), GridItem(.flexible())], spacing: 2)
                        {
                            ForEach(filtered.indices.dropFirst(filtered.count % 2), id: \.self) { i in
                                tile(i).aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                    Text("AI 示例图 · 短片由照片剪辑").font(.caption).foregroundStyle(.secondary).padding(.vertical, 10)
                }
            }
            .navigationTitle(c.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭相册", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("添加影像", systemImage: "plus") { compose = true } }
            }
        }
        .onChange(of: d.media[c.id]?.count) { filter = "全部" }
        .sheet(isPresented: $compose) { Composer(c: c.id) }
        .fullScreenCover(item: $viewer) { selection in
            MomentViewer(items: filtered, initial: selection.id, court: c.name) { _ in }
        }
    }
    private func tile(_ index: Int) -> some View {
        let item = filtered[index]
        return Button {
            viewer = AlbumSelection(id: index)
        } label: {
            MomentTile(moment: item, showAuthor: false, hero: true)
        }.buttonStyle(.plain).accessibilityLabel(item.kind + "，" + item.title)
    }
}

struct MomentViewer: View {
    @State private var playerPage=false
    let items: [CourtMoment]
    let initial: Int
    let court: String
    let onClose: (Int) -> Void
    @State private var selected: Int?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var index: Int { selected ?? initial }
    private var item: CourtMoment { items[index] }
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button{playerPage=true}label:{Avatar(i:item.author,size:38)}.sheet(isPresented:$playerPage){Flow{Profile(i:item.author)}}
                VStack(alignment: .leading, spacing: 3) {
                    Text(names[item.author]).font(.headline)
                    Text(court).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(index+1) / \(items.count)").monospacedDigit().font(.subheadline)
                Button("关闭预览", systemImage: "xmark") {
                    onClose(index)
                    dismiss()
                }
                .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
            }.padding(.horizontal, 16)
            Group {
                // Keep the panorama's horizontal scroll independent of page swipes.
                if item.clip.panorama {
                    page(index).id(index)
                } else {
                    TabView(selection: Binding(get: { index }, set: { selected = $0 })) {
                        ForEach(items.indices, id: \.self) { n in
                            page(n).tag(n)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .frame(maxHeight: .infinity)
            .clipped()
            VStack(spacing: 5) {
                Text(item.title).font(.headline)
                Text((item.clip.panorama ? "左右拖动看全景 · " : "") + item.credit)
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if items.count > 1 { thumbnails }
        }
        .padding(.vertical, 10).tint(.white).background(Color.black.ignoresSafeArea()).preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: index)
    }
    @ViewBuilder
    private func page(_ n: Int) -> some View {
        let clip = items[n].clip
        if clip.panorama && n != index {
            MomentTile(moment: items[n], showAuthor: false)
        } else if case .video(let url) = clip {
            if n == index { MomentMovie(url: url) } else { MomentTile(moment: items[n], showAuthor: false) }
        } else {
            MediaView(clip: clip, full: true)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30).onEnded { value in
                        let delta = value.translation
                        if delta.height > 85 && delta.height > abs(delta.width) * 1.5 {
                            onClose(index)
                            dismiss()
                        }
                    })
        }
    }
    private var thumbnails: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(items.indices, id: \.self) { n in
                        thumb(n)
                    }
                }.padding(.horizontal, 14).containerRelativeFrame(.horizontal, alignment: .center) { length, _ in
                    max(length, CGFloat(items.count) * 60 + 21)
                }
            }.scrollIndicators(.hidden).fixedSize(horizontal: false, vertical: true)
                .onChange(of: index, initial: true) { proxy.scrollTo(index, anchor: .center) }
        }
    }

    private func thumb(_ n: Int) -> some View {
        let selected = n == index
        let border = RoundedRectangle(cornerRadius: 9).strokeBorder(Color.white, lineWidth: selected ? 2 : 0)
        return Button {
            choose(n)
        } label: {
            MomentTile(moment: items[n], showAuthor: false)
                .frame(width: 53, height: 60).clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(border)
        }.buttonStyle(.plain).id(n).accessibilityLabel(items[n].kind + "，" + items[n].title)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private func choose(_ n: Int) {
        guard items.indices.contains(n) else { return }
        withAnimation(reduce ? nil : .easeOut(duration: 0.18)) { selected = n }
    }
}

private struct MomentMovie: View {
    let url: URL
    @State private var player: AVPlayer?
    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player = AVPlayer(url: url)
                player?.play()
            }
            .onDisappear {
                player?.pause()
                player = nil
            }
    }
}
