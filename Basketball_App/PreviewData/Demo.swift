import SwiftUI
import CoreLocation

final class Demo:ObservableObject {
    @Published var posts = [
        Post(c:0,author:1,caption:"东边半场，缺个传球手",clip:.sample(0),game:0,time:"3 分钟前",likes:12,replies:["等我，五分钟到"]),
        Post(c:1,author:2,caption:"还差一个！",clip:.sample(1),game:1,time:"8 分钟前",likes:4),
        Post(c:2,author:3,caption:"今天手感真好",clip:.sample(2),game:5,time:"16 分钟前",likes:6),
        Post(c:2,author:0,caption:"雨后第一次来练投。",clip:PhotoLibrary.image("angle2",extension:"jpg").map(Clip.pic),time:"昨天"),
        Post(c:0,author:2,caption:"散场前再来一局",clip:PhotoLibrary.image("sideline0",extension:"jpg").map(Clip.pic),time:"昨天",likes:8),
        Post(c:0,author:3,caption:"昨晚的滨江 · 照片剪辑\n打完一场，坐在江边看天慢慢暗下来。",clip:PhotoLibrary.url("memory0",extension:"mp4").map(Clip.video),time:"昨天"),
        Post(c:1,author:1,caption:"好球！",clip:PhotoLibrary.image("sideline2",extension:"jpg").map(Clip.pic),time:"昨天")
    ]
    @Published var groupAlbums: [Int: [GroupPhoto]] = [2: GroupPhoto.samples()]
    @Published var groupShares: [Int: [GroupShare]] = [:]

    init() {
        groupShares[2] = [
            GroupShare(post: posts[4].id, sender: 1),
            GroupShare(post: posts[5].id, sender: 2),
            GroupShare(post: posts[0].id, sender: 3),
            GroupShare(post: posts[3].id, sender: 1)
        ]
        posts.insert(contentsOf: [
            Post(c: 3, author: 2, caption: "玉林的树荫半场\n来成都第三天，终于混上了第一场。",
                 clip: PhotoLibrary.url("memory2", extension: "mp4").map(Clip.video),
                 time: "昨天 16:20", likes: 36, replies: ["这里下午几点开始有人？"]),
            Post(c: 1, author: 3, caption: "午休来两局\n最后一球打完，刚好赶上下午的会。",
                 clip: PhotoLibrary.url("memory1", extension: "mp4").map(Clip.video),
                 time: "昨天 13:05", likes: 21),
            Post(c: 0, author: 1, caption: "灯亮了，再打一局", clip: PhotoLibrary.image("angle0", extension: "jpg").map(Clip.pic),
                 time: "昨天 18:25", likes: 18)
        ], at: 1)
        posts.append(Post(c: nil, author: 2, caption: "篮板后面看投篮", clip: PhotoLibrary.image("angle1", extension: "jpg").map(Clip.pic), time: "周六"))
    }

    func like(_ id:UUID){
        guard let i=posts.firstIndex(where:{$0.id==id}) else{return}
        posts[i].liked.toggle()
    }
    // Demo input only. Panning, choosing a venue and matching never change this fix.
    // Two playing areas in one park share one court ID, pin and attendance history.
    static let parkEast = CLLocation(latitude: 31.18844, longitude: 121.45654)
    static let siteRadius: CLLocationDistance = 100
    static let playingAreas: [[CLLocation]] = courts.map { court in
        let center = CLLocation(latitude: court.point.latitude, longitude: court.point.longitude)
        let nearby = [parkEast].filter { $0.distance(from: center) <= siteRadius }
        return [center] + nearby
    }
    static let origin = CLLocation(latitude: 31.18818, longitude: 121.45622)
    static let checkInRadius: CLLocationDistance = 50
    static let dwell: Duration = .seconds(3)
    @Published private(set) var position = Demo.origin
    @Published private(set) var settled = false

    func simulateLocation(at point: CLLocationCoordinate2D) {
        settled = false
        position = CLLocation(latitude: point.latitude, longitude: point.longitude)
    }

    func simulateLocation(near court: Court) {
        simulateLocation(at: .init(latitude: court.point.latitude + 0.00023,
                                   longitude: court.point.longitude - 0.00012))
    }

