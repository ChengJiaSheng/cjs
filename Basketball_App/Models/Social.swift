import SwiftUI

struct Session: Identifiable {
    var id: Int, court: Int, title: String, time: String, count: Int, cap: Int
    var state = "公共场地 · 未预订"
    var ended: Bool { state == "已结束" }
}

enum Bubble: Equatable {
    case voice(Data, Int), localPhoto(UIImage)
    case picture(String)
    case location
    case video(Int), post(UUID), profile(Int)
    case text(String)
    case photo(Int)
    case court(Int)
    case game(Int)
}

struct Presence: Identifiable {
    var id: Int, days: Int, peers: Int, sessions: Int, notes: Int
    var eligible: Bool { days >= 5 && peers >= 3 }
    var score: Int { min(30, days * 2) + min(40, peers * 4) + min(20, sessions * 4) + min(10, notes * 2) }
}

struct Post: Identifiable {
    let id = UUID()
    var c: Int?
    var author: Int
    var caption: String
    var clip: Clip?
    var game: Int? = nil
    var time = "刚刚"
    var likes = 0
    var liked = false
    var replies: [String] = []
}
