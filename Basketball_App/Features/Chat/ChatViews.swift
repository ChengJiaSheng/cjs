import PhotosUI
import SwiftUI

struct Notices: View {
  @EnvironmentObject var d: Demo
  var body: some View {
    List {
      NavigationLink("改期 · 江边晨练改至明天 07:30", value: Route.game(2))
      NavigationLink("成局 · 江边晨练", value: Route.game(2))
      NavigationLink(
        d.waiting.contains(1) ? "候补 · 周末全场排在第 1 位" : "周末全场 · 已退出候补", value: Route.game(1))
      NavigationLink("取消 · 周五练投", value: Route.game(3))
      NavigationLink("资料核实 · 滨江公园篮球场", value: Route.court(0))
    }.navigationTitle("活动通知")
  }
}

struct Club: View {
  @EnvironmentObject var d: Demo
  let c: Int
  var body: some View {
    List {
      Section("固定主场") { NavigationLink(courts[c].name, value: Route.court(c)) }
      Section("球友") {
        ForEach([1, 2], id: \.self) { i in
          NavigationLink(value: Route.local(i, c)) {
            HStack {
              Avatar(i: i, size: 40)
              Text(names[i])
            }
          }
        }
      }
      NavigationLink("进入群聊", value: Route.thread(c + 2))
      NavigationLink("发群内约球帖", value: Route.privateHost(c))
      ForEach(d.games.filter { $0.court == c && d.clubGames.contains($0.id) }) { GameRow(g: $0) }
    }.navigationTitle(clubNames[c])
  }
}
