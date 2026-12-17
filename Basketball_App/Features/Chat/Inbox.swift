import SwiftUI

struct ChatFace: View {
  @EnvironmentObject var d: Demo
  let id: Int
  let size: CGFloat
  var body: some View {
    Group {
      if let p = d.chat.people[id] {
        if p.portrait.hasPrefix("person") {
          Portrait(file: p.portrait, size: size)
        } else if let img = PhotoLibrary.image(p.portrait, extension: "jpg") {
          Image(uiImage: img).resizable().scaledToFill()
        }
      } else if id == 3 {
        ZStack {
          Color(red: 0.04, green: 0.14, blue: 0.26)
          VStack(spacing: 1) {
            Text("西岸").font(.system(size: size * 0.2, weight: .bold))
            Image(systemName: "basketball").font(.system(size: size * 0.4))
          }.foregroundStyle(.white)
        }
      } else {
        Portrait(file: "court" + String(id == 2 ? 0 : 1), size: size)
      }
    }.frame(width: size, height: size).clipShape(Circle())
      .overlay {
        if d.presentAtCourt(id) {
          Circle().stroke(.white, lineWidth: 3)
          Circle().stroke(.green, lineWidth: 1.5)
        }
      }
      .overlay(alignment: .bottomTrailing) {
        if d.presentAtCourt(id) {
          Image(systemName: "basketball.fill").font(.system(size: size * 0.3)).foregroundStyle(
            .green
          ).background(.white, in: Circle()).padding(2).background(.white, in: Circle())
            .accessibilityLabel("正在球场")
        }
      }
  }
}

enum ChatPanel: String, Identifiable {
  case requests = "消息请求"
  case start = "发起聊天"
  case add = "添加球友"
  case create = "创建群聊"
  case groups = "我的群聊"
  case blocked = "黑名单"
  var id: String { rawValue }
}
enum ChatAction: String, Identifiable {

  case block = "拉黑"
  case remove = "删除好友"
  var id: String { rawValue }
}

