import SwiftUI

struct ChatPerson {
  let name: String
  let portrait: String
}
struct ChatGroup {
  var title: String
  var members: Set<Int>
}
struct ChatRequest: Identifiable {
  let id: Int
  let reason: String
}
struct ThreadFlags {
  var pinned = false
  var muted = false
  var unread = false
  var hidden = false
  var cleared = false
}
struct Relations {
  var friends: Set<Int> = [0, 1, 4, 6, 7]
  var favorites: Set<Int> = [1]
  var blocked = Set<Int>()
}
struct ChatState {
  let people: [Int: ChatPerson] = [
    0: .init(name: "阿凯", portrait: "person1"), 1: .init(name: "林可", portrait: "person2"),
    4: .init(name: "大熊", portrait: "person3"), 6: .init(name: "许阳", portrait: "sideline1"),
    7: .init(name: "小齐", portrait: "sideline3"), 8: .init(name: "阿杰", portrait: "sideline0"),
    9: .init(name: "小陈", portrait: "sideline2"),
    1003: .init(name: "麦子", portrait: "sideline3"), 1004: .init(name: "阿哲", portrait: "angle2"),
    1005: .init(name: "小北", portrait: "film1"), 1006: .init(name: "七七", portrait: "film2"),
    1001: .init(name: "阿南", portrait: "angle0"), 1002: .init(name: "小夏", portrait: "film0"),
  ]
  var relations = Relations()
  var groups = [
    2: ChatGroup(title: "滨江夜篮", members: [1, 0, 4, 8, 9, 6, 1001, 1002, 1003, 1004, 1005, 1006]),
    3: ChatGroup(title: "西岸篮球俱乐部", members: [4, 1]),
    5: ChatGroup(title: "周三半场", members: [6, 7]),
  ]
  var requests = [
    ChatRequest(id: 8, reason: "共同球场 · 滨江公园篮球场"), ChatRequest(id: 9, reason: "同场球局 · 落日半场"),
  ]
  var flags: [Int: ThreadFlags] = [
    1: .init(pinned: true), 2: .init(pinned: true, unread: true), 0: .init(unread: true),
  ]
  var messages = [Int: [Line]]()
  var notes = [Int: String]()
  var pending = Set<Int>()
  var left = Set<Int>()
  var extras = [2: GroupPreferences(announcement: "今晚走东门，西门施工")]
  var backgrounds = [Int: Int]()
  var savedLines = Set<UUID>()
  var removedLines = Set<UUID>()
  var reactions = [UUID: String]()
  var reported = Set<Int>()
  var order = [1, 2, 0, 3, 4, 5, 6, 7]
  var times = [
    1: "19:41", 2: "19:36", 0: "19:12", 3: "17:20", 4: "16:20", 5: "昨天", 6: "周一", 7: "周日",
  ]
  let initial = [
    1: "我到东门啦", 2: "阿凯：今晚谁带球？", 0: "那个后撤步也太帅了", 3: "周六上午见", 4: "明天练投吗", 5: "照片发群里啦",
    6: "好，明天见", 7: "明晚见", 8: "昨天穿白色球衣的是你吗？", 9: "上次的合照发你一份？",
  ]
  func state(_ id: Int) -> ThreadFlags { flags[id] ?? ThreadFlags() }
  mutating func touch(_ id: Int) {
    order.removeAll { $0 == id }
    order.insert(id, at: 0)
    flags[id, default: .init()].hidden = false
    times[id] = "刚刚"
  }
  mutating func add(_ id: Int) {
    requests.removeAll { $0.id == id }
    pending.remove(id)
    relations.friends.insert(id)
    touch(id)
  }
  mutating func remove(_ id: Int) {
    requests.removeAll { $0.id == id }
    pending.remove(id)
    relations.friends.remove(id)
    relations.favorites.remove(id)
    flags[id, default: .init()].hidden = true
    flags[id]?.pinned = false
  }
  mutating func clear(_ id: Int) {
    messages[id] = []
    flags[id, default: .init()].cleared = true
    flags[id]?.unread = false
  }
}

