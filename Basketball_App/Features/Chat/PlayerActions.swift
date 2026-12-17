import SwiftUI

struct PlayerFace: View {
  let p: Int
  var size: CGFloat = 32
  var body: some View {
    if p == 0 { Avatar(i: 0, size: size) } else { ChatFace(id: privateID(p), size: size) }
  }
}
struct PlayerActions: ViewModifier {
  let p: Int
  @EnvironmentObject var d: Demo
  @State private var edit = false
  @State private var note = ""
  @State private var action: ChatAction?
  @State private var report = false
  @State private var share = false
  @State private var feedback = ""
  var id: Int { privateID(p) }
  var friend: Bool { d.chat.relations.friends.contains(id) }
  var blocked: Bool { d.chat.relations.blocked.contains(id) }
  func body(content: Content) -> some View {
    content.toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          if p != 0 && !blocked {
            if friend {
              Button("备注", systemImage: "pencil") {
                note = d.chat.notes[id] ?? ""
                edit = true
              }
              Button(
                d.chat.relations.favorites.contains(id) ? "取消特别关注" : "特别关注", systemImage: "star"
              ) {
                if !d.chat.relations.favorites.insert(id).inserted {
                  d.chat.relations.favorites.remove(id)
                }
              }
            } else {
              Button("添加好友", systemImage: "person.badge.plus") { d.chat.add(id) }
            }
          }
          Button("分享主页", systemImage: "square.and.arrow.up") { share = true }
          if p != 0 {
            Divider()
            if friend { Button("删除好友", role: .destructive) { action = .remove } }
            if blocked {
              Button("解除拉黑") { d.chat.relations.blocked.remove(id) }
            } else {
              Button("拉黑", role: .destructive) { action = .block }
            }
            Button("举报", role: .destructive) { report = true }
          }
        } label: {
          Image(systemName: "ellipsis")
        }.accessibilityLabel("球员菜单")
      }
    }.alert("好友备注", isPresented: $edit) {
      TextField("备注", text: $note)
      Button("保存") { d.chat.notes[id] = note.trimmingCharacters(in: .whitespacesAndNewlines) }
      Button("取消", role: .cancel) {}
    }
    .confirmationDialog(
      "将移出联系人和最近聊天，保留聊天记录",
      isPresented: Binding(get: { action != nil }, set: { if !$0 { action = nil } }),
      titleVisibility: .visible, presenting: action
    ) { a in
      Button(a.rawValue, role: .destructive) {
        d.chat.remove(id)
        if a == .block { d.chat.relations.blocked.insert(id) }
      }
    }
    .confirmationDialog("举报原因", isPresented: $report, titleVisibility: .visible) {
      ForEach(["骚扰", "冒充他人", "不当内容"], id: \.self) { reason in
        Button(reason) {
          d.chat.reported.insert(id)
          feedback = "已记录举报（本地演示）"
        }
      }
    }
    .sheet(isPresented: $share) {
      ChatDirectory(mode: .start) { room in
        d.deliver(.profile(p), to: room)
        share = false
        feedback = "已分享给" + d.roomTitle(room)
      }
    }
    .alert(
      feedback, isPresented: Binding(get: { !feedback.isEmpty }, set: { if !$0 { feedback = "" } })
    ) { Button("好") {} }
  }
}
struct PlayerContact: View {
  let p: Int
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  var body: some View {
    let id = privateID(p)
    if p != 0 {
      if d.chat.relations.blocked.contains(id) {
        Text("已拉黑").foregroundStyle(.secondary)
      } else {
        Button(d.chat.relations.friends.contains(id) ? "发消息" : "打招呼") {
          if nav.path.dropLast().last == .thread(id) {
            nav.path.removeLast()
          } else {
            nav.go(.thread(id))
          }
        }.buttonStyle(.borderedProminent)
      }
    }
  }
}