struct Inbox: View {
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  @State private var contacts = false
  @State private var panel: ChatPanel?
  @State private var offset: CGFloat = 0
  @State private var openRow: Int?
  @State private var query = ""
  private var pinned: [Int] { d.recentChats.filter { d.chat.state($0).pinned } }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 16) {
        tab(false)
        tab(true)
        Spacer()
        Button {
          panel = .requests
        } label: {
          HStack(spacing: -10) {
            if d.chat.requests.isEmpty {
              Image(systemName: "person.crop.circle.badge.clock").font(.title2)
            }
            ForEach(d.chat.requests.prefix(2)) { r in
              ChatFace(id: r.id, size: 32).overlay(Circle().stroke(.background, lineWidth: 2))
            }
          }.overlay(alignment: .topTrailing) {
            if !d.chat.requests.isEmpty {
              Circle().fill(.red).frame(width: 10, height: 10).overlay(
                Circle().stroke(.background, lineWidth: 2))
            }
          }.frame(minWidth: 44, minHeight: 44)
        }.accessibilityLabel("消息请求")
        Menu {
          ForEach([ChatPanel.start, .add, .create]) { item in Button(item.rawValue) { panel = item }
          }
          Divider()
          Button("活动通知") { nav.go(.alerts) }
          Button("黑名单") { panel = .blocked }
        } label: {
          Image(systemName: "plus").font(.title2).frame(width: 44, height: 44)
        }.accessibilityLabel("新增").padding(.leading, -12)
      }.padding(.leading, 22).padding(.trailing, 10).padding(.bottom, 8)
      if contacts { directory } else { timeline }
    }.buttonStyle(.plain).toolbar(.hidden, for: .navigationBar)
      .sheet(item: $panel) { item in
        ChatDirectory(mode: item) { id in
          panel = nil
          nav.go(.thread(id))
        }
      }
      .onChange(of: offset) { openRow = nil }
      .onDisappear { openRow = nil }
  }
  func tab(_ value: Bool) -> some View {
    Button {
      openRow = nil
      contacts = value
      offset = 0
    } label: {
      Text(value ? "联系人" : "最近").font(
        .system(size: contacts == value ? 20 : 17, weight: contacts == value ? .bold : .regular)
      ).foregroundStyle(contacts == value ? .primary : .secondary).frame(height: 48).overlay(
        alignment: .bottom
      ) { if contacts == value { Capsule().fill(brand).frame(width: 32, height: 3) } }
    }
  }
  var timeline: some View {
    let ids = pinned
    let height = CGFloat(ids.count) * 80
    let travel = max(0, height - 68)
    let t = min(1, max(0, offset / max(1, travel)))
    return ScrollView {
      VStack(spacing: 0) {
        Color.clear.frame(height: height)
        ForEach(d.recentChats.filter { !ids.contains($0) }, id: \.self) { id in row(id) }
        if d.recentChats.isEmpty { ContentUnavailableView("暂无最近聊天", systemImage: "bubble.left") }
      }.frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .top) { length, _ in
        max(height + CGFloat(d.recentChats.count - ids.count) * 80, length + travel + 1)
      }
    }.scrollTargetBehavior(PinSnap(distance: travel)).onScrollGeometryChange(for: CGFloat.self) {
      $0.contentOffset.y + $0.contentInsets.top
    } action: { _, y in
      offset = y
    }
    .overlay(alignment: .top) {
      if !ids.isEmpty {
        GeometryReader { geo in
          let step: CGFloat = 60
          ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
              Image(systemName: "pin.fill").foregroundStyle(.secondary).opacity(t).offset(
                x: 22, y: 25)
              ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                row(id, t: t).frame(width: geo.size.width * (1 - t) + 52 * t, height: 80 - 12 * t)
                  .offset(x: (48 + CGFloat(index) * step) * t, y: CGFloat(index) * 80 * (1 - t))
              }
            }.frame(
              width: max(geo.size.width, (48 + CGFloat(ids.count) * step) * t),
              height: height - travel * t, alignment: .topLeading)
          }.scrollDisabled(t < 1).scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
            .background(.background).overlay(alignment: .bottom) {
              Divider().padding(.horizontal, 22)
            }
        }.frame(height: height - travel * t)
      }
    }
  }
  func row(_ id: Int, t: CGFloat = 0, compact: Bool = false) -> some View {
    let flags = d.chat.state(id)
    let size: CGFloat = compact ? 48 : 58 - 12 * t
    let button = Button {
      if openRow != nil {
        withAnimation { openRow = nil }
      } else if compact && d.chat.people[id] != nil {
        nav.go(.player(playerID(id)))
      } else {
        nav.go(.thread(id))
      }
    } label: {
      HStack(spacing: 0) {
        ChatFace(id: id, size: size).overlay(alignment: .topTrailing) {
          if flags.unread { dot(flags).opacity(t) }
        }
        if t < 1 {
          VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
              Text(d.roomTitle(id)).font(.system(size: compact ? 16 : 17, weight: .semibold))
              if flags.pinned && !compact {
                Image(systemName: "pin.fill").rotationEffect(.degrees(40)).font(.caption)
                  .foregroundStyle(.tertiary)
              }
              if flags.muted {
                Image(systemName: "bell.slash").font(.caption).foregroundStyle(.secondary)
              }
              Spacer()
              if !compact && openRow != id {
                Text(d.chat.times[id] ?? "").font(.footnote).foregroundStyle(.secondary)
              }
            }
            if !compact {
              HStack {
                Text(d.preview(id)).font(.system(size: 15)).foregroundStyle(.primary.opacity(0.7))
                Spacer()
                if flags.unread { dot(flags) }
              }
            }
          }.lineLimit(1).padding(.leading, 12).opacity(max(0, 1 - t * 2)).clipped()
        }
      }.padding(.horizontal, 22 * (1 - t)).frame(maxWidth: .infinity, alignment: .leading).frame(
        height: compact ? 64 : 80 - 12 * t
      ).contentShape(Rectangle())
    }.accessibilityIdentifier("room-\(id)").accessibilityLabel(
      d.roomTitle(id) + (flags.unread ? "，未读" : "")
    )
    return Group {
      if compact || t > 0 {
        button
      } else {
        SwipeConversation(id: id, open: $openRow, flags: flags) { button }
      }
    }
  }
  func dot(_ f: ThreadFlags) -> some View {
    Circle().fill(f.muted ? Color.gray : brand).frame(width: 9, height: 9).overlay(
      Circle().stroke(.background, lineWidth: 1))
  }
  var directory: some View {
    let friends = d.chat.relations.friends.sorted()
    let results = (friends + d.chatGroups).filter {
      d.roomTitle($0).localizedCaseInsensitiveContains(query)
    }
    return ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Image(systemName: "magnifyingglass")
          TextField("搜索好友或群聊", text: $query)
        }.padding(10).background(.quaternary, in: RoundedRectangle(cornerRadius: 16)).padding(
          .horizontal, 22)
        if query.isEmpty {
          Button {
            panel = .groups
          } label: {
            HStack {
              Image(systemName: "person.2").font(.title2)
              Text("我的群聊").bold()
              Spacer()
              Text(String(d.chatGroups.count))
              Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(.horizontal, 26).frame(height: 76).contentShape(Rectangle())
          }
          if !d.chat.relations.favorites.isEmpty {
            heading("特别关注")
            ForEach(d.chat.relations.favorites.sorted(), id: \.self) { row($0, compact: true) }
          }
          heading("全部好友")
        }
        ForEach(query.isEmpty ? friends : results, id: \.self) { row($0, compact: true) }
        if !query.isEmpty && results.isEmpty { Text("没有匹配的联系人").padding() }
      }
    }.scrollDismissesKeyboard(.interactively)
  }
  func heading(_ title: String) -> some View {
    Text(title).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 22).padding(
      .vertical, 10)
  }
}

