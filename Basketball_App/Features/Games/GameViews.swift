import SwiftUI

struct GameDetail: View {
  @State var compose = false
  let i: Int
  @EnvironmentObject var d: Demo
  var g: Session { d.games[i] }
  private var full: Bool { g.count >= g.cap }
  private var status: String {
    if g.ended || g.state == "已取消" { return g.state }
    if d.hosted.contains(i) { return "我发起的" }
    if d.waiting.contains(i) { return "候补中 · 第 1 位" }
    if d.joined.contains(i) { return "已报名" }
    return full ? "已满员" : "还缺 \(g.cap-g.count) 人"
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        Text(g.title).font(.title.bold())
        HStack {
          Label(g.time, systemImage: "calendar").font(.headline)
          Spacer()
          Text(status).font(.subheadline.weight(.semibold))
        }
        VStack(alignment: .leading, spacing: 16) {
          HStack {
            Text("已报名").font(.headline)
            Spacer()
            Text("\(g.count) / \(g.cap) 人").monospacedDigit()
          }
          HStack(spacing: 6) {
            ForEach(0..<min(d.joined.contains(i) ? 4 : 3, g.count), id: \.self) { idx in
              let person = d.joined.contains(i) ? idx : idx + 1
              NavigationLink(value: Route.player(person)) {
                Avatar(i: person, size: 40)
              }.accessibilityLabel(names[person])
            }
            let shown = d.joined.contains(i) ? 4 : 3
            if g.count > shown { Text("+\(g.count-shown)").font(.footnote.bold()) }
            if !full && !g.ended && g.state != "已取消" {
              Circle().strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [4])).frame(
                width: 40, height: 40)
            }
          }
        }.padding(18).background(.primary.opacity(0.045), in: .rect(cornerRadius: 20))
        NavigationLink(value: Route.court(g.court)) {
          HStack(spacing: 14) {
            MediaView(clip: .sample(g.court)).frame(width: 84, height: 78).clipShape(
              .rect(cornerRadius: 14)
            ).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 6) {
              Text(courts[g.court].name).font(.headline)
              Text(d.distance(g.court) + " · " + g.state).font(.subheadline).foregroundStyle(
                .secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
          }.contentShape(Rectangle())
        }
        Label(courts[g.court].entry, systemImage: "mappin.and.ellipse").font(.subheadline)
          .foregroundStyle(.secondary)
        if d.joined.contains(i) && g.state != "已取消" {
          Divider()
          Button("发球场动态", systemImage: "square.and.pencil") { compose = true }.frame(minHeight: 44)
        }
      }.padding(20)
    }.buttonStyle(CourtPress())
      .safeAreaInset(edge: .bottom) {
        VStack(spacing: 8) {
          if g.ended {
            NavigationLink("赛后互评", value: Route.rate(i)).buttonStyle(CourtAction())
          } else if g.state == "已取消" {
            Text("本场已取消，报名关闭").foregroundStyle(.secondary)
          } else if d.joined.contains(i) {
            NavigationLink("进入球局聊天", value: Route.thread(10 + i)).buttonStyle(CourtAction())
            if !d.hosted.contains(i) {
              Button("退出球局", role: .destructive) {
                d.joined.remove(i)
                d.games[i].count -= 1
              }.frame(minHeight: 44)
            }
          } else if d.waiting.contains(i) {
            Button("取消候补") { d.waiting.remove(i) }.frame(minHeight: 44)
          } else {
            Button(full ? "加入候补" : "报名参加") {
              if full {
                d.waiting.insert(i)
              } else if d.joined.insert(i).inserted {
                d.games[i].count += 1
              }
            }.buttonStyle(CourtAction())
          }
        }.padding(.horizontal, 20).padding(.vertical, 10).background(.background)
      }.navigationTitle("球局详情").tint(.primary).sheet(isPresented: $compose) { Composer(c: g.court) }
  }
}
struct Host: View {
  @State var court: Int
  @State var date = Date.now.addingTimeInterval(7200)
  @State var cap = 6
  @State var play = "三对三"
  var clubOnly = false
  @EnvironmentObject var nav: Router
  @EnvironmentObject var d: Demo
  var body: some View {
    Form {
      Text(courts[court].name)
      Text(clubOnly ? "仅" + clubNames[court] + "成员可见" : "公开 · 本球场的球友可见")
      DatePicker("开场", selection: $date, in: Date.now...)
      Stepper("人数上限  \(cap) 人", value: $cap, in: 2...30)
      Picker("玩法", selection: $play) { ForEach(["三对三", "全场", "自由练投"], id: \.self) { Text($0) } }
      Text("发起球局后，场地仍需自行确认。").font(.footnote).foregroundStyle(.secondary)
      Button("发布球局") {
        let id = d.games.count
        d.games.append(
          Session(
            id: id, court: court, title: play,
            time: date.formatted(date: .abbreviated, time: .shortened), count: 1, cap: cap,
            state: "场地待确认"))
        if clubOnly {
          d.clubGames.insert(id)
          d.deliver(.game(id), to: court + 2)
        }
        d.dates[id] = date
        d.joined.insert(id)
        d.hosted.insert(id)
        nav.path[nav.path.count - 1] = .game(id)
      }
    }.navigationTitle("发起球局")
  }
}