// The directory and timeline consume display data without owning game membership.
protocol ChatContext {
  func presentAtCourt(_ id: Int) -> Bool
  func roomTitle(_ id: Int) -> String
  func preview(_ id: Int) -> String
}
extension Demo: ChatContext {
  func presentAtCourt(_ id: Int) -> Bool { publicCourtPresence.contains(id) }
  var publicCourtPresence: Set<Int> { [0] }
  var chatGroups: [Int] {
    (chat.groups.keys.sorted()
      + games.filter { joined.contains($0.id) && $0.state != "已取消" }.map { 10 + $0.id }).filter {
        !chat.left.contains($0)
      }
  }
  var recentChats: [Int] {
    let eligible = chat.relations.friends.union(chatGroups)
    return (chat.order + chatGroups.filter { !chat.order.contains($0) }).filter {
      eligible.contains($0) && !chat.state($0).hidden
    }
  }
  func roomTitle(_ id: Int) -> String {
    if let note = chat.notes[id], !note.isEmpty { return note }
    return chat.people[id]?.name ?? chat.groups[id]?.title ?? games.first { $0.id + 10 == id }?
      .title
      ?? "群聊"
  }
  func opening(_ id: Int) -> String {
    if chat.state(id).cleared { return "" }
    if let g = games.first(where: { $0.id + 10 == id }) {
      return "这里是" + courts[g.court].name + "，打完一起发照片吧。"
    }
    return chat.initial[id] ?? ""
  }
  func preview(_ id: Int) -> String {
    if let last = lines(id).last {
      let prefix = chat.people[id] == nil && last.sender != 0 ? playerName(last.sender) + "：" : ""
      return prefix + summary(last.content)
    }
    return ""
  }
}
func playerID(_ chat: Int) -> Int { [0: 1, 1: 2, 4: 3][chat] ?? chat }
func privateID(_ player: Int) -> Int { [1: 0, 2: 1, 3: 4][player] ?? player }
struct GroupPreferences {
  var announcement = ""
  var nickname = ""
  var showNames = true
  var invites = true
  var invited = Set<Int>()
}
struct Line: Identifiable {
  let id: UUID
  let sender: Int
  let content: Bubble
  let quote: String?
  init(_ sender: Int, _ content: Bubble, _ quote: String? = nil, id: UUID = UUID()) {
    self.sender = sender
    self.content = content
    self.quote = quote
    self.id = id
  }
}
extension Demo {
  func summary(_ b: Bubble) -> String {
    switch b {
    case .location: return "[位置] 滨江公园东门"
    case .text(let t): return t
    case .voice(_, let seconds): return "[语音] \(seconds) 秒"
    case .photo, .picture, .localPhoto: return "[图片]"
    case .video: return "[视频]"
    case .court(let c): return "[球场] " + courts[c].name
    case .game(let g): return "[球局] " + games[g].title
    case .profile(let p): return "[球员] " + playerName(p)
    case .post(let id): return "[动态] " + (posts.first { $0.id == id }?.caption ?? "暂不可用")
    }
  }
  func playerName(_ p: Int) -> String { p == 0 ? names[0] : roomTitle(privateID(p)) }
  func members(_ i: Int) -> [Int] {
    Array((chat.groups[i]?.members ?? [0, 1]).union(chat.extras[i]?.invited ?? [])).sorted()
  }
  func lines(_ i: Int) -> [Line] {
    let sent = (chat.messages[i] ?? []).filter { !chat.removedLines.contains($0.id) }
    guard !chat.state(i).cleared else { return sent }
    let group = chat.people[i] == nil
    let author = playerID(group ? (members(i).first ?? 0) : i)
    var history = [Line]()
    func put(_ p: Int, _ b: Bubble, _ q: String? = nil) {
      let id = UUID(
        uuidString: String(format: "00000000-0000-0000-%04x-%012x", i & 65535, history.count))!
      history.append(Line(p, b, q, id: id))
    }
    if i == 2 {
      put(1, .game(1))
      put(2, .video(0))
      put(3, .picture("sideline1"))
      put(1, .picture("film2"))
      put(2, .picture("sideline0"))
      put(2, .text("今晚谁带球？"))
      put(1, .text("我带，已经出门了"), "林可  今晚谁带球？")
      put(3, .game(0))
      put(0, .text("算我一个！"))
      put(2, .text("那正好六个"))
    } else if !opening(i).isEmpty {
      put(author, .text(opening(i)))
      if i == 4 {
        put(author, .photo(0))
        put(author, .text("东边这块场地刚翻新了"))
        put(0, .text("好啊，还是老时间？"))
        put(author, .text("七点怎么样？"))
        put(0, .text("七点见 🏀"))
      }
      if group, games.indices.contains(i - 10) { put(author, .game(i - 10)) }
    }
    return (history + sent).filter { !chat.removedLines.contains($0.id) }
  }
  func deliver(_ b: Bubble, to i: Int, quote: String? = nil) {
    if case .post(let id) = b, chatGroups.contains(i) {
      groupShares[i, default: []].removeAll { $0.post == id }
      groupShares[i, default: []].insert(GroupShare(post: id, sender: 0), at: 0)
    }
    chat.messages[i, default: []].append(Line(0, b, quote))
    chat.touch(i)
  }
}
