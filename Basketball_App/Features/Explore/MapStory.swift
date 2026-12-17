import SwiftUI

struct MapStory: View {
  let c: Court
  let point: CGPoint
  let size: CGSize
  let open: Bool
  let lift: CGFloat
  let mode: PinMode
  let paused: Bool
  let isArrivalSite: Bool
  let focused: Bool
  let focus: (Court) -> Void
  let select: (Int?) -> Void
  @EnvironmentObject private var d: Demo
  @EnvironmentObject private var nav: Router
  @Environment(ExploreSession.self) private var state
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @State private var drag: CGFloat = 0
  @State private var page = 0
  @State private var replying = false
  @State private var reply = ""
  @State private var video: AlbumSelection?
  @State private var fresh = false
  @State private var chosen: SignalKind?
  @State private var baseSize: CGSize = .zero
  @State private var summarySize: CGSize = .zero
  private var posts: [Post] { d.posts.filter { $0.c == c.id } }
  private var games: [Session] { d.openGames(c.id) }
  private var current: Post? { posts.indices.contains(page) ? posts[page] : posts.first }
  private var offer: LocalOffer { LocalOffer.samples[c.id] }
  private var kinds: [SignalKind] {
    SignalKind.allCases.filter {
      switch $0 {
      case .post: return !posts.isEmpty
      case .game: return !games.isEmpty
      case .match:
        return !state.offersExpired && (state.deadline == nil || state.suitable(c.id, demo: d))
      }
    }
  }
  private var kind: SignalKind {
    if let chosen, kinds.contains(chosen) { return chosen }
    if state.deadline != nil && kinds.contains(.match) { return .match }
    if current?.time == "刚刚" { return .post }
    if c.id == 1 && kinds.contains(.match) { return .match }
    if c.id == 2 && !games.isEmpty { return .game }
    return kinds.first ?? .post
  }
  private var frame: CGRect {
    var frame = PinInput.card(at: point, in: size)
    if kind != .post {
      let compact: CGFloat = kind == .match ? 356 : 190 + CGFloat(games.count) * 124
      let change = max(0, frame.height - compact)
      if point.y > size.height / 2 { frame.origin.y += change }
      frame.size.height -= change
    }
    return frame
  }
  private var height: CGFloat { frame.height }
  private var rich: Bool { mode == .summary && (focused || !kinds.isEmpty) }
  private var motion: Animation {
    reduce ? .easeOut(duration: 0.14) : .spring(duration: 0.32, bounce: 0.05)
  }
  private var origin: UnitPoint {
    .init(x: (point.x - frame.minX) / frame.width, y: (point.y - frame.minY) / height)
  }
  private var cycling: Bool {
    rich && !paused && state.arrival == nil && state.entryProgress == 0 && !voiceOver && !reduce && phase == .active && posts.count > 1 && kind == .post
  }

  private func show() {
    if !rich {
      focus(c)
    } else if kinds.isEmpty {
      nav.go(.court(c.id))
    } else {
      drag = 0
      select(c.id)
    }
  }
  @ViewBuilder private var artwork: some View {
    if kind == .match {
      Avatar(i: offer.player, size: 58)
    } else if kind == .post, case .pic(let image) = current?.clip {
      Image(uiImage: image).resizable().scaledToFill()
        .frame(width: 58, height: 58).clipShape(Circle())
    } else {
      Portrait(file: "court" + String(c.id), size: 58)
    }
  }

  private var badge: some View {
    MapSignal(kind: kind, post: current, game: games.first, offer: offer)
  }
  private var place: some View {
    VStack(spacing: 1) {
      Text(c.name).font(.subheadline.bold()).lineLimit(1)
      Text(d.pin(c.id)).font(.caption.weight(.medium))
    }.fixedSize().shadow(color: Color(.systemBackground), radius: 1)
      .shadow(color: Color(.systemBackground), radius: 2)
  }

