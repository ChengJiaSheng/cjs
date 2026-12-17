import SwiftUI

struct Conversation: View {
  let i: Int
  var pageActive = true
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  @State private var voiceMode = false
  @StateObject private var voice = VoiceSession()
  @State private var draft = ""
  @State private var quote: String?
  @State private var forward: Line?
  @State private var expanded = false
  @State private var deleting: UUID?
  @State private var selection: Line?
  @State private var copied = false
  @Environment(\.accessibilityReduceMotion) var reduced
  private enum Panel { case basketball, emoji, tools, album }
  @State private var panel: Panel?
  @State private var attachment: Bubble?
  @State private var tool: ChatTool?
  private func toggle(_ next: Panel) {
    voiceMode = false
    focus = false
    withAnimation(reduced ? nil : .snappy(duration: 0.24)) { panel = panel == next ? nil : next }
  }
  private func control(_ name: String, _ symbol: String, _ target: Panel) -> some View {
    let active = panel == target || (target == .tools && panel == .album)
    return Button {
      if target == .tools && panel == .album { toggle(.album) } else { toggle(target) }
    } label: {
      Image(systemName: symbol)
        .font(.system(size: target == .basketball ? 24 : 21, weight: .regular))
        .symbolVariant(.none)
        .foregroundStyle(active ? brand : Color.primary.opacity(0.84))
        .rotationEffect(.degrees(target == .tools && active ? 45 : 0))
        .frame(width: 44, height: 44).contentShape(Rectangle())
    }.buttonStyle(CourtPress()).accessibilityLabel(active ? "收起" + name : name)
  }
  @FocusState private var focus: Bool
  var group: Bool { d.chat.people[i] == nil }
  var stranger: Bool { !group && !d.chat.relations.friends.contains(i) }
  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(spacing: 0) {
          let rows = d.lines(i)
          if !rows.isEmpty {
            Text(d.chat.times[i] ?? "刚刚")
              .font(.caption).foregroundStyle(.secondary)
          }
          ForEach(Array(rows.enumerated()), id: \.element.id) { index, line in
            let continued = index > 0 && rows[index - 1].sender == line.sender
            message(line, continued: continued).padding(.top, continued ? 8 : 22).id(line.id)
          }
          Color.clear.frame(height: 14).id("end")
        }.padding(.horizontal, 16).padding(.top, 16)
      }.defaultScrollAnchor(group ? .bottom : nil, for: .initialOffset).scrollDismissesKeyboard(
        .interactively
      )
      .onChange(of: d.chat.messages[i]?.count) {
        withAnimation { proxy.scrollTo("end", anchor: .bottom) }
      }
      .onScrollGeometryChange(for: CGFloat.self) {
        $0.contentInsets.bottom
      } action: { old, new in
        if new > old && (panel != nil || focus) { proxy.scrollTo("end", anchor: .bottom) }
      }
      .onChange(of: focus) {
        if focus { panel = nil }
        if focus { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
      }
    }
    .background(
      [Color(uiColor: .systemBackground), Color.mint.opacity(0.09), brand.opacity(0.07)][
        d.chat.backgrounds[i] ?? 0]
    )
    .safeAreaInset(edge: .bottom, spacing: 0) {
      VStack(spacing: 0) { composer }.background(.background)
    }
    .allowsHitTesting(selection == nil)
    .overlayPreferenceValue(MessageBounds.self) { bounds in
      GeometryReader { geo in
        if let line = selection, let anchor = bounds[line.id] {
          palette(line, geo[anchor], geo.size)
        }
      }
      .animation(reduced ? .easeOut(duration: 0.12) : .snappy(duration: 0.23), value: selection?.id)
    }
    .overlay(alignment: .top) {
      if copied {
        Label("已复制", systemImage: "checkmark").font(.subheadline).padding(10).background(
          .regularMaterial, in: Capsule()
        ).task {
          try? await Task.sleep(for: .seconds(1))
          copied = false
        }
      }
    }
    .sensoryFeedback(.impact(weight: .light), trigger: selection?.id) { _, next in next != nil }
    .onDisappear {
      selection = nil
      voice.stop()
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
    ) { _ in voice.stop() }
    .onChange(of: focus) { if focus { voiceMode = false } }
    .alert(
      "语音消息",
      isPresented: Binding(get: { voice.error != nil }, set: { if !$0 { voice.error = nil } })
    ) {
      Button("好") {}
    } message: {
      Text(voice.error ?? "")
    }
    .sheet(item: $tool) { choice in
      DemoTool(tool: choice, room: i) { item in
        attachment = item
        panel = nil
        tool = nil
      }
    }
    .onChange(of: selection?.id) { expanded = false }
    .confirmationDialog(
      "仅删除本机这条消息",
      isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
      titleVisibility: .visible, presenting: deleting
    ) { id in
      Button("删除消息", role: .destructive) {
        d.chat.removedLines.insert(id)
        d.chat.savedLines.remove(id)
        d.chat.reactions[id] = nil
      }
    }
    .toolbar {
      if !group {
        ToolbarItem(placement: .principal) {
          Button {
            nav.go(group ? .threadInfo(i) : .player(playerID(i)))
          } label: {
            VStack(spacing: 1) {
              Text(d.roomTitle(i) + (group ? " (\(d.members(i).count+1))" : "")).font(.headline)
                .lineLimit(1)
              if d.presentAtCourt(i) { Text("在滨江公园打球").font(.caption).foregroundStyle(.secondary) }
            }
          }.buttonStyle(.plain).accessibilityIdentifier("thread-title")
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            nav.go(.threadInfo(i))
          } label: {
            Image(systemName: "ellipsis")
          }.accessibilityLabel("聊天详情")
        }
      }
    }
    .onChange(of: pageActive) {
      if !pageActive {
        voice.stop()
        focus = false
        selection = nil
      }
    }
    .onAppear { d.chat.flags[i, default: .init()].unread = false }
    .sheet(item: $forward) { line in
      ChatDirectory(mode: .start) { room in
        d.deliver(line.content, to: room)
        forward = nil
      }
    }

  }
  func react(_ emoji: String, _ line: Line) {
    withAnimation(reduced ? nil : .snappy(duration: 0.22)) {
      d.chat.reactions[line.id] = d.chat.reactions[line.id] == emoji ? nil : emoji
      selection = nil
    }
  }
  func palette(_ line: Line, _ rect: CGRect, _ size: CGSize) -> some View {
    let own = line.sender == 0
    let width = min(344, size.width - 24)
    let above = rect.minY >= 208 || rect.minY > size.height - rect.maxY
    let available = (above ? rect.minY : size.height - rect.maxY) - 16
    let height: CGFloat = expanded ? min(192, max(120, available)) : 120
    let x = own ? size.width - width - 12 : 12
    let y = max(8, min(above ? rect.minY - height - 8 : rect.maxY + 8, size.height - height - 8))
    let options = chatEmoji
    return ZStack(alignment: .topLeading) {
      Color.black.opacity(0.14).ignoresSafeArea()
        .onTapGesture { selection = nil }.accessibilityLabel("关闭操作").accessibilityAddTraits(
          .isButton)
      MessageContent(line: line).frame(width: rect.width, height: rect.height)
        .position(x: rect.midX, y: rect.midY).allowsHitTesting(false)
      VStack(spacing: 0) {
        if !expanded {
          HStack(spacing: 0) {
            action("回复", "arrowshape.turn.up.left.fill") {
              quote = d.playerName(line.sender) + "  " + d.summary(line.content)
              focus = true
            }
            action("复制", "doc.on.doc.fill") {
              UIPasteboard.general.string = d.summary(line.content)
              copied = true
            }
            action("转发", "arrowshape.turn.up.right.fill") { forward = line }
            let saved = d.chat.savedLines.contains(line.id)
            action(saved ? "取消收藏" : "收藏", saved ? "star.slash.fill" : "star.fill") {
              if saved {
                d.chat.savedLines.remove(line.id)
              } else {
                d.chat.savedLines.insert(line.id)
              }
            }
            action("删除", "trash.fill") { deleting = line.id }
          }.padding(.horizontal, 6)
          Color.white.opacity(0.12).frame(height: 0.5).padding(.horizontal, 12)
        }
        ScrollView(.vertical, showsIndicators: false) {
          LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0
          ) {
            ForEach(options.prefix(expanded ? 27 : 6), id: \.self) { emoji in
              Button {
                react(emoji, line)
              } label: {
                Text(emoji).font(.system(size: 25)).frame(width: 38, height: 38)
                  .background(
                    d.chat.reactions[line.id] == emoji ? Color.white.opacity(0.2) : .clear,
                    in: Circle()
                  )
                  .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
              }.accessibilityLabel("回应" + emoji)
            }
            Button {
              withAnimation(reduced ? nil : .snappy(duration: 0.22)) { expanded.toggle() }
            } label: {
              Image(systemName: expanded ? "chevron.up.circle" : "chevron.down.circle").font(
                .system(size: 21)
              ).foregroundStyle(.white.opacity(0.82)).frame(maxWidth: .infinity).frame(height: 44)
                .contentShape(Rectangle())
            }.accessibilityLabel(expanded ? "收起表情" : "更多表情")
          }.padding(.horizontal, 5).padding(.vertical, expanded ? 8 : 5)
        }.scrollBounceBehavior(.basedOnSize)
      }.buttonStyle(.plain).foregroundStyle(.white).frame(width: width, height: height)
        .background(Color(white: 0.22), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 5)
        .offset(x: x, y: y)
        .transition(
          reduced
            ? .opacity
            : .scale(scale: 0.94, anchor: UnitPoint(x: own ? 1 : 0, y: above ? 1 : 0)).combined(
              with: .opacity))
    }.frame(width: size.width, height: size.height, alignment: .topLeading)
  }
  func action(_ title: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
    Button {
      selection = nil
      run()
    } label: {
      VStack(spacing: 6) {
        Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(height: 21)
        Text(title).font(.system(size: 12, weight: .medium))
      }.frame(maxWidth: .infinity).frame(height: 65).contentShape(Rectangle())
    }.accessibilityLabel(title)
  }
  func message(_ line: Line, continued: Bool) -> some View {
    let own = line.sender == 0
    return HStack(alignment: .top, spacing: 8) {
      if own {
        Spacer(minLength: 24)
      } else if continued {
        Color.clear.frame(width: 32, height: 1)
      } else {
        face(line.sender)
      }
      VStack(alignment: own ? .trailing : .leading, spacing: 5) {
        if !continued && group && (d.chat.extras[i]?.showNames ?? true) && !own {
          Text(d.playerName(line.sender)).font(.caption).foregroundStyle(.secondary)
        }
        MessageContent(line: line)
          .anchorPreference(key: MessageBounds.self, value: .bounds) { [line.id: $0] }
          .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.36).onEnded { _ in
              focus = false
              selection = line
            }
          )
          .simultaneousGesture(
            TapGesture(count: 2).onEnded {
              if case .text = line.content { react("👍", line) }
            }
          )
          .accessibilityAction(named: "消息操作") { selection = line }
        if let emoji = d.chat.reactions[line.id] {
          Button(emoji) { react(emoji, line) }.font(.system(size: 17)).padding(.horizontal, 7)
            .padding(.vertical, 3).background(brand.opacity(0.09), in: Capsule()).transition(.scale)
        }
      }
      if own { face(0).opacity(continued ? 0 : 1) } else { Spacer(minLength: 24) }
    }
  }
  func face(_ p: Int) -> some View {
    Button {
      nav.go(.player(p))
    } label: {
      PlayerFace(p: p)
    }.accessibilityLabel(d.playerName(p) + "的主页")
  }
  @ViewBuilder var composer: some View {
    if d.chat.left.contains(i) {
      Text("已退出群聊").padding()
    } else if d.chat.relations.blocked.contains(i) {
      Text("已拉黑，无法发送消息").padding()
    } else if stranger && d.chat.pending.contains(i) {
      Text("已发送消息请求，等待对方接受").padding()
    } else {
      VStack(spacing: 6) {
        if panel == .tools && !stranger { RecentPhotos(selected: $attachment) }
        if panel != .album && panel != .basketball && panel != .tools, let attachment {
          HStack {
            Text(d.summary(attachment)).font(.subheadline).lineLimit(1)
            Spacer()
            ClearSelectionButton(label: "移除附件") { self.attachment = nil }
          }
        }
        if let quote {
          HStack(spacing: 8) {
            Capsule().fill(brand).frame(width: 3, height: 16)
            Text(quote).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 0)
            ClearSelectionButton(label: "取消回复") { self.quote = nil }
          }.padding(.trailing, -7)
        }
        let ready =
          attachment != nil || !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        HStack(alignment: .bottom, spacing: 0) {
          if !stranger { control("篮球分享", "basketball", .basketball) }
          if voiceMode && !stranger {
            HoldToSpeak(session: voice) { send($0) }
            Button {
              voice.stop()
              voiceMode = false
              focus = true
            } label: {
              Image(systemName: "keyboard").font(.system(size: 21)).frame(width: 44, height: 44)
            }.buttonStyle(CourtPress()).accessibilityLabel("切换键盘")
          } else {
            TextField(stranger ? "发送一条消息请求" : "发消息", text: $draft, axis: .vertical)
              .focused($focus).font(.system(size: 16)).lineLimit(1...4)
              .padding(.leading, stranger ? 14 : 4).padding(.vertical, 12)
            if !stranger && !ready {
              Button {
                focus = false
                panel = nil
                voiceMode = true
                voice.prepare()
              } label: {
                Image(systemName: "waveform.circle").font(.system(size: 23)).frame(
                  width: 44, height: 44)
              }.buttonStyle(CourtPress()).accessibilityLabel("切换语音")
            }
            control("表情", "face.smiling", .emoji)
            if ready {
              Button {
                if let attachment {
                  send(attachment)
                  self.attachment = nil
                }
                panel = nil
                if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                  send(.text(draft))
                }
                draft = ""
              } label: {
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 29)).frame(
                  width: 44, height: 44
                ).contentShape(Rectangle())
              }.accessibilityLabel("发送").transition(
                reduced ? .opacity : .scale.combined(with: .opacity))
            }
            if !stranger { control("更多功能", "plus", .tools) }
          }
        }.padding(.horizontal, 4).padding(.vertical, 2)
          .background(
            Color(uiColor: .secondarySystemBackground),
            in: RoundedRectangle(cornerRadius: 25, style: .continuous)
          )
          .animation(reduced ? nil : .snappy(duration: 0.2), value: ready)
      }.padding(.horizontal, 14).padding(.vertical, 7)
      if let panel {
        Group {
          switch panel {
          case .basketball, .album:
            AttachmentTray(
              selected: $attachment, album: panel == .album, host: (i == 2 || i == 3) ? i - 2 : nil
            ).id(panel)
          case .emoji:
            LazyVGrid(
              columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4
            ) {
              ForEach(chatEmoji, id: \.self) { e in
                Button {
                  draft += e
                } label: {
                  Text(e).font(.system(size: 27)).frame(maxWidth: .infinity).frame(height: 44)
                }
              }
              Button {
                if !draft.isEmpty { draft.removeLast() }
              } label: {
                Image(systemName: "delete.left").frame(width: 44, height: 44)
              }.accessibilityLabel("退格")
            }.padding(12)
          case .tools:
            HStack(spacing: 0) {
              ForEach(ChatTool.allCases) { item in
                Button {
                  if item == .album { toggle(.album) } else { tool = item }
                } label: {
                  VStack(spacing: 8) {
                    Image(systemName: item.icon).symbolVariant(.none)
                      .font(.system(size: 24, weight: .regular)).frame(height: 30)
                    Text(item.rawValue).font(.system(size: 13)).foregroundStyle(.secondary)
                  }.frame(maxWidth: .infinity).contentShape(Rectangle())
                }
              }
            }.padding(.horizontal, 12).padding(.vertical, 18)
          }
        }.buttonStyle(.plain).background(.background)
          .transition(reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity))
      }
    }
  }
  func send(_ b: Bubble) {
    if stranger { d.chat.pending.insert(i) }
    d.deliver(b, to: i, quote: quote)
    quote = nil
  }
}

