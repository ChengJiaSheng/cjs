import SwiftUI

enum Route:Hashable {
    case courtBrowser, groupAlbum(Int), savedMessages(Int), searchMessages(Int), sharedPost(UUID), threadInfo(Int), schedule, privateHost(Int), ranks(Int), club(Int), local(Int,Int), history, alerts, thread(Int), court(Int), check(Int), choose, add, list(String), game(Int), host(Int), player(Int), rate(Int), records, saved, regular, reviews, settings
}
final class Router:ObservableObject {
    @Published var path:[Route]=[]
    func go(_ route:Route){path.append(route)}
}

struct Flow<Content:View>:View {
    @StateObject var nav=Router()
    @ViewBuilder var content:()->Content
    var body:some View {
        NavigationStack(path:$nav.path){
            content().navigationDestination(for:Route.self){ route in
                Destination(route:route)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.hidden, for: .tabBar)
            }
        }.environmentObject(nav)
    }
}
struct Destination:View {
    let route:Route
    @EnvironmentObject var d:Demo
    @EnvironmentObject var nav:Router
    @State var search=""
    var body:some View {
        switch route {
        case .courtBrowser: CourtListPage()
        case .savedMessages(let i): MessageHistory(i:i,savedOnly:true)
        case .searchMessages(let i): MessageHistory(i:i,savedOnly:false)
        case .groupAlbum(let id): GroupAlbum(room: id)
        case .sharedPost(let id):
            if let post=d.posts.first(where:{$0.id==id}) {ScrollView{FieldPost(p:post).padding()}.navigationTitle("动态")}
        case .threadInfo(let i): ThreadDetail(i:i)
        case .thread(let i):
            if d.chat.people[i] == nil { GroupRoom(i:i) } else { Conversation(i:i) }
        case .alerts: Notices()
        case .history: List { ForEach(d.games.filter{$0.ended && d.joined.contains($0.id)}){ GameRow(g:$0) } }.navigationTitle("历史球局")
        case .court(let i): Detail(c:courts[i])
        case .check(let i): Visit(c:courts[i])
        case .add: Visit(c:nil)
        case .choose,.list,.saved,.regular,.records:
            List {
                if results.isEmpty { Text("暂无球场记录").foregroundStyle(.secondary) }
                ForEach(results.indices,id:\.self){ index in
                    let c=courts[results[index]]
                    NavigationLink(value:route == .choose && d.canEnter(c.id) ? Route.check(c.id) : .court(c.id)){
                        VStack(alignment:.leading,spacing:7){
                            Text(c.name).font(.headline)
                            Text(d.distance(c.id)+"  ·  "+c.type).foregroundStyle(brand)
                            Text(route == .records ? "本场累计打卡 \(d.total(c.id)) 次":c.features).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical,6)
                    }
                }
                if route == .choose { NavigationLink("没找到，新增球场",value:Route.add) }
                else { NavigationLink("打卡或新增球场",value:Route.choose) }
            }.searchable(text:$search,prompt:"搜索球场").navigationTitle(title)
        case .game(let i): GameDetail(i:i)
        case .host(let i): Host(court:i)
        case .schedule: Games()
        case .privateHost(let i): Host(court:i,clubOnly:true)
        case .player(let i): Profile(i:i)
        case .local(let i,let c): Profile(home:c,i:i)
        case .ranks(let c): Residents(c:c)
        case .club(let c): Club(c:c)
        case .rate(let i): Rate(i:i)
        case .reviews: List { Scores(i:0) }.navigationTitle("收到的评价")
        case .settings: Form { Toggle("公开我的常打球场",isOn:$d.showCourts); Text("原型使用演示资料，退出进程后重置。") }.navigationTitle("设置")
        }
    }
    var title:String {
        switch route {case .choose:return "先确认附近是否已有球场";case .saved:return "收藏";case .regular:return "常打球场";case .records:return "打卡记录";default:return "附近球场"}
    }
    var results:[Int] {
        let ids:[Int]
        switch route {
        case .saved: ids=d.saved.sorted()
        case .regular: ids=d.regular.sorted()
        case .records:
            var seen = Set<Int>()
            ids = d.records.filter { seen.insert($0).inserted }
        case .list(let f): ids=nearbyCourts.filter{matches($0,f,d.regular,d.metres($0.id))}.map(\.id)
        default: ids=nearbyCourts.map(\.id)
        }
        return ids.filter{search.isEmpty || courts[$0].name.contains(search)}
    }
}
