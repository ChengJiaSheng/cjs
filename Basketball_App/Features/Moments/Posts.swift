import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct Composer: View {
  @State private var c: Int?
  init(c: Int? = nil) {
    _c = State(initialValue: c)
  }
  @Environment(\.dismiss) var dismiss
  @EnvironmentObject var d: Demo
  @State var caption = ""
  @State var clip: Clip?
  @State var item: PhotosPickerItem?
  @State var game = -1
  @State var loading = false
  @State var failed = false
  private var canPublish: Bool {
    !loading
      && (clip != nil || !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        || game >= 0)
  }
  private func line(_ title: String, _ symbol: String, _ value: String) -> some View {
    HStack {
      Label(title, systemImage: symbol)
      Spacer()
      Text(value).foregroundStyle(.secondary).font(.subheadline)
      Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
    }.frame(minHeight: 44).contentShape(Rectangle())
  }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          HStack(alignment: .top, spacing: 12) {
            Avatar(i: 0, size: 44)
            VStack(alignment: .leading, spacing: 8) {
              Text(names[0]).font(.headline)
              TextField("分享今天的球场故事…", text: $caption, axis: .vertical)
                .lineLimit(3...8)
            }
          }
          if let clip {
            MediaView(clip: clip).frame(height: 242).clipShape(.rect(cornerRadius: 18))
              .overlay(alignment: .topTrailing) {
                ClearSelectionButton(label: "移除素材") {
                  self.clip = nil
                  item = nil
                }.padding(4)
              }
          }
          HStack(spacing: 16) {
            PhotosPicker(selection: $item, matching: .any(of: [.images, .videos])) {
              Label("照片或视频", systemImage: "photo.on.rectangle").frame(minHeight: 44)
            }.font(.subheadline.weight(.medium))
            if loading { ProgressView() }
            Spacer()
            if let c, nearbyCourts.indices.contains(c) {
              Button("用球场示例图") { clip = .sample(c) }.font(.footnote).foregroundStyle(.secondary)
                .frame(minHeight: 44)
            }
          }
          Divider()
          Menu {
            Button("不关联") { c = nil }
            ForEach(courts.filter { $0.city == nil || $0.id == c }) { court in Button(court.name) { c = court.id } }
          } label: {
            line("关联球场", "mappin.and.ellipse", c.map { courts[$0].name } ?? "不关联")
          }.onChange(of: c) {
            game = -1
            if clip?.isCover == true { clip = c.flatMap { nearbyCourts.indices.contains($0) ? .sample($0) : nil } }
          }
          if let c {
            Divider()
            Menu {
              Button("不附加") { game = -1 }
              ForEach(d.openGames(c)) { g in Button(g.title) { game = g.id } }
            } label: {
              line("附上球局", "basketball", game < 0 ? "不附加" : d.games[game].title)
            }
          }
          Text(c == nil ? "不关联球场时，仅在个人空间展示。" : "发布到个人空间和关联球场。")
            .font(.footnote).foregroundStyle(.secondary)
        }.padding(20)
      }.scrollDismissesKeyboard(.interactively)
        .navigationTitle("发动态").navigationBarTitleDisplayMode(.inline).toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("取消", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("发布") {
              d.posts.insert(
                Post(c: c, author: 0, caption: caption, clip: clip, game: game < 0 ? nil : game),
                at: 0)
              if let clip, let c { d.media[c, default: []].append(clip) }
              dismiss()
            }.font(.body.bold()).foregroundStyle(canPublish ? Color.black : Color.secondary)
              .padding(.horizontal, 16).frame(height: 44)
              .background(
                canPublish ? Color.courtYellow : Color.primary.opacity(0.06), in: Capsule()
              )
              .buttonStyle(.plain).disabled(!canPublish)
          }
        }
    }.tint(.primary)
      .onChange(of: item) { _, it in
        guard let it else { return }
        loading = true
        Task {
          defer {
            loading = false
            item = nil
          }
          if it.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }),
            let movie = try? await it.loadTransferable(type: MovieFile.self)
          {
            clip = .video(movie.url)
          } else if let data = try? await it.loadTransferable(type: Data.self),
            let image = UIImage(data: data)
          {
            clip = .pic(image)
          } else {
            failed = true
          }
        }
      }.alert("素材读取失败", isPresented: $failed) { Button("好") {} }
  }
}
struct FieldPost: View {
  let p: Post
  var onCourt = false
  @EnvironmentObject var d: Demo
  @State var large = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        NavigationLink(value: p.c.map { Route.local(p.author, $0) } ?? .player(p.author)) {
          Avatar(i: p.author, size: 40)
          Text(names[p.author]).bold()
        }.buttonStyle(.plain)
        Spacer()
        if !onCourt, let court = p.c {
          NavigationLink(courts[court].name, value: Route.court(court)).font(.caption)
        } else if onCourt {
          Text(p.author == 0 ? "我的动态" : "球场分享").font(.caption).foregroundStyle(.secondary)
        }
      }
      if let clip = p.clip, !onCourt || !clip.isCover {
        Group {
          if case .video(let url) = clip, let poster = p.poster {
            AlbumMovie(url: url, poster: poster)
          } else {
            MediaView(clip: clip)
          }
        }.frame(height: 205).clipped().clipShape(
          RoundedRectangle(cornerRadius: 14)
        )
        .overlay(alignment: .topTrailing) {
          Button(clip.panorama ? "全景" : "放大", systemImage: "arrow.up.left.and.arrow.down.right") {
            large = true
          }.buttonStyle(.glass).padding(8)
        }
        .fullScreenCover(isPresented: $large) {
          ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            MediaView(clip: clip, full: true)
            Button("关闭", systemImage: "xmark") { large = false }.labelStyle(.iconOnly).buttonStyle(
              .glass
            ).controlSize(.large).padding()
          }
        }
      }
      if !p.caption.isEmpty {
        Text(p.caption)
      } else if onCourt && p.clip?.isCover == true {
        Label("分享了球场封面照片", systemImage: "photo")
      }
      if let id = p.game {
        GameRow(g: d.games[id]).buttonStyle(.plain).padding(.horizontal, 12).background(
          .quaternary, in: RoundedRectangle(cornerRadius: 14))
      }
      HStack(spacing: 20) {
        Button("喜欢", systemImage: p.liked ? "heart.fill" : "heart") { d.like(p.id) }.labelStyle(
          .iconOnly
        ).frame(minWidth: 44, minHeight: 44).sensoryFeedback(.selection, trigger: p.liked)
        PostShareButton(post: p)
        if p.author > 0 { NavigationLink("联系球友", value: Route.player(p.author)) }
        Spacer()
        if case .sample = p.clip { Text("示例影像").font(.caption).foregroundStyle(.secondary) }
      }
    }
  }
}