struct MessageContent: View {
  let line: Line
  @EnvironmentObject var d: Demo
  @State private var show = false
  var body: some View {
    let own = line.sender == 0
    Group {
      switch line.content {
      case .voice(let data, let duration): VoiceNote(data: data, duration: duration, own: own)
      case .localPhoto(let img):
        Button {
          show = true
        } label: {
          MediaView(clip: .pic(img)).frame(width: 232, height: 152).clipShape(
            RoundedRectangle(cornerRadius: 15))
        }
        .sheet(isPresented: $show) { MediaView(clip: .pic(img), full: true) }
      case .text(let t):
        VStack(alignment: .leading, spacing: 5) {
          if let q = line.quote {
            Text(q).font(.caption).lineLimit(2).opacity(0.8).padding(.leading, 8).overlay(
              alignment: .leading
            ) { Capsule().frame(width: 2) }
          }
          Text(t).font(.system(size: 16))
        }.foregroundStyle(own ? Color.white : Color.primary).padding(.horizontal, 13).padding(
          .vertical, 10
        ).background(
          own ? brand : Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 16)
        )
      case .profile(let p):
        NavigationLink(value: Route.player(p)) {
          HStack {
            PlayerFace(p: p)
            Text(d.playerName(p))
            Image(systemName: "chevron.right")
          }.padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
        }
      case .game(let g):
        ActivityCard(game: d.games[g]).frame(maxWidth: 380)
      case .picture(let name):
        if let image = PhotoLibrary.image(name, extension: "jpg") {
          Button {
            show = true
          } label: {
            MediaView(clip: .pic(image)).frame(width: 232, height: 128).clipShape(
              RoundedRectangle(cornerRadius: 15))
          }
          .sheet(isPresented: $show) { MediaView(clip: .pic(image), full: true) }
        }
      case .location:
        NavigationLink(value: Route.court(0)) { preview(0, "位置 · 滨江公园东门", "演示位置") }
      case .court(let c):
        NavigationLink(value: Route.court(c)) { preview(c, courts[c].name, courts[c].type) }
      case .post(let id):
        if let p = d.posts.first(where: { $0.id == id }) {
          SharedPostTile(post: p, sender: nil, tall: false).frame(width: 224)
        }
      case .photo(let c), .video(let c):
        Button {
          show = true
        } label: {
          AttachmentThumbnail(item: line.content).frame(width: 232, height: 152).clipShape(
            RoundedRectangle(cornerRadius: 15)
          ).overlay {
            if case .video = line.content {
              Image(systemName: "play.circle.fill").font(.largeTitle).foregroundStyle(.white)
            }
          }
        }.sheet(isPresented: $show) {
          if case .video = line.content,
            let url = PhotoLibrary.url("memory" + String(c), extension: "mp4")
          {
            MediaView(clip: .video(url), full: true)
          } else {
            MediaView(clip: .sample(c), full: true)
          }
        }
      }
    }.buttonStyle(.plain)
  }
  func preview(_ c: Int, _ title: String, _ subtitle: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      MediaView(clip: .sample(c)).frame(height: 108)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.headline).lineLimit(2)
        Text(subtitle).font(.caption).foregroundStyle(.secondary)
      }.padding(12)
    }.frame(width: 240).background(Color(uiColor: .secondarySystemBackground)).clipShape(
      RoundedRectangle(cornerRadius: 14))
  }
}

