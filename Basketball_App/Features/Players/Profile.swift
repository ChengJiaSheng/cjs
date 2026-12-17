import SwiftUI

struct Me:View {
    @EnvironmentObject var d:Demo
    @State var tab=0
    @State private var composing=false
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14){
                MediaView(clip:.sample(2)).frame(height:162).clipped()
                VStack(alignment:.leading,spacing:14){
                    NavigationLink(value:Route.player(0)){
                        HStack(alignment:.bottom){
                            Avatar(i:0,size:78).overlay(Circle().stroke(Color(uiColor:.systemBackground),lineWidth:4))
                            Text("小周").font(.title.bold()); Spacer();Text("球员档案 ›").font(.subheadline)
                        }
                    }.padding(.top,-44).buttonStyle(.plain)
                    Text("左手后卫，喜欢下班后的半场。").foregroundStyle(.secondary)
                    NavigationLink(value:Route.regular){Label("常打球场 · "+d.regular.sorted().map{courts[$0].name}.joined(separator:"、"),systemImage:"mappin").font(.subheadline)}
                    Picker("我的内容",selection:$tab){Text("动态").tag(0);Text("影像").tag(1);Text("打球记录").tag(2)}.pickerStyle(.segmented)
                    if tab==2 {
                        NavigationLink("我的约球",value:Route.schedule);NavigationLink("历史球局",value:Route.history);NavigationLink("打卡记录",value:Route.records);NavigationLink("收到的评价",value:Route.reviews);NavigationLink("收藏",value:Route.saved)
                    } else {
                        ForEach(d.posts.filter{$0.author==0}){p in
                            if tab==0 {FieldPost(p:p);Divider()}
                            else if let clip=p.clip {MediaView(clip:clip).frame(height:200).clipped();if let court = p.c { NavigationLink(courts[court].name,value:Route.court(court)) }}
                        }
                    }
                }.padding(.horizontal,18)
            }
        }.navigationTitle("我的").navigationBarTitleDisplayMode(.inline).toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { composing = true } label: {
                    Image(systemName: "square.and.pencil").frame(width: 44, height: 44)
                }.accessibilityLabel("发布动态")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value:Route.settings){Label("设置",systemImage:"gearshape").labelStyle(.iconOnly)}
            }
        }.sheet(isPresented: $composing) { Composer() }
    }
}

struct Profile:View {
    var home:Int=0
    let i:Int
    @EnvironmentObject var d:Demo
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18){
                HStack(spacing:16){
                    PlayerFace(p:i,size:82)
                    VStack(alignment:.leading,spacing:6){
                        Text(d.playerName(i)).font(.title.bold())
                        if i<names.count {
                        Text(bio[i]).font(.subheadline)
                        Text("自填资料 · 球龄 \([3,5,2,4][i]) 年").font(.caption).foregroundStyle(.secondary)
                        }else{Text("暂无个人简介").foregroundStyle(.secondary)}
                    }
                }
                PlayerContact(p:i)
                if i<names.count {
                Text("“"+styles[i].replacingOccurrences(of:" · ",with:"，")+"”").font(.title3.bold())
                Text("球友印象  ·  "+["球品 4.8 / 5 · 12 次评价","球品 4.9 / 5 · 24 次评价","球品 4.7 / 5 · 9 次评价","暂无球品评分"][i]).font(.subheadline).foregroundStyle(.secondary)

                Divider()
                HStack{Text("球友眼中的能力").font(.headline);Spacer();Text(grades[i]+" 级").font(.title2.bold().italic()).foregroundStyle(brand)}
                Radar(person:i)
                Divider()
                NavigationLink(courts[home].name,value:Route.court(home))
                Standing(person:i,c:home)
                if i != 0 || d.showCourts {
                    ForEach((i==0 ? d.regular.sorted():[0,1]).filter{$0 != home},id:\.self){n in NavigationLink(courts[n].name,value:Route.court(n))}
                }
                }else{Text("暂无评价和常打球场").foregroundStyle(.secondary)}
                Spacer()
            }.frame(maxWidth:.infinity,alignment:.leading).padding(22)
        }.navigationTitle("球员主页").modifier(PlayerActions(p:i))
    }
}