    @MainActor func waitForArrival() async {
        let fix = position
        guard closestSite != nil else { return }
        do { try await Task.sleep(for:Self.dwell) } catch { return }
        guard !Task.isCancelled, fix === position else { return }
        settled = true
    }
    @Published var publicVisit = false
    @Published var attendance = CourtAttendance.load() {
        didSet { attendance.save() }
    }
    var checked: Int? { attendance.current?.court }
    var records: [Int] { attendance.days.map(\.court) + [1] }
    @Published var clubGames=Set<Int>()
    @Published var dates=[Int:Date]()
    @Published var impressions=[Int:String]()
    @Published var hosted:Set<Int>=[5]
    @Published var chat = ChatState()
    @Published var media=[Int:[Clip]]()
    @Published var games=[
        Session(id:0,court:0,title:"下班三对三",time:"今天 19:30",count:4,cap:6),
        Session(id:1,court:1,title:"周末全场",time:"周六 15:00",count:10,cap:10,state:"球馆已确认"),
        Session(id:2,court:0,title:"江边晨练",time:"明天 07:30",count:6,cap:8,state:"已成局 · 已改期"),
        Session(id:3,court:1,title:"周五练投",time:"周五 20:00",count:3,cap:6,state:"已取消"),
        Session(id:4,court:0,title:"落日半场",time:"昨天 17:00",count:6,cap:6,state:"已结束"), Session(id:5,court:2,title:"周日练投",time:"周日 16:00",count:2,cap:4)]
    @Published var joined:Set<Int>=[2,3,4,5]
    @Published var waiting:Set<Int>=[1]
    @Published var saved:Set<Int>=[0]
    @Published var regular:Set<Int>=[0,1]
    @Published var ratings=[Int:Int]()
    @Published var showCourts=true
    @Published var reports=[Int:String]()
}

extension Demo {
    func scene(_ c:Int)->String{reports[c] ?? ["约 8–12 人 · 5 分钟前","约 15 人 · 12 分钟前","暂无最新状态","暂无最新状态"][c]}
    func presence(_ c:Int,_ i:Int)->Presence {
        if courts[c].city != nil { return Presence(id:i, days:0, peers:0, sessions:0, notes:0) }
        let data=[
            [[4,4,2,1],[14,9,4,3],[11,7,5,2],[7,4,2,1]],
            [[9,6,3,2],[6,4,1,1],[13,8,4,3],[1,1,0,0]],
            [[0,0,0,0],[1,0,0,0],[0,0,0,0],[0,0,0,0]]
        ][c][i]
        let arrived = i == 0 ? attendance.days.filter { $0.court == c }.count : 0
        let recognized=c==0 && impressions[i] != nil && (ratings[i] ?? 0)>=4
        return Presence(id:i,days:data[0]+arrived,peers:data[1]+(recognized ? 1:0),sessions:data[2],notes:data[3])
    }
    func locals(_ c:Int)->[Presence]{
        names.indices.map{presence(c,$0)}.filter{$0.eligible && ($0.id != 0 || showCourts)}.sorted{$0.score > $1.score}
    }
}

extension Demo {
    func pin(_ i:Int)->String {
        if let r=reports[i]{return String(r.split(separator:"·")[0]).trimmingCharacters(in:.whitespaces)}
        return ["约 8–12 人","约 15 人","待更新","待更新"][i]
    }
    func signed(_ i:Int)->Int {[5,7,0,0][i]+(checked==i ? 1:0)}
}

enum CourtHeat { case quiet, light, active, busy }

extension Demo {
    // Recent on-court estimates only. Game signups and app check-ins are independent.
    func heat(_ id: Int) -> CourtHeat {
        switch pin(id) {
        case "1–5 人": .light
        case "6–10 人", "约 8–12 人": .active
        case "11 人以上", "约 15 人": .busy
        default: .quiet
        }
    }
}

/// A day belongs to one court. Returning starts a fresh clock without adding another day.
struct CourtAttendance: Codable {
    struct Visit: Codable {
        let court: Int
        let start: Date
    }
    enum Entry { case checkIn, reentry }
    var current: Visit?
    private(set) var days: [Visit] = []

    func hasCheckedIn(_ court: Int, on day: Date) -> Bool {
        days.contains { $0.court == court && Calendar.current.isDate($0.start, inSameDayAs: day) }
    }

    mutating func start(_ court: Int, at time: Date) -> Entry? {
        guard current == nil else { return nil }
        let visit = Visit(court: court, start: time)
        current = visit
        if hasCheckedIn(court, on: time) { return .reentry }
        days.insert(visit, at: 0)
        return .checkIn
    }

    // Only the demo player's attendance survives a relaunch. No location samples are saved.
    private static let key = "demo.courtAttendance.v1"
    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }
    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