private struct PinSnap: ScrollTargetBehavior {
  let distance: CGFloat
  func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
    guard distance > 0 else { return }
    let y = target.rect.minY
    if y < distance {
      target.rect.origin.y = y < distance * 0.45 ? 0 : distance
    } else if y < distance + 64 {
      target.rect.origin.y = distance
    }
  }
}

private struct SwipeConversation<Content: View>: View {
  @EnvironmentObject var d: Demo
  let id: Int
  @Binding var open: Int?
  let flags: ThreadFlags
  @ViewBuilder var content: () -> Content
  @State private var drag: CGFloat?
  private let width: CGFloat = 228
  private var reveal: CGFloat { drag ?? (open == id ? width : 0) }
  private func pin() {
    d.chat.flags[id, default: .init()].pinned.toggle()
    open = nil
  }
  private func mute() {
    d.chat.flags[id, default: .init()].muted.toggle()
    open = nil
  }
  private func hide() {
    d.chat.flags[id, default: .init()].hidden = true
    d.chat.flags[id]?.pinned = false
    open = nil
  }
  var body: some View {
    content().padding(.trailing, reveal).background(.background)
      .overlay(alignment: .trailing) {
        HStack(spacing: 0) {
          control(flags.pinned ? "取消置顶" : "置顶", flags.pinned ? "pin.slash" : "pin", brand, pin)
          control(
            flags.muted ? "开启提醒" : "免打扰", flags.muted ? "bell" : "bell.slash",
            Color(red: 0.32, green: 0.36, blue: 0.44), mute)
          control("移除", "minus.circle", Color(red: 0.83, green: 0.19, blue: 0.23), hide)
        }.offset(x: width - reveal).allowsHitTesting(open == id).accessibilityHidden(open != id)
      }.clipped()
      .accessibilityAction(named: flags.pinned ? "取消置顶" : "置顶", pin)
      .accessibilityAction(named: flags.muted ? "开启提醒" : "免打扰", mute)
      .accessibilityAction(named: "从最近移除", hide)
      .contentShape(Rectangle())
      .gesture(
        RowPan { pan in
          let dx = pan.translation(in: nil).x
          let distance = min(width, max(0, (open == id ? width : 0) - dx))
          switch pan.state {
          case .began, .changed:
            if open != id { open = nil }
            drag = distance
          case .ended:
            let projected = distance - pan.velocity(in: nil).x * 0.1
            withAnimation(.snappy(duration: 0.24)) {
              open = projected > width * 0.4 ? id : nil
              drag = nil
            }
          default: drag = nil
          }
        })
  }
  func control(_ label: String, _ icon: String, _ color: Color, _ perform: @escaping () -> Void)
    -> some View
  {
    Button {
      withAnimation(.snappy(duration: 0.24)) { perform() }
    } label: {
      VStack(spacing: 5) {
        Image(systemName: icon).font(.system(size: 19, weight: .medium))
        Text(label).font(.system(size: 13, weight: .medium))
      }
      .frame(width: width / 3, height: 80).foregroundStyle(.white).background(color)
      .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
  }
}

private struct RowPan: UIGestureRecognizerRepresentable {
  var handle: (UIPanGestureRecognizer) -> Void
  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
      let v = pan.velocity(in: nil)
      return abs(v.x) > 1.4 * abs(v.y)
    }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
    let pan = UIPanGestureRecognizer()
    pan.delegate = context.coordinator
    return pan
  }
  func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
    handle(recognizer)
  }
}