struct PostShareButton: View {
  let post: Post
  var symbol = "paperplane"
  @EnvironmentObject private var demo: Demo
  @State private var sending = false

  var body: some View {
    Menu {
      Button("发送给球友或群聊", systemImage: "bubble.left.and.bubble.right") { sending = true }
      ShareLink(
        item: (post.c.map { courts[$0].name + " · " } ?? "") + names[post.author] + "："
          + post.caption
      ) {
        Label("分享文字", systemImage: "square.and.arrow.up")
      }
    } label: {
      Image(systemName: symbol).frame(width: 44, height: 44).contentShape(Rectangle())
    }.accessibilityLabel("分享动态")
      .sheet(isPresented: $sending) {
        ChatDirectory(mode: .start, heading: "分享动态") { room in
          demo.deliver(.post(post.id), to: room)
          sending = false
        }
      }
  }
}

extension Post {
  var poster: UIImage? {
    switch clip {
    case .pic(let image): image
    case .sample(let id): PhotoLibrary.image("court\(id)", extension: "png")
    case .video(let url):
      PhotoLibrary.image(
        url.deletingPathExtension().lastPathComponent
          .replacingOccurrences(of: "memory", with: "film"), extension: "jpg")
    case nil: nil
    }
  }
}

struct SharedPostTile: View {
  let post: Post
  let sender: Int?
  let tall: Bool
  @EnvironmentObject private var demo: Demo

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      NavigationLink(value: Route.sharedPost(post.id)) {
        VStack(alignment: .leading, spacing: 6) {
          if let clip = post.clip {
            MomentTile(
              moment: CourtMoment(
                clip: clip, author: post.author, title: post.caption,
                poster: post.poster, demo: false), showAuthor: false
            )
            .frame(height: tall ? 204 : 140).clipShape(RoundedRectangle(cornerRadius: 9))
          }
          if !post.caption.isEmpty {
            Text(post.caption).font(.subheadline.weight(.medium)).lineLimit(3)
          } else if let game = post.game {
            Text(demo.games[game].title).font(.subheadline.weight(.medium))
          }
        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(CourtPress()).accessibilityLabel(post.caption.isEmpty ? "查看原帖" : post.caption)
      HStack(spacing: 6) {
        NavigationLink(value: Route.player(post.author)) {
          HStack(spacing: 5) {
            PlayerFace(p: post.author, size: 22)
            Text(demo.playerName(post.author)).font(.caption.weight(.medium))
          }.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel(demo.playerName(post.author) + "的主页")
        if let sender {
          if sender == post.author {
            Text("本人分享").font(.caption).foregroundStyle(.secondary)
          } else {
            NavigationLink(value: Route.player(sender)) {
              Text(demo.playerName(sender) + " 分享").font(.caption).foregroundStyle(.secondary)
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
          }
        }
      }.lineLimit(1).buttonStyle(.plain)
    }
  }
}

struct PostDiscussion: View {
  let id: UUID
  @Binding var reply: String
  @EnvironmentObject private var d: Demo
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        if let post = d.posts.first(where: { $0.id == id }) {
          Text(post.caption)
          ForEach(post.replies.indices, id: \.self) { i in Text(names[0] + "  " + post.replies[i]) }
        }
      }.navigationTitle("回复").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
          HStack {
            TextField("回一句", text: $reply).textFieldStyle(.roundedBorder)
            Button("发送", systemImage: "arrow.up.circle.fill") {
              if let i = d.posts.firstIndex(where: { $0.id == id }) {
                d.posts[i].replies.append(reply)
              }
              reply = ""
              dismiss()
            }.labelStyle(.iconOnly).font(.title).frame(minWidth: 44, minHeight: 44).disabled(
              reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }.padding()
        }
    }.presentationDetents([.medium, .large])
  }
}
