import SwiftUI

/// Shared by group space, conversations, forwarded messages and history.
struct ActivityCard: View {
  static let height: CGFloat = 112
  let game: Session
  var accent:Color = brand
  @EnvironmentObject private var demo: Demo

  private var status: String {
    if game.state == "已取消" { return "已取消" }
    if game.ended { return "已结束" }
    return game.count >= game.cap ? "已满员" : "缺 \(game.cap - game.count) 人"
  }

  private var time: String {
    guard let date = demo.dates[game.id] else { return game.time }
    return date.formatted(.dateTime.month(.twoDigits).day(.twoDigits).hour().minute().locale(Locale(identifier: "zh_CN")))
  }

  private var format: String { game.title.contains("三对三") ? "半场 3v3" : game.title }
  private var place: String { courts[game.court].name }
  private var participants: [Int] {
    let sample = demo.hosted.contains(game.id) ? [0, 2] : [2, 3]
    return Array(sample.prefix(game.count))
  }

  private var cover: Clip {
    PhotoLibrary.image("angle\(game.court)", extension: "jpg").map(Clip.pic) ?? .sample(game.court)
  }

  var body: some View {
    NavigationLink(value: Route.game(game.id)) {
      GeometryReader { bounds in
        let width = bounds.size.width
        let gap: CGFloat = width < 300 ? 8 : 12
        HStack(spacing: gap) {
          MediaView(clip: cover)
            .frame(width: min(122, width * 0.325, max(56, width - 198)), height: Self.height)
            .allowsHitTesting(false)
          VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
              Image(systemName: "basketball").foregroundStyle(accent)
              Text("约球").foregroundStyle(accent)
              Divider().frame(height: 12).padding(.horizontal, 3)
              Text(time)
            }.font(.system(size: 14, weight: .semibold))
            Text(place).font(.system(size: 17, weight: .semibold))
            HStack(spacing: width < 300 ? 5 : 8) {
              HStack(spacing: -6) {
                ForEach(participants, id: \.self) { player in
                  PlayerFace(p: player, size: 23).overlay(Circle().stroke(.background, lineWidth: 1))
                }
              }
              Text(format).foregroundStyle(.secondary)
              Text(status).foregroundStyle(accent).layoutPriority(1)
            }.font(.system(size: 13, weight: .medium))
          }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
          Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            .padding(.trailing, 10)
        }
      }
      .frame(height: Self.height)
      .background(Color(uiColor: .secondarySystemBackground))
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .contentShape(Rectangle())
    }
    .buttonStyle(CourtPress())
    .accessibilityLabel("约球 " + place)
    .accessibilityValue([time, format, status].joined(separator: "，"))
  }
}