private struct MessageBounds: PreferenceKey {
  static var defaultValue: [UUID: Anchor<CGRect>] = [:]
  static func reduce(value: inout [UUID: Anchor<CGRect>], nextValue: () -> [UUID: Anchor<CGRect>]) {
    value.merge(nextValue(), uniquingKeysWith: { _, next in next })
  }
}

struct AttachmentThumbnail: View {
  let item: Bubble
  var body: some View {
    switch item {
    case .picture(let file):
      if let img = PhotoLibrary.image(file, extension: "jpg") { MediaView(clip: .pic(img)) }
    case .localPhoto(let img): MediaView(clip: .pic(img))
    case .video(let i):
      if let img = PhotoLibrary.image("film" + String(i), extension: "jpg") {
        GeometryReader { geo in
          Image(uiImage: img).resizable().scaledToFill().frame(
            width: geo.size.width, height: geo.size.height
          ).clipped()
        }
      } else {
        MediaView(clip: .sample(i))
      }
    case .photo(let i): MediaView(clip: .sample(i))
    default: EmptyView()
    }
  }
}

private struct AttachmentTray: View {
  @EnvironmentObject var d: Demo
  @Binding var selected: Bubble?
  let album: Bool
  let host: Int?
  private enum Category: String, CaseIterable {
    case court = "球场"
    case game = "球局"
  }
  @State private var tab = Category.court
  @Namespace private var underline
  private let media: [Bubble] = [.photo(0), .video(1), .photo(2), .video(2), .photo(1), .video(0)]
  var body: some View {
    VStack(spacing: 0) {
      if !album {
        HStack(spacing: 24) {
          ForEach(Category.allCases, id: \.self) { index in
            Button {
              withAnimation(.snappy(duration: 0.2)) {
                tab = index
                selected = nil
              }
            } label: {
              Text(index.rawValue).font(
                .system(size: 16, weight: tab == index ? .semibold : .regular)
              )
              .foregroundStyle(tab == index ? .primary : .secondary).frame(
                minWidth: 44, minHeight: 44
              )
              .overlay(alignment: .bottom) {
                if tab == index {
                  Capsule().fill(brand).frame(width: 20, height: 3).matchedGeometryEffect(
                    id: "active", in: underline)
                }
              }
            }.accessibilityAddTraits(tab == index ? .isSelected : [])
          }
          Spacer(minLength: 0)
          if tab == .game, let host {
            NavigationLink("发起约球", value: Route.privateHost(host)).foregroundStyle(brand).font(
              .subheadline.bold())
          }
        }.padding(.horizontal, 14).padding(.bottom, 10)
      }
      ScrollView(album ? .vertical : .horizontal, showsIndicators: false) {
        if album {
          LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4
          ) {
            ForEach(media.indices, id: \.self) { index in
              let item = media[index]
              Button {
                choose(item)
              } label: {
                AttachmentThumbnail(item: item).frame(height: 110).clipShape(
                  RoundedRectangle(cornerRadius: 10)
                )
                .overlay(alignment: .bottomLeading) {
                  if case .video = item {
                    Image(systemName: "play.fill").font(.caption).foregroundStyle(.white).shadow(
                      radius: 3
                    ).padding(9)
                  }
                }
                .overlay(alignment: .topTrailing) { mark(item).padding(7) }
              }.accessibilityLabel((index % 2 == 0 ? "照片" : "视频") + String(index + 1))
            }
          }.padding(.horizontal, 10)
        } else {
          HStack(spacing: 12) {
            switch tab {
            case .court:
              ForEach(nearbyCourts) { c in row(.court(c.id), c.name, d.distance(c.id) + " · " + c.type, c.id) }
            case .game:
              let games = d.games.filter {
                !d.clubGames.contains($0.id) && !$0.ended && $0.state != "已取消"
              }
              if games.isEmpty { Text("暂无可分享的球局").foregroundStyle(.secondary).padding() }
              ForEach(games) { g in
                row(.game(g.id), g.title, g.time + " · " + courts[g.court].name, g.court)
              }
            }
          }.scrollTargetLayout().padding(.horizontal, 16)
        }
      }.scrollTargetBehavior(.viewAligned).id(tab).frame(height: album ? 224 : 168)
    }.buttonStyle(.plain).padding(.bottom, 6).background(.background)
  }
  func choose(_ b: Bubble) {
    withAnimation(.snappy(duration: 0.18)) { selected = selected == b ? nil : b }
  }
  func mark(_ b: Bubble) -> some View {
    Image(systemName: selected == b ? "checkmark.circle.fill" : "circle")
      .font(.system(size: 21, weight: .medium)).foregroundStyle(selected == b ? brand : Color.white)
      .background(selected == b ? .white : Color.black.opacity(0.16), in: Circle())
      .overlay(Circle().stroke(.white, lineWidth: 1)).shadow(color: .black.opacity(0.16), radius: 2)
  }
  func row(_ b: Bubble, _ title: String, _ subtitle: String, _ court: Int) -> some View {
    Button {
      choose(b)
    } label: {
      ZStack(alignment: .bottomLeading) {
        MediaView(clip: .sample(court))
        LinearGradient(
          colors: [.clear, .black.opacity(0.12), .black.opacity(0.8)], startPoint: .top,
          endPoint: .bottom)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.headline).lineLimit(2)
          Text(subtitle).font(.caption.weight(.medium)).lineLimit(1)
        }.foregroundStyle(.white).padding(14)
      }.frame(width: 210, height: 164)
        .overlay(alignment: .topTrailing) { if selected == b { mark(b).padding(10) } }
        .clipShape(RoundedRectangle(cornerRadius: 19))
        .overlay(
          RoundedRectangle(cornerRadius: 19).strokeBorder(
            selected == b ? brand : Color.clear, lineWidth: 3)
        )
        .accessibilityElement(children: .ignore).accessibilityLabel(title)
        .accessibilityAddTraits(selected == b ? .isSelected : [])
    }
  }
}

