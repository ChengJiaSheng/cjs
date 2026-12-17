import SwiftUI

struct CheckButton: View {
  let c: Int
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  var body: some View {
    if d.checked == c || d.canEnter(c) {
      Button(d.checked == c ? "退场" : d.entryTitle(c)) {
        if d.checked == c { d.leave() } else { nav.go(.check(c)) }
      }.buttonStyle(CourtAction())
        .frame(width: d.canEnter(c) && !d.attendance.hasCheckedIn(c, on: .now) ? 116 : 78)
        .sensoryFeedback(.success, trigger: d.checked)
    }
  }
}
struct LiveLine: View {
  let c: Int
  @EnvironmentObject var d: Demo
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 6) {
        Circle().fill(d.pin(c) == "待更新" ? Color.secondary : Color.green).frame(width: 8, height: 8)
        Text(d.pin(c) == "待更新" ? "暂无现场反馈" : "现场" + d.pin(c)).bold()

      }.font(.subheadline)
      Text(
        (d.reports[c] != nil ? "刚刚" : ["5 分钟前", "12 分钟前", "等球友更新", "等球友更新"][c]) + " · 应用内在场 \(d.signed(c)) 人"
      ).font(.caption).foregroundStyle(.secondary)
    }
  }
}
struct Rhythm: View {
  let c: Int
  @State var day = 2
  private var weekend: Bool { day >= 5 }
  @State var hour = 19
  @Environment(\.accessibilityReduceMotion) var reduce
  private var weekdayHours: [Int] {
    if c == 1 {
      return weekend
        ? [0, 0, 0, 0, 6, 12, 12, 14, 17, 19, 18, 12, 10, 16, 19, 12, 8]
        : [0, 0, 0, 0, 2, 3, 6, 6, 4, 6, 7, 9, 12, 16, 18, 14, 6]
    }
    return weekend
      ? [2, 5, 9, 14, 12, 6, 3, 4, 6, 10, 16, 21, 18, 15, 11, 5, 0]
      : [1, 3, 6, 4, 2, 1, 4, 3, 2, 4, 6, 10, 14, 18, 13, 6, 0]
  }
  var hours: [Int] {
    weekdayHours.enumerated().map { index, n in n == 0 ? 0 : max(0, n + (day + index) % 3 - 1) }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("平时几点有人？").font(.headline)
      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { i in
          Button {
            day = i
          } label: {
            Text(["一", "二", "三", "四", "五", "六", "日"][i]).font(.subheadline.bold())
              .foregroundStyle(i == day ? Color.black : Color.primary)
              .frame(width: 33, height: 33)
              .background(i == day ? Color.courtYellow : .clear, in: Circle())
              .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(day == i ? .isSelected : [])
        }
      }
      if c >= 2 {
        Text("还没有足够的到场记录").foregroundStyle(.secondary)
      } else {
        HStack(alignment: .firstTextBaseline) {
          Text("\(hour):00").font(.title2.bold().monospacedDigit())
          Text("平均 \(hours[hour-6]) 人").font(.headline).foregroundStyle(.primary)
          Spacer()
          Text("近 4 周 · 示例").font(.caption).foregroundStyle(.secondary)
        }
        GeometryReader { proxy in
          HStack(alignment: .bottom, spacing: 4) {
            ForEach(6...22, id: \.self) { h in
              Capsule().fill(h == hour ? Color.courtYellow : Color.primary.opacity(0.11)).frame(
                height: CGFloat(hours[h - 6]) * 3 + 3)
            }
          }.frame(maxHeight: .infinity, alignment: .bottom).contentShape(Rectangle())
            .gesture(
              DragGesture(minimumDistance: 0).onChanged { v in
                hour = 6 + min(16, max(0, Int(v.location.x / proxy.size.width * 17)))
              }
            )
            .accessibilityElement().accessibilityLabel("历史现场人数").accessibilityValue(
              "\(hour)点，平均\(hours[hour-6])人"
            )
            .accessibilityAdjustableAction { dir in
              hour = min(22, max(6, hour + (dir == .increment ? 1 : -1)))
            }
        }.frame(height: 70).sensoryFeedback(.selection, trigger: hour).animation(
          reduce ? nil : .snappy, value: day)
        HStack {
          ForEach([6, 10, 14, 18, 22], id: \.self) { h in
            if h != 6 { Spacer() }
            Text("\(h)时")
          }
        }.font(.caption).foregroundStyle(.secondary)
      }
    }
  }
}

