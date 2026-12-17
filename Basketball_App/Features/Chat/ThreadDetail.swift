import SwiftUI

struct ThreadDetail: View {
  let i: Int
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  @State private var clear = false
  @State private var expandedMembers = false
  @State private var leave = false
  var preferences: Binding<GroupPreferences> {
    Binding(get: { d.chat.extras[i] ?? .init() }, set: { d.chat.extras[i] = $0 })
  }
  var group: Bool { d.chat.people[i] == nil }
  var admin: Bool { i <= 0 || i == 2 || (i >= 10 && d.hosted.contains(i - 10)) }
  @State private var inviting = false
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    Group {
      if group {
        groupSettings
      } else {
        List {
          Section {
            NavigationLink(value: Route.player(playerID(i))) {
              HStack(spacing: 14) {
                PlayerFace(p: playerID(i), size: 56)
                Text(d.roomTitle(i)).font(.headline)
              }
            }
          }
          Section {
            if d.lines(i).contains(where: { d.chat.savedLines.contains($0.id) }) {
              NavigationLink("收藏的消息", value: Route.savedMessages(i))
            }
            NavigationLink("查找聊天记录", value: Route.searchMessages(i))
          }
          Section {
            muteToggle
            pinToggle
            Picker(
              "聊天背景",
              selection: Binding(
                get: { d.chat.backgrounds[i] ?? 0 }, set: { d.chat.backgrounds[i] = $0 })
            ) {
              Text("默认").tag(0)
              Text("薄荷").tag(1)
              Text("淡紫").tag(2)
            }
          }

          Section { Button("清空聊天记录", role: .destructive) { clear = true } }
        }
      }
    }.navigationTitle(group ? "群设置" : "聊天详情")
      .confirmationDialog("清空本机聊天记录？联系人将保留。", isPresented: $clear, titleVisibility: .visible) {
        Button("清空记录", role: .destructive) { d.chat.clear(i) }
      }
      .confirmationDialog("退出群聊后将不再收到群消息", isPresented: $leave, titleVisibility: .visible) {
        Button("确认退出", role: .destructive) {
          d.chat.left.insert(i)
          if let idx = nav.path.lastIndex(of: .thread(i)) {
            nav.path.removeSubrange(idx...)
          } else {
            nav.path.removeLast()
          }
        }
      }
  }

  private var muteToggle: some View {
    Toggle(
      "消息免打扰",
      isOn: Binding(
        get: { d.chat.state(i).muted }, set: { d.chat.flags[i, default: .init()].muted = $0 }))
  }
  private var pinToggle: some View {
    Toggle(
      "置顶聊天",
      isOn: Binding(
        get: { d.chat.state(i).pinned },
        set: { value in
          if d.chat.state(i).hidden { d.chat.touch(i) }
          d.chat.flags[i, default: .init()].pinned = value
        }))

  }
  private var home: String? {
    if i == 2 || i == 3 { return courts[i - 2].name }
    if d.games.indices.contains(i - 10) { return courts[d.games[i - 10].court].name }
    return nil
  }
  private var groupSettings: some View {
    ScrollView {
      VStack(spacing: 10) {
        block {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text(d.roomTitle(i)).font(.headline)
              if let home {
                Label(home, systemImage: "mappin.circle.fill").font(.subheadline).foregroundStyle(
                  .secondary)
              }
            }
            Spacer()
            Text("\(d.members(i).count+1)人").font(.subheadline).foregroundStyle(.secondary)
          }.padding(.vertical, 11)
          Divider()
          memberGrid
        }
        if admin {
          block {
            NavigationLink {
              Form { TextField("填写群公告", text: preferences.announcement, axis: .vertical) }
                .navigationTitle("群公告管理")
            } label: {
              row("群公告管理")
            }
            Divider()
            NavigationLink {
              Form {
                if d.chat.groups[i] != nil {
                  TextField(
                    "群名称",
                    text: Binding(
                      get: { d.roomTitle(i) },
                      set: { if !$0.isEmpty { d.chat.groups[i]?.title = $0 } }))
                }
                Toggle("允许成员邀请球友", isOn: preferences.invites)
              }.navigationTitle("群管理")
            } label: {
              row("群管理")
            }
          }
        }
        block {
          muteToggle.frame(minHeight: 44)
          Divider()
          pinToggle.frame(minHeight: 44)
          Divider()
          NavigationLink {
            Form { TextField(names[0], text: preferences.nickname) }.navigationTitle("我的群昵称")
          } label: {
            row(
              "我的群昵称",
              value: preferences.wrappedValue.nickname.isEmpty
                ? names[0] : preferences.wrappedValue.nickname)
          }
          Divider()
          Toggle("显示成员昵称", isOn: preferences.showNames).frame(minHeight: 44)
        }.tint(.green)
        block {
          Button {
            clear = true
          } label: {
            row("清空聊天记录")
          }
          Divider()
          Button {
            leave = true
          } label: {
            row("退出群聊").foregroundStyle(.red)
          }
        }
      }.buttonStyle(.plain).padding(.horizontal, 18).padding(.top, 2).padding(.bottom, 8)
    }.background(Color(uiColor: .systemGroupedBackground))
      .sheet(isPresented: $inviting) { InvitePlayers(i: i) }
  }
  private func block<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 0) { content() }.padding(.horizontal, 15)
      .background(
        Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
  }
  private func row(_ title: String, value: String = "") -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(value).foregroundStyle(.secondary).lineLimit(1)
      Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(.secondary)
    }.frame(minHeight: 44).contentShape(Rectangle())
  }
  private var memberGrid: some View {
    let members = [0] + d.members(i).map(playerID)
    let canInvite = admin || preferences.wrappedValue.invites
    let limit = canInvite ? 9 : 10
    let more = members.count - limit
    return VStack(spacing: 0) {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 14)
      {
        ForEach(members.prefix(expandedMembers ? members.count : limit), id: \.self) { p in
          let name =
            p == 0 && !preferences.wrappedValue.nickname.isEmpty
            ? preferences.wrappedValue.nickname : d.playerName(p)
          Button {
            nav.go(.player(p))
          } label: {
            VStack(spacing: 5) {
              PlayerFace(p: p, size: 46)
              Text(name).font(.subheadline).lineLimit(1)
            }
          }.accessibilityLabel(name + "的主页").transition(.opacity)
        }
        if canInvite {
          Button {
            inviting = true
          } label: {
            VStack(spacing: 5) {
              Image(systemName: "plus").font(.system(size: 22, weight: .light)).frame(
                width: 46, height: 46
              )
              .overlay(Circle().stroke(.tertiary, lineWidth: 1))
              Text("邀请").font(.subheadline)
            }.foregroundStyle(.secondary)
          }.accessibilityLabel("邀请球友")
        }
      }.padding(.top, 12).padding(.bottom, more > 0 ? 2 : 14)
      if more > 0 {
        Button {
          withAnimation(reduced ? nil : .snappy(duration: 0.28)) { expandedMembers.toggle() }
        } label: {
          HStack(spacing: 5) {
            Text(expandedMembers ? "收起" : "展开其余 \(more) 人")
            Image(systemName: "chevron.down").font(.caption).rotationEffect(
              .degrees(expandedMembers ? 180 : 0))
          }.foregroundStyle(.secondary).font(.subheadline).frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }.accessibilityLabel(expandedMembers ? "收起" : "展开其余 \(more) 人")
      }
    }
  }
}
private struct InvitePlayers: View {
  let i: Int
  @EnvironmentObject var d: Demo
  @Environment(\.dismiss) var dismiss
  @State private var selected = Set<Int>()
  var body: some View {
    let candidates = d.chat.relations.friends.subtracting(d.members(i)).sorted()
    NavigationStack {
      List {
        if candidates.isEmpty { Text("暂无可邀请的好友").foregroundStyle(.secondary) }
        ForEach(candidates, id: \.self) { id in
          Button {
            if !selected.insert(id).inserted { selected.remove(id) }
          } label: {
            HStack(spacing: 12) {
              ChatFace(id: id, size: 40)
              Text(d.roomTitle(id))
              Spacer()
              Image(systemName: selected.contains(id) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selected.contains(id) ? brand : Color.secondary)
            }.contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel(d.roomTitle(id)).accessibilityAddTraits(
            selected.contains(id) ? .isSelected : [])
        }
      }.navigationTitle("邀请球友").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("关闭", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("邀请") {
              d.chat.extras[i, default: .init()].invited.formUnion(selected)
              dismiss()
            }.disabled(selected.isEmpty)
          }
        }
    }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
  }
}
struct MessageHistory: View {
  let i: Int
  let savedOnly: Bool
  @EnvironmentObject var d: Demo
  @State private var query = ""

  var body: some View {
    VStack {
      if !savedOnly {
        TextField("搜索聊天记录", text: $query).padding(12).background(
          .quaternary, in: RoundedRectangle(cornerRadius: 14)
        ).padding(.horizontal)
      }
      ScrollView {
        let items = d.lines(i).filter { line in
          if savedOnly { return d.chat.savedLines.contains(line.id) }
          return query.isEmpty || d.summary(line.content).localizedCaseInsensitiveContains(query)
        }
        if items.isEmpty {
          ContentUnavailableView(savedOnly ? "暂无收藏的消息" : "没有匹配的记录", systemImage: "bubble.left")
        }
        LazyVStack(spacing: 14) { ForEach(items) { MessageContent(line: $0) } }.padding()
      }
    }.navigationTitle(savedOnly ? "收藏的消息" : "查找聊天记录")
  }
}
