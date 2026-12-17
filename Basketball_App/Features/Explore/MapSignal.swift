import SwiftUI

enum SignalKind: String, CaseIterable {
  case post = "动态"
  case match = "匹配"
  case game = "球局"
}

struct MapSignal: View {
  let kind: SignalKind
  let post: Post?
  let game: Session?
  let offer: LocalOffer
  var body: some View {
    HStack(spacing: 7) {
      switch kind {
      case .post:
        if let post {
          Avatar(i: post.author, size: 29)
          VStack(alignment: .leading, spacing: 2) {
            Text(post.mapLine).font(.subheadline.bold())
            Text(names[post.author] + " · " + post.time).font(.caption2).foregroundStyle(.secondary)
          }
        }
      case .game:
        if let game {
          VStack(alignment: .leading, spacing: 2) {
            Text(game.time).font(.subheadline.bold())
            Text(game.title + " · " + (game.count >= game.cap ? "满员" : "缺\(game.cap-game.count)人"))
              .font(.caption2.weight(.medium))
          }.foregroundStyle(.black)
        }
      case .match:
        VStack(alignment: .leading, spacing: 2) {
          Text(offer.headline).font(.subheadline.bold())
          Text(offer.detail).font(.caption.weight(.medium))
        }
      }
    }.lineLimit(1).fixedSize().padding(.horizontal, 11).frame(height: 50)
      .background(
        kind == .game ? Color.courtYellow : Color(.systemBackground), in: .rect(cornerRadius: 17)
      )
      .shadow(color: .black.opacity(0.13), radius: 6, y: 2)
  }
}

struct OfferPanel: View {
  let court: Int
  @Environment(ExploreSession.self) private var state
  @EnvironmentObject private var nav: Router
  var body: some View {
    let offer = LocalOffer.samples[court]
    let request = state.requests[court]
    let accepted = state.accepted.contains(court)
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(offer.headline).font(.title3.bold())
        Spacer()
        Text("对方剩余").font(.caption).foregroundStyle(.secondary)
        MatchClock(until: state.offerEnd).font(.footnote.bold())
      }
      Button {
        nav.go(.local(offer.player, court))
      } label: {
        HStack(spacing: 14) {
          Avatar(i: offer.player, size: 52)
          VStack(alignment: .leading, spacing: 4) {
            Text(names[offer.player] + (offer.count > 1 ? "和队友" : "")).font(.headline)
            Text(offer.detail).font(.subheadline).foregroundStyle(.secondary)
          }
        }
      }
      Button(
        accepted
          ? "已接受 · 发消息"
          : request != nil
            ? "已申请，等待回应" : offer.opponent || state.plan.intent == .recruit ? "发出邀请" : "申请加入"
      ) {
        if accepted {
          nav.go(.thread(privateID(offer.player)))
        } else {
          state.requests[court] = .now
        }
      }.buttonStyle(CourtAction()).disabled(request != nil && !accepted)
      if request != nil && !accepted {
        Text("演示中，球友将在 3 秒后回应").font(.caption).foregroundStyle(.secondary)
      }
    }.buttonStyle(.plain)
      .task(id: request) {
        guard let request, !accepted else { return }
        try? await Task.sleep(for: .seconds(max(0, 3.05 + request.timeIntervalSinceNow)))
        if !Task.isCancelled && state.requests[court] == request { state.accepted.insert(court) }
      }
  }
}