struct Detail: View {
  let c: Court
  @EnvironmentObject var d: Demo
  @State var compose = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        CourtStrip(c: c, imageHeight: 224).padding(.horizontal, -18)
        Text(c.name).font(.title.bold())
        Text(d.distance(c.id) + " · " + c.type + " · " + c.hours).font(.subheadline)
          .foregroundStyle(.secondary)
        HStack {
          LiveLine(c: c.id)
          Spacer()
          CheckButton(c: c.id)
        }
        if d.total(c.id) > 0 {
          HStack {
            Text("本场累计打卡 \(d.total(c.id)) 次").font(.subheadline.weight(.medium))
            Spacer()
            if let visit = d.attendance.current, visit.court == c.id {
              VisitClock(start: visit.start).font(.subheadline.bold())
            }
          }
        }
        if d.checked == c.id {
          Toggle("公开我的在场状态", isOn: $d.publicVisit).font(.subheadline).tint(.courtYellow)
          Menu {
            ForEach(["0 人", "1–5 人", "6–10 人", "11 人以上"], id: \.self) { count in
              Button(count) { d.reports[c.id] = count + " · 刚刚" }
            }
          } label: {
            Label("补充现场人数", systemImage: "person.2").font(.subheadline).frame(minHeight: 44)
          }
        }
        Divider()
        Rhythm(c: c.id)
        Divider()
        HStack {
          Text("这里的熟面孔").font(.title3.bold())
          Spacer()
          NavigationLink("常驻榜 ›", value: Route.ranks(c.id)).frame(minHeight: 44)
        }
        if d.locals(c.id).isEmpty { Text("暂无公开常驻球友").foregroundStyle(.secondary) }
        ForEach(d.locals(c.id).prefix(3)) { p in
          NavigationLink(value: Route.local(p.id, c.id)) {
            HStack(spacing: 12) {
              Avatar(i: p.id, size: 54)
              VStack(alignment: .leading, spacing: 5) {
                Text(names[p.id] + "  ·  " + grades[p.id] + " 级").bold()
                Text(styles[p.id]).font(.subheadline).foregroundStyle(.secondary)
              }
              Spacer()
              Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
        DisclosureGroup("怎么去、设施和收费") {
          VStack(alignment: .leading, spacing: 10) {
            Text(c.entry)
            Text(c.features)
            Text(c.price)
          }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical)
        }
        Divider()
        HStack {
          Text("场边日常").font(.title3.bold())
          Spacer()
          Button("发动态", systemImage: "square.and.pencil") { compose = true }.labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
        }
        if c.id < 2 {
          NavigationLink(value: Route.club(c.id)) {
            Label(clubNames[c.id], systemImage: "person.3")
          }
        }
        ForEach(d.posts.filter { $0.c == c.id }) { p in
          FieldPost(p: p, onCourt: true)
          Divider()
        }
        HStack {
          Text("约着打").font(.headline)
          Spacer()
          NavigationLink("公开约球", value: Route.host(c.id))
        }
        ForEach(
          d.games.filter {
            $0.court == c.id && !d.clubGames.contains($0.id) && !$0.ended && $0.state != "已取消"
          }
        ) { GameRow(g: $0).buttonStyle(.plain) }
      }.padding(.horizontal, 18).padding(.bottom, 28)
    }.navigationTitle("球场").tint(.primary).toolbar {
      Menu("更多", systemImage: "ellipsis") {
        Button(d.regular.contains(c.id) ? "移出常打球场" : "设为常打球场") { toggle(&d.regular, c.id) }
        Button(d.saved.contains(c.id) ? "取消收藏" : "收藏") { toggle(&d.saved, c.id) }
        Button("发球场动态") { compose = true }
        NavigationLink("公开约球", value: Route.host(c.id))
      }
    }.sheet(isPresented: $compose) { Composer(c: c.id) }
  }
}