struct GameRow: View {
  let g: Session
  var body: some View {
    NavigationLink(value: Route.game(g.id)) {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(g.time).font(.title3.bold().monospacedDigit())
          Spacer()
          Text(
            g.ended || g.state == "已取消"
              ? g.state : g.count == g.cap ? "已满员" : "缺 \(g.cap-g.count) 人"
          ).font(.subheadline.bold()).foregroundStyle(brand)
        }
        Text(courts[g.court].name).font(.headline)
        HStack {
          Text(g.title).font(.subheadline).foregroundStyle(.secondary)
          Spacer()
          Faces(count: g.count)
          Text("\(g.count)/\(g.cap)").font(.caption.monospacedDigit())
        }
      }.padding(.vertical, 9).contentShape(Rectangle())
    }
  }
}

struct Games: View {
  @EnvironmentObject var d: Demo
  @Environment(\.dynamicTypeSize) var size
  @State var mine = true
  var active: [Session] {
    d.games.filter { (mine || !d.clubGames.contains($0.id)) && !$0.ended && $0.state != "已取消" }
      .sorted { start($0) < start($1) }
  }
  func start(_ g: Session) -> Date {
    if let date = d.dates[g.id] { return date }
    let cal = Calendar.current
    let day = cal.startOfDay(for: .now)
    let offset = [
      0, (7 - cal.component(.weekday, from: day) + 7) % 7, 1, 0, 0,
      (8 - cal.component(.weekday, from: day)) % 7,
    ][g.id]
    return day.addingTimeInterval(Double(offset * 86400 + [1170, 900, 450, 0, 0, 960][g.id] * 60))
  }
  var body: some View {
    ScrollView {
      VStack(spacing: 18) {
        Picker("球局", selection: $mine) {
          Text("找局").tag(false)
          Text("已报名").tag(true)
        }.pickerStyle(.segmented)
        if mine {
          let rows = active.filter { d.joined.contains($0.id) || d.waiting.contains($0.id) }
          if rows.isEmpty { Text("还没报名，去找局看看") }
          ForEach(rows) { g in
            VStack(alignment: .leading) {
              Text(d.hosted.contains(g.id) ? "我发起" : d.waiting.contains(g.id) ? "候补" : "已报名").font(
                .caption.bold()
              ).foregroundStyle(brand)
              GameRow(g: g).buttonStyle(.plain)
              Divider()
            }
          }
        } else {
          let columns = size >= .xxLarge ? 1 : 2
          HStack(alignment: .top, spacing: 14) {
            ForEach(0..<columns, id: \.self) { col in
              LazyVStack(spacing: 24) {
                ForEach(
                  Array(active.enumerated()).filter { $0.offset % columns == col }, id: \.element.id
                ) { idx, g in
                  NavigationLink(value: Route.game(g.id)) {
                    VStack(alignment: .leading, spacing: 7) {
                      MediaView(clip: .sample(g.court)).frame(height: idx % 3 == 0 ? 176 : 128)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(alignment: .bottomLeading) {
                          Text(g.count == g.cap ? "已满员" : "缺 \(g.cap-g.count) 人").font(
                            .caption.bold()
                          ).padding(7).background(.regularMaterial, in: Capsule()).padding(8)
                        }
                      Text(g.time).font(.headline.monospacedDigit())
                      Text(courts[g.court].name).font(.subheadline.bold())
                      Text(d.distance(g.court) + " · " + g.title).font(.caption)
                        .foregroundStyle(.secondary)
                      Faces(count: min(3, g.count))
                    }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                  }.buttonStyle(.plain)
                }
              }.frame(maxWidth: .infinity)
            }
          }
        }
      }.padding(.horizontal, 16).padding(.bottom, 32)
    }.navigationTitle("球局").toolbar {
      NavigationLink(value: Route.alerts) { Label("活动通知", systemImage: "bell") }

    }
  }
}
