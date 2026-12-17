import CoreLocation
import SwiftUI

extension Color {
  static let courtYellow = Color(red: 1, green: 0.866, blue: 0.02)
}

struct CourtAction: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.body.bold()).foregroundStyle(.black)
      .frame(maxWidth: .infinity, minHeight: 50)
      .background(Color.courtYellow, in: Capsule()).opacity(configuration.isPressed ? 0.72 : 1)
  }
}

struct CourtFilter: Equatable {
  var radius = 0
  var venue = "全部"
  var live = "全部"
  var free = false
  func includes(_ court: Court, demo: Demo) -> Bool {
    let id = court.id
    if radius > 0 && demo.metres(id) > Double(radius * 1000) { return false }
    if venue != "全部" && venue != court.type { return false }
    if free && court.price != "免费" { return false }
    if live == "有球局" { return !demo.openGames(id).isEmpty }
    if live == "有人在打" { return !["待更新", "0 人"].contains(demo.pin(id)) }
    return true
  }
}

enum MatchIntent: String, CaseIterable {
  case casual = "找人一起打"
  case join = "加入队伍"
  case recruit = "队伍缺人"
  case versus = "找队对抗"
  var team: Bool { self == .recruit || self == .versus }
  var symbol: String {
    switch self {
    case .casual: "basketball"
    case .join: "person.badge.plus"
    case .recruit: "person.2"
    case .versus: "flag.checkered.2.crossed"
    }
  }
  var detail: String {
    switch self {
    case .casual: "看看附近谁也想打"
    case .join: "加入一支还缺人的队伍"
    case .recruit: "已有队友，想补齐阵容"
    case .versus: "找另一队切磋"
    }
  }
}

struct MatchPlan {
  var intent = MatchIntent.casual
  var people = 1
  var needed = 1
  var radius = 3
  var court: Int?
  var play = "不限"
  var minutes = 30
  var area: String { court.map { courts[$0].name } ?? "附近 \(radius) km" }
}

@Observable final class ExploreSession {
  var arrival: ArrivalFlight?
  var entryProgress: CGFloat = 0
  var discovering = false
  var regular = false
  var filter = CourtFilter()
  var showMatch = false
  var composing = false
  var plan = MatchPlan()
  var deadline: Date?
  #if targetEnvironment(simulator)
    init() {
      if ProcessInfo.processInfo.arguments.contains("-previewMatching") {
        start(MatchPlan())
      }
    }
  #endif
  var offersExpired = false
  let offerEnd = Date.now.addingTimeInterval(1180)
  var accepted = Set<Int>()
  var requests = [Int: Date]()
  var feedback: String?
  var matchRevision = 0

  func start(_ next: MatchPlan) {
    if deadline == nil || next.minutes != plan.minutes {
      deadline = Date.now.addingTimeInterval(Double(next.minutes * 60))
    }
    plan = next
    discovering = false
    matchRevision += 1
  }
  func stop() {
    deadline = nil
    showMatch = false
    requests.removeAll()
    accepted.removeAll()
    feedback = "匹配已结束"
    matchRevision += 1
  }
}

extension Demo {
  func openGames(_ id: Int) -> [Session] {
    games.filter { $0.court == id && !$0.ended && $0.state != "已取消" && !clubGames.contains($0.id) }
  }
  func metres(_ id: Int) -> CLLocationDistance {
    Demo.playingAreas[id].map { position.distance(from: $0) }.min() ?? .infinity
  }
  func distance(_ id: Int) -> String {
    let m = metres(id)
    if m < 1000 { return "\(Int(m.rounded(.up))) m" }
    return String(format: "%.1f km", m / 1000)
  }
  func inRange(_ id: Int) -> Bool { metres(id) <= Self.checkInRadius }
  // Independent of map filters, zoom, panning and which story is open.
  var closestSite: Int? {
    nearbyCourts.map(\.id).filter(inRange).min { metres($0) < metres($1) }
  }
  var arrivalSite: Int? { settled && checked == nil ? closestSite : nil }
  func canEnter(_ id: Int) -> Bool { arrivalSite == id }
  func total(_ id: Int) -> Int { [11, 2, 0, 0][id] + records.filter { $0 == id }.count }
  func entryTitle(_ id: Int) -> String {
    attendance.hasCheckedIn(id, on: .now) ? "入场" : "打卡并入场"
  }
  func enter(_ id: Int) -> CourtAttendance.Entry? {
    guard canEnter(id), let entry = attendance.start(id, at: .now) else { return nil }
    publicVisit = false
    return entry
  }
  func leave() {
    attendance.current = nil
    publicVisit = false
  }
}

struct LocalOffer {
  let player: Int
  let count: Int
  let needs: Int
  let game: String
  let opponent: Bool
  var headline: String { "\(count) 人找" + (opponent ? "对手" : "队友") }
  var detail: String { game + " · " + (opponent ? "等一队" : "缺 \(needs) 人") }
  static let samples = [
    LocalOffer(player: 1, count: 2, needs: 1, game: "3v3", opponent: false),
    LocalOffer(player: 2, count: 3, needs: 3, game: "3v3", opponent: true),
    LocalOffer(player: 3, count: 1, needs: 2, game: "3v3", opponent: false),
  ]
}

extension ExploreSession {
  func suitable(_ id: Int, demo: Demo) -> Bool {
    let offer = LocalOffer.samples[id]
    guard plan.court.map({ $0 == id }) ?? (demo.metres(id) <= Double(plan.radius * 1000)),
      plan.play == "不限" || plan.play.contains(offer.game)
    else { return false }
    switch plan.intent {
    case .casual: return true
    case .join: return !offer.opponent && plan.people <= offer.needs
    case .recruit: return !offer.opponent && plan.needed == offer.count
    case .versus: return offer.opponent && plan.needed == offer.count && plan.people == offer.needs
    }
  }
}
