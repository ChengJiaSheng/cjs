import MapKit
import SwiftUI

struct Visit: View {
  var c: Court?
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  @State var name = ""
  @State var type = "室外"
  @State var fee = "未知"
  @State var photo = false
  @State var note = ""
  @State var people = "未估算"
  @State var issue = false
  @State var done = false
  @State private var firstVisit = false
  @State var pin = Nearby.region.center
  var body: some View {
    Form {
      if let c {
        Section {
          Label("距球场 " + d.distance(c.id) + " · 模拟定位", systemImage: "location.fill")
          if d.checked == c.id {
            Text("已在场")
          } else if !d.inRange(c.id) {
            Text("进入球场 \(Int(Demo.checkInRadius)) 米范围后可打卡").foregroundStyle(.secondary)
          } else if !d.settled {
            Text("请在球场附近稍作停留").foregroundStyle(.secondary)
          }
        }
        Section("确认球场档案") {
          Text(c.name).bold()
          Text(c.entry)
          Text(c.hours)
          NavigationLink("不是这里？重新选择或新增", value: Route.choose)
        }
        Picker("现场打球人数", selection: $people) {
          ForEach(["未估算", "0 人", "1–5 人", "6–10 人", "11 人以上"], id: \.self) { Text($0) }
        }
        Toggle("资料有误，提交纠错", isOn: $issue)
        if issue { TextField("哪里需要更正？", text: $note, axis: .vertical) }
      } else {
        Section("轻点地图标记球场位置") {
          MapReader { proxy in
            Map(initialPosition: .region(Nearby.region)) {
              Marker("球场", coordinate: pin).tint(brand)
            }
            .frame(height: 180).onTapGesture { pt in
              if let pos = proxy.convert(pt, from: .local) { pin = pos }
            }
          }
          TextField("球场名称", text: $name)
          Picker("场地", selection: $type) {
            Text("室外").tag("室外")
            Text("室内").tag("室内")
          }
          Picker("收费", selection: $fee) {
            Text("未知").tag("未知")
            Text("免费").tag("免费")
            Text("收费").tag("收费")
          }
          TextField("入口、设施及费用说明", text: $note)
          Button(photo ? "示例照片已选 ✓" : "添加示例照片") { photo.toggle() }
        }
      }
      Button(c.map { d.entryTitle($0.id) } ?? "提交档案") {
        if let c {
          guard let entry = d.enter(c.id) else { return }
          firstVisit = entry == .checkIn
          if people != "未估算" { d.reports[c.id] = people + " · 刚刚" }
        }
        done = true
      }.disabled(c.map { !d.canEnter($0.id) || (issue && note.isEmpty) } ?? name.isEmpty)
    }.navigationTitle(c.map { d.entryTitle($0.id) } ?? "新增球场")
      .alert(c == nil ? "档案待核实" : (firstVisit ? "打卡成功" : "已入场") + (issue ? "，纠错待核实" : ""), isPresented: $done) {
        Button("完成") { nav.path.removeLast() }
      } message: {
        Text(c.map { firstVisit ? "本场第 \(d.total($0.id)) 次打卡 · 已入场" : "本次在场已开始计时" } ?? "演示提交，未上传资料")
      }
  }
}
