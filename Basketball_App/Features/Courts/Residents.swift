import SwiftUI

struct Standing:View {
    let person:Int,c:Int
    @EnvironmentObject var d:Demo
    var body:some View {
        let p=d.presence(c,person)
        VStack(alignment:.leading,spacing:12){
            if let k=d.locals(c).firstIndex(where:{$0.id==person}){
                Text("常驻第 \(k+1) 名   ·   综合 \(p.score) 分").font(.headline).foregroundStyle(brand)
            } else {Text(p.eligible ? "常驻身份未公开":"认识这片球场").font(.headline)}
            Text("到场 \(p.days) 天   ·   \(p.peers) 位球友认可").font(.subheadline)
            if !p.eligible {ProgressView(value:Double(min(5,p.days)+min(3,p.peers)),total:8)
                Text([p.days<5 ? "再来 \(5-p.days) 天":nil,p.peers<3 ? "再获 \(3-p.peers) 位球友认可":nil].compactMap{$0}.joined(separator:"，")+"即可成为常驻").font(.caption).foregroundStyle(.secondary)}
            Text("组织 \(p.sessions) 场   ·   被采纳的资料 \(p.notes) 条").font(.subheadline)
            if c==0,let t=d.impressions[person]{Text("你对他的印象 · "+t)}
        }.padding(.vertical,6)
    }
}
struct Residents:View {
    let c:Int
    @EnvironmentObject var d:Demo
    var body:some View {
        List {
            Section(courts[c].name){
                if d.locals(c).isEmpty {Text("还没有公开的常驻球友")}
                ForEach(d.locals(c)){ p in
                    NavigationLink(value:Route.local(p.id,c)){
                        HStack(spacing:12){
                            Text("\(1+(d.locals(c).firstIndex(where:{$0.id==p.id}) ?? 0))").monospacedDigit()
                            Avatar(i:p.id,size:45)
                            VStack(alignment:.leading,spacing:5){
                                Text(names[p.id]).bold()
                                Text("\(p.days) 天 · \(p.peers) 人认可").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(p.score)").font(.title3.bold()).foregroundStyle(brand)
                        }.padding(.vertical,5)
                    }
                }
            }
            Section("我在这里"){Standing(person:0,c:c);CheckButton(c:c)}
            DisclosureGroup("常驻和排名怎么算？"){
                Text("示例规则：近 90 天在本场打卡至少 5 天，获 3 位不同同场球友认可。每天只计一次。")
                Text("每个到场日 2 分，上限 30。每位认可球友 4 分，上限 40。每场组织 4 分，上限 20。每条采纳资料 2 分，上限 10。")
                Text("同场评价 4 星以上且留下印象算认可。排名仅在本场有效，不带管理权限。")
            }
        }.navigationTitle("常驻球友")
    }
}