  @ViewBuilder private var marker: some View {
    if rich {
      if !kinds.isEmpty {
        Button(action: show) {
          ZStack {
            badge.id(current?.id).transition(.opacity)
          }
          .onGeometryChange(for: CGSize.self) {
            $0.size
          } action: {
            summarySize = $0
          }
        }.transition(reduce ? .opacity : .offset(y: 16).combined(with: .opacity))
          .position(x: point.x, y: point.y - 65)
      }
      Button(action: show) {
        artwork.contentShape(Circle()).overlay {
          if kind == .post, case .video = current?.clip {
            Image(systemName: "play.fill").font(.caption).foregroundStyle(.white).padding(7)
              .background(.black.opacity(0.48), in: Circle())
          }
        }.overlay(Circle().stroke(.background, lineWidth: 3))
          .overlay { if fresh { NewPostArc() } }
          .overlay(alignment: .bottomTrailing) {
            if isArrivalSite {
              Image(systemName: "mappin").font(.system(size: 13, weight: .bold))
                .foregroundStyle(.black).frame(width: 21, height: 21)
                .background(Color.courtYellow, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
                .offset(x: 3, y: 2).allowsHitTesting(false)
            }
          }
          .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
      }.transition(reduce ? .opacity : .scale(scale: 0.38).combined(with: .opacity))
        .position(point).accessibilityLabel("查看" + c.name + (kinds.isEmpty ? "详情" : kind.rawValue))
      Button(action: show) { place.frame(minHeight: 44) }
        .accessibilityLabel(c.name + "，" + d.scene(c.id))
        .position(x: point.x, y: point.y + 56)
    } else {
      Button(action: show) {
        CourtBall(heat: d.heat(c.id), active: !paused && phase == .active && mode != .hidden,
                  offset: Double(c.id) * 0.73)
          .frame(width: 21, height: 21)
          .frame(width: 44, height: 44).contentShape(Rectangle())
      }.position(x: point.x, y: point.y + lift).accessibilityLabel("聚焦" + c.name).accessibilityValue(d.scene(c.id))
      if mode != .icon && mode != .hidden {
        Button(action: show) {
          Text(c.name).font(.footnote.weight(.medium)).fixedSize()
            .shadow(color: Color(.systemBackground), radius: 1).shadow(
              color: Color(.systemBackground), radius: 2
            )
            .frame(minHeight: 44)
        }.accessibilityLabel("聚焦" + c.name).position(
          x: point.x + (mode == .left ? -1 : 1) * (baseSize.width / 2 + 15), y: point.y + lift)
      }
    }
  }

  private var opened: some View {
    VStack(spacing: 0) {
      HStack(spacing: 7) {
        ForEach(kinds, id: \.self) { item in
          Button {
            chosen = item
          } label: {
            Text(item.rawValue).font(.subheadline.weight(item == kind ? .bold : .regular))
              .foregroundStyle(item == kind ? .primary : .secondary).frame(
                minWidth: 44, minHeight: 44
              )
              .overlay(alignment: .bottom) {
                if item == kind { Capsule().fill(Color.courtYellow).frame(width: 23, height: 3) }
              }
          }
        }
        Spacer()
        Button("收起", systemImage: "xmark") { select(nil) }.labelStyle(.iconOnly).frame(
          width: 44, height: 44)
      }.padding(.leading, 17).padding(.trailing, 3)
      switch kind {
      case .post:
        if let p = current { panel(p) }
      case .game:
        ScrollView {
          VStack(spacing: 12) {
            ForEach(games) { game in ActivityCard(game: game, accent: .primary) }
            NavigationLink("查看球局与报名记录", value: Route.schedule).frame(minHeight: 44)
          }.padding(14)
        }
      case .match:
        ScrollView { OfferPanel(court: c.id).padding(18) }
      }
      Divider()
      HStack {
        Button {
          nav.go(.court(c.id))
        } label: {
          VStack(alignment: .leading, spacing: 3) {
            Text(c.name + " ›").font(.headline)
            Text(d.distance(c.id) + " · " + d.scene(c.id)).font(.caption).foregroundStyle(
              .secondary)
          }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .accessibilityLabel("球场详情，" + c.name)
        if let visit = d.attendance.current, visit.court == c.id {
          VisitClock(start: visit.start).font(.footnote.bold())
          Button("退场") {
            d.leave()
            state.feedback = "已退场"
          }.frame(minWidth: 48, minHeight: 44)
        }
      }.padding(.horizontal, 16).frame(minHeight: 66)
    }.frame(width: frame.width, height: height)
      .background(.background).clipShape(.rect(cornerRadius: 24))
      .shadow(color: .black.opacity(0.17), radius: 12, y: 5)
      .scaleEffect(reduce ? 1 : 1 - drag * 0.85, anchor: origin)
      .opacity(1 - drag).simultaneousGesture(pull)
      .transition(reduce ? .opacity : .scale(scale: 0.18, anchor: origin).combined(with: .opacity))
      .position(x: frame.midX, y: frame.midY)
  }
  var body: some View {
    ZStack(alignment: .topLeading) {
      if open {
        if !frame.contains(point) {
          Circle().fill(Color.courtYellow).frame(width: 11, height: 11)
            .overlay(Circle().stroke(.white, lineWidth: 2)).position(point)
        }
        opened
      } else {
        if lift != 0 {
          Path { p in
            p.move(to: point)
            p.addLine(to: CGPoint(x: point.x, y: point.y + lift))
          }.stroke(.secondary, lineWidth: 1).allowsHitTesting(false)
        }
        Group {
          if isArrivalSite && mode != .hidden {
            Circle().fill(Color.courtYellow)
              .frame(width: rich ? 67 : 28, height: rich ? 67 : 28)
              .position(x: point.x, y: point.y + lift)
              .allowsHitTesting(false)
          }
          marker
        }
        .opacity(isArrivalSite ? max(0, 1 - state.entryProgress * 5) : max(0.24, 1 - state.entryProgress * 2.4))
        if isArrivalSite && mode != .hidden {
          EntryReveal(court: c, center: CGPoint(x: point.x, y: point.y + lift),
                      compact: !rich, total: d.total(c.id), size: size, progress: state.entryProgress)
        }
      }
    }.frame(width: size.width, height: size.height, alignment: .topLeading)
      .buttonStyle(CourtPress()).dynamicTypeSize(...DynamicTypeSize.xLarge)
      .animation(motion, value: chosen)
      .background {
        Text(c.name).font(.footnote.weight(.medium)).fixedSize().hidden()
          .onGeometryChange(for: CGSize.self) {
            $0.size
          } action: {
            baseSize = $0
          }
      }
      .preference(
        key: PinMeasurement.self,
        value: [
          c.id: PinMetrics(
            base: baseSize,
            summary: kinds.isEmpty && !focused
              ? .zero
              : CGSize(
                width: max(138, summarySize.width, baseSize.width + 10),
                height: 174))
        ]
      )
      .opacity(open || mode != .hidden ? 1 : 0)
      .allowsHitTesting(open || mode != .hidden)
      .animation(motion, value: mode)
      .onChange(of: state.matchRevision) { chosen = nil }
      .onChange(of: posts.first?.id) { _, new in
        page = 0
        chosen = nil
        fresh = new != nil
      }
      .task(id: fresh) {
        if fresh {
          try? await Task.sleep(for: .seconds(1))
          if !Task.isCancelled { fresh = false }
        }
      }
      .task(id: cycling) {
        guard cycling else { return }
        while !Task.isCancelled {
          do { try await Task.sleep(for: .seconds(11)) } catch { return }
          if posts.count > 1 {
            withAnimation(.easeInOut(duration: 0.5)) { page = (page + 1) % posts.count }
          }
        }
      }
      .onChange(of: open) { drag = 0 }
      .fullScreenCover(item: $video) { selection in
        if posts.indices.contains(selection.id), let clip = posts[selection.id].clip {
          MediaView(clip: clip, full: true).background(.black)
            .overlay(alignment: .topTrailing) {
              Button("关闭", systemImage: "xmark") { video = nil }.labelStyle(.iconOnly).buttonStyle(
                .glass
              ).controlSize(.large).padding()
            }
        }
      }
      .sheet(isPresented: $replying) { if let p = current { PostDiscussion(id: p.id, reply: $reply) } }
  }

  private var pull: some Gesture {
    DragGesture(minimumDistance: 12, coordinateSpace: .global)
      .onChanged { v in
        guard open else { return }
        if drag > 0 || v.translation.height > abs(v.translation.width) * 1.3 {
          drag = min(0.95, max(0, v.translation.height / (height * 0.66)))
        }
      }.onEnded { v in
        guard open else { return }
        if drag > 0.32 || (drag > 0.08 && v.velocity.height > 700) {
          select(nil)
          return
        }
        withAnimation(reduce ? nil : .spring(duration: 0.28, bounce: 0.04)) { drag = 0 }
      }
  }
  private func panel(_ p: Post) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Button {
          nav.go(.local(p.author, c.id))
        } label: {
          HStack {
            Avatar(i: p.author, size: 34)
            Text(names[p.author]).font(.subheadline.bold())
            Text(p.time).font(.caption).foregroundStyle(.secondary)
          }
        }
        Spacer()
        Button("查看原帖", systemImage: "arrow.up.right") { nav.go(.sharedPost(p.id)) }.labelStyle(
          .iconOnly
        ).frame(width: 44, height: 44)
      }.padding(.leading, 16).padding(.trailing, 4).frame(height: 48)
      TabView(selection: $page) {
        ForEach(Array(posts.enumerated()), id: \.element.id) { idx, item in
          VStack(alignment: .leading, spacing: 8) {
            if !item.caption.isEmpty {
              Text(item.caption).font(.body).lineLimit(item.clip == nil ? 6 : 2).padding(
                .horizontal, 16)
            }
            if case .video(let url) = item.clip {
              Button {
                video = AlbumSelection(id: idx)
              } label: {
                MomentTile(
                  moment: CourtMoment(
                    clip: .video(url), author: item.author, title: item.caption,
                    poster: url.lastPathComponent == "memory0.mp4"
                      ? PhotoLibrary.image("film0", extension: "jpg") : nil,
                    demo: false), showAuthor: false, hero: true, inBubble: true)
              }.accessibilityLabel("播放视频")
            } else if let clip = item.clip {
              MediaView(clip: clip).clipped().contentShape(Rectangle())
                .onTapGesture {
                  if case .video = clip { return }
                  nav.go(.sharedPost(item.id))
                }
            } else {
              Spacer()
              Button(c.name) { nav.go(.court(c.id)) }.padding()
            }
          }.frame(maxWidth: .infinity, alignment: .leading).tag(idx)
        }
      }.tabViewStyle(.page(indexDisplayMode: .never))
        .overlay(alignment: .bottom) {
          HStack(spacing: 4) {
            ForEach(posts.indices, id: \.self) { i in
              Circle().fill(.white.opacity(page == i ? 1 : 0.55)).frame(width: 6, height: 6)
            }
          }.shadow(radius: 2).padding(8).allowsHitTesting(false)
        }
      Button {
        replying = true
      } label: {
        HStack(spacing: 8) {
          if let last = p.replies.last {
            Avatar(i: 0, size: 26).highPriorityGesture(TapGesture().onEnded { nav.go(.player(0)) })
            Text(names[0]).font(CourtStyle.label)
            Text(last).font(.subheadline).lineLimit(1)
          } else {
            Text("说说你的想法").font(.subheadline).foregroundStyle(.secondary)
          }
        }.frame(height: 36)
      }.padding(.horizontal, 16)
      HStack(spacing: 16) {
        Button {
          d.like(p.id)
        } label: {
          Label(String(p.likes + (p.liked ? 1 : 0)), systemImage: p.liked ? "heart.fill" : "heart")
            .foregroundStyle(p.liked ? Color.red : Color.primary)
        }.accessibilityLabel("点赞").sensoryFeedback(.selection, trigger: p.liked)
        Button {
          replying = true
        } label: {
          Label(String(p.replies.count), systemImage: "bubble.left").frame(
            minWidth: 44, minHeight: 44)
        }.accessibilityLabel("回复").accessibilityValue(String(p.replies.count))
        PostShareButton(post: p)
        Spacer()
      }.frame(height: 44).padding(.horizontal, 16).padding(.bottom, 4)
    }.buttonStyle(.plain)
  }
}

