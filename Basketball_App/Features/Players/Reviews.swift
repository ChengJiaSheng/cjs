import SwiftUI

struct Scores:View {
    let i:Int
    var body:some View {
        Section("球友评价"){
            if i==3 { Text("暂无评价") }
            else {
                Text(["4.8 · 12 次评价","4.9 · 24 次评价","4.7 · 9 次评价"][i]).font(.title2.bold()).foregroundStyle(brand)
                Text("配合默契   ·   尊重规则   ·   守时")
            }
        }
    }
}
struct Rate:View {
    let i:Int
    @EnvironmentObject var d:Demo
    @State var player=1
    @State var impression="配合默契"
    @State var score=5
    var body:some View {
        Form {
            Section("已结束 · "+d.games[i].title){
                Picker("同场球友",selection:$player){ ForEach(1...3,id:\.self){ j in Text(names[j]).tag(j) } }
                NavigationLink("查看"+names[player]+"的主页",value:Route.player(player))
            }
            if let value=d.ratings[player] { Text("已评价 · \(value) 星"); NavigationLink("查看本场常驻榜",value:Route.ranks(d.games[i].court)) }
            else {
                Section("配合与友善程度"){
                    Picker("星级",selection:$score){ ForEach(1...5,id:\.self){ j in Text("\(j) ★").tag(j) } }.pickerStyle(.segmented)
                    Picker("最深印象",selection:$impression){ ForEach(["配合默契","主动带新人","守时靠谱","暂无印象"],id:\.self){Text($0)} }
                    Button("提交评价"){d.ratings[player]=score;if impression != "暂无印象" {d.impressions[player]=impression}}
                }
            }
        }.navigationTitle("赛后互评")
    }
}

struct Radar:View {
    let person:Int
    let labels=["投篮","突破","组织","防守","篮板","体能"]
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var shown=false
    var body:some View {
        let values=[[72,65,84,70,54,72],[86,91,75,78,83,82],[96,89,95,92,82,94],[55,54,60,70,76,61]][person]
        VStack {
            GeometryReader { g in
                let r=min(g.size.width/2-48,92)
                let center=CGPoint(x:g.size.width/2,y:124)
                let point:(Int,CGFloat)->CGPoint={ k,radius in
                    let angle=Double(k)*Double.pi/3
                    return CGPoint(x:center.x+sin(angle)*radius,y:center.y-cos(angle)*radius)
                }
                ForEach(1...4,id:\.self){ ring in
                    Path{p in p.addLines((0...6).map{point($0,r*CGFloat(ring)/4)})}.stroke(.secondary.opacity(0.3))
                }
                let polygon=Path{p in p.addLines((0...6).map{point($0,r*CGFloat(values[$0%6])/100)});p.closeSubpath()}
                polygon.fill(brand.opacity(0.18)).overlay(polygon.stroke(brand,lineWidth:2)).scaleEffect(shown || reduce ? 1:0.1,anchor:.center)
                ForEach(0..<6,id:\.self){ k in
                    Text(labels[k]).font(.caption.bold()).position(point(k,r+23))
                }
            }.frame(height:248).accessibilityElement(children:.ignore).accessibilityLabel(labels.enumerated().map{"\($0.element) \(values[$0.offset])"}.joined(separator:"，"))
            Text("同场印象 · \([12,24,9,5][person]) 位球友 · 示例等级 S / A / B / C").font(.caption).foregroundStyle(.secondary)
        }.onAppear{withAnimation(.easeOut(duration:0.4)){shown=true}}
    }
}