private let chatEmoji = [
  "👍", "❤️", "😂", "🔥", "👏", "🏀", "😍", "🥹", "😎", "😅", "🤣", "😮", "😭", "😤", "🤔", "🫡", "🤝", "💪", "🙌",
  "🙏", "👌", "💯", "🎯", "🏆", "⚡️", "👀", "🥳",
]

private enum ChatTool: String, Identifiable, CaseIterable {
  case album = "相册"
  case camera = "相机"
  case call = "语音视频"
  case location = "位置"
  var id: String { rawValue }
  var icon: String {
    switch self {
    case .album: return "photo.on.rectangle"
    case .camera: return "camera"
    case .call: return "video"
    case .location: return "mappin.and.ellipse"
    }
  }
}
private struct DemoTool: View {
  let tool: ChatTool
  let room: Int
  let select: (Bubble) -> Void
  @EnvironmentObject var d: Demo
  @Environment(\.dismiss) var dismiss
  @State private var calling: String?
  var body: some View {
    NavigationStack {
      VStack(spacing: 20) {
        switch tool {
        case .camera:
          MediaView(clip: .sample(2)).frame(height: 220).clipShape(
            RoundedRectangle(cornerRadius: 18))
          Button {
            select(.photo(2))
          } label: {
            Image(systemName: "circle.inset.filled").font(.system(size: 54))
          }.accessibilityLabel("模拟拍照")
        case .call:
          ChatFace(id: room, size: 62)
          Text(d.roomTitle(room)).font(.headline)
          if let calling {
            Text(calling + " · 模拟呼叫中")
            Button {
              dismiss()
            } label: {
              Image(systemName: "phone.down.fill").foregroundStyle(.white).padding(16).background(
                .red, in: Circle())
            }.accessibilityLabel("挂断")
          } else {
            HStack(spacing: 32) {
              Button("语音", systemImage: "phone") { calling = "语音" }
              Button("视频", systemImage: "video") { calling = "视频" }
            }.buttonStyle(.bordered)
          }
        case .location:
          MediaView(clip: .sample(0)).frame(height: 165).clipShape(
            RoundedRectangle(cornerRadius: 16))
          Text("滨江公园东门").font(.headline)
          Button("选择此位置") { select(.location) }.buttonStyle(.borderedProminent)
        case .album: EmptyView()
        }
      }.padding()
        .navigationTitle(tool.rawValue + " · 演示").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("关闭", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
          }
        }
    }.presentationDetents([.medium, .large])
  }
}