extension Post {
  var mapLine: String {
    let line = caption.split(whereSeparator: { "，。、\n".contains($0) }).first.map(String.init) ?? ""
    if line.isEmpty { return "球场影像" }
    if line.count <= 8 { return line }
    if let title = line.components(separatedBy: " · ").first, title.count <= 8 { return title }
    return "分享了新动态"
  }
}
private struct NewPostArc: View {
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var turn = false
  var body: some View {
    Circle().trim(from: 0, to: 0.23).stroke(
      Color.courtYellow, style: StrokeStyle(lineWidth: 2, lineCap: .round)
    )
    .padding(-2).rotationEffect(.degrees(turn ? -22 : -90))
    .onAppear { withAnimation(reduce ? nil : .easeOut(duration: 0.65)) { turn = true } }
  }
}

/// Bounce just the artwork. The court label, connector and touch target stay fixed.
private struct CourtBall: View {
  let heat: CourtHeat
  let active: Bool
  let offset: Double
  @Environment(\.accessibilityReduceMotion) private var reduce

  var body: some View {
    if heat == .quiet || !active || reduce {
      ball(lift: 0)
    } else {
      TimelineView(.animation(minimumInterval: 1 / 30.0)) { tick in
        let period = heat == .busy ? 2.4 : heat == .active ? 4.2 : 6.0
        let t = (tick.date.timeIntervalSinceReferenceDate + offset).truncatingRemainder(dividingBy: period)
        let rebound = heat == .busy && t > 0.52
        let progress = rebound ? (t - 0.52) / 0.36 : t / 0.52
        let lift = max(0, 4 * progress * (1 - progress)) * (rebound ? 0.48 : 1)
        ball(lift: lift)
      }
    }
  }

  private func ball(lift: Double) -> some View {
    let height = heat == .busy ? 8.0 : heat == .active ? 5.0 : 3.0
    return ZStack {
      if heat != .quiet {
        Ellipse().fill(.black.opacity(0.2 - lift * 0.12))
          .frame(width: 12 - lift * 6, height: 2.5).offset(y: 11.5)
      }
      Image(systemName: "basketball")
        .resizable().scaledToFit().frame(width: 19, height: 19)
        .foregroundStyle(heat == .quiet ? Color.primary : .black)
        .background {
          if heat != .quiet {
            Circle().fill(Color.courtYellow.opacity(heat == .busy ? 1 : heat == .active ? 0.65 : 0.32))
          }
        }
        .rotationEffect(.degrees(lift * 24))
        .offset(y: -height * lift)
    }
  }
}
