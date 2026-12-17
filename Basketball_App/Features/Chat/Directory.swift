import SwiftUI

struct ChatDirectory: View {
  @EnvironmentObject var d: Demo
  @Environment(\.dismiss) var dismiss
  let mode: ChatPanel
  var heading: String? = nil
  let open: (Int) -> Void
  @State private var profile: Int?
  @State private var query = ""
  @State private var selected = Set<Int>()
  @State private var title = ""
  var ids: [Int] {
    let friends = d.chat.relations.friends.sorted()
    switch mode {
    case .requests: return d.chat.requests.map(\.id)
    case .groups: return d.chatGroups
    case .blocked: return d.chat.relations.blocked.sorted()
    case .add:
      return d.chat.people.keys.filter {
        !friends.contains($0) && !d.chat.relations.blocked.contains($0)
      }.sorted()
    case .start: return friends + d.chatGroups
    case .create: return friends
    }
  }
  var body: some View {
    NavigationStack {
      List {
        if mode == .create { TextField("群聊名称（可选）", text: $title) }
        if mode != .requests && !ids.isEmpty { TextField("搜索", text: $query) }
        if ids.isEmpty { Text(mode == .requests ? "暂无消息请求" : "暂无联系人").foregroundStyle(.secondary) }
        ForEach(
          ids.filter { query.isEmpty || d.roomTitle($0).localizedCaseInsensitiveContains(query) },
          id: \.self
        ) { id in
          HStack(alignment: .top, spacing: 12) {
            if d.chat.people[id] != nil {
              Button {
                profile = playerID(id)
              } label: {
                ChatFace(id: id, size: 48)
              }.buttonStyle(.borderless)
            } else {
              ChatFace(id: id, size: 48)
            }
            VStack(alignment: .leading, spacing: 6) {
              Text(d.roomTitle(id)).font(.headline)
              if let r = d.chat.requests.first(where: { $0.id == id }), mode == .requests {
                Text(r.reason).font(.footnote).foregroundStyle(.secondary)
                Text(d.preview(id))
                HStack {
                  Button("接受") { d.chat.add(id) }.buttonStyle(.borderedProminent)
                  Button("忽略") { d.chat.requests.removeAll { $0.id == id } }.buttonStyle(.bordered)
                }.padding(.top, 4)
              }
            }
            Spacer()
            if mode == .create {
              Image(systemName: selected.contains(id) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(brand)
            }
            if mode == .blocked { Button("解除拉黑") { d.chat.relations.blocked.remove(id) } }
            if mode == .add { Button("添加") { d.chat.add(id) } }
          }.contentShape(Rectangle()).onTapGesture {
            switch mode {
            case .groups, .start: open(id)
            case .create: if !selected.insert(id).inserted { selected.remove(id) }
            default: break
            }
          }
        }
      }.sheet(isPresented: Binding(get: { profile != nil }, set: { if !$0 { profile = nil } })) {
        if let profile { Flow { Profile(i: profile) } }
      }.navigationTitle(heading ?? mode.rawValue).navigationBarTitleDisplayMode(.inline).toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("关闭", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly) }
        if mode == .create {
          ToolbarItem(placement: .confirmationAction) {
            Button("创建") {
              let id = min(0, d.chat.groups.keys.min() ?? 0) - 1
              let names = selected.sorted().map { d.roomTitle($0) }.joined(separator: "、")
              d.chat.groups[id] = ChatGroup(title: title.isEmpty ? names : title, members: selected)
              d.chat.touch(id)
              open(id)
            }.disabled(selected.count < 2)
          }
        }
      }
    }
  }
}
