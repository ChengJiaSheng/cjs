import SwiftUI

@main struct CourtApp: App {
  var body: some Scene { WindowGroup { Root() } }
}

private enum SectionTab: String {
  case explore = "探索"
  case chat = "聊天"
  case profile = "我的"
}

struct Root: View {
  @StateObject private var demo = Demo()
  @State private var explore = ExploreSession()
  @State private var selection = SectionTab.explore
  @State private var recenter = 0
  @State private var compose = false
  @Environment(\.accessibilityReduceMotion) private var reduce

  var body: some View {
    TabView(selection: $selection) {
      Tab(value: SectionTab.explore) {
        Flow {
          Nearby(recenter: recenter)
            .overlay(alignment: .bottom) { dock.opacity(max(0, 1 - explore.entryProgress * 1.8)) }
            .allowsHitTesting(explore.arrival == nil)
            .accessibilityHidden(explore.arrival != nil)
            .overlay {
              if let flight = explore.arrival {
                CourtArrival(flight: flight).ignoresSafeArea()
              }
            }
        }
          .toolbar(.hidden, for: .tabBar)
      }
      Tab(value: SectionTab.chat) {
        Flow { Inbox().safeAreaInset(edge: .bottom, spacing: 0) { dock } }
          .toolbar(.hidden, for: .tabBar)
      }
      Tab(value: SectionTab.profile) {
        Flow { Me().safeAreaInset(edge: .bottom, spacing: 0) { dock } }
          .toolbar(.hidden, for: .tabBar)
      }
    }
    .sheet(isPresented: $compose) { Composer() }
    .sheet(isPresented: $explore.showMatch) {
      MatchSheet { selection = .explore }
    }
    .task {
      do {
        try await Task.sleep(for: .seconds(max(0, explore.offerEnd.timeIntervalSinceNow)))
      } catch { return }
      explore.offersExpired = true
    }
    .task(id: demo.position.timestamp) { await demo.waitForArrival() }
    .task(id: explore.deadline) {
      guard let end = explore.deadline else { return }
      do { try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow))) } catch { return }
      if explore.deadline == end { explore.stop() }
    }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
      demo.objectWillChange.send()
    }
    .onChange(of: compose) { explore.composing = compose }
    .environment(explore)
    .environmentObject(demo)
    .tint(brand)
    .sensoryFeedback(.selection, trigger: selection)
  }

  private var dock: some View {
    HStack(spacing: 0) {
      destination(.explore, "map")
      Button {
        explore.showMatch = true
      } label: {
        VStack(spacing: 3) {
          Image(
            systemName: explore.deadline == nil ? "basketball" : "dot.radiowaves.left.and.right"
          )
          .font(.system(size: 21)).frame(height: 26)
          .symbolEffect(.variableColor.iterative, options:.repeating, isActive:explore.deadline != nil && !reduce)
          if let end = explore.deadline {
            MatchClock(until: end).font(.caption2.bold()).padding(.horizontal, 6).padding(
              .vertical, 2
            )
            .foregroundStyle(.black).background(Color.courtYellow, in: Capsule())
          } else {
            Text("匹配").font(.caption.weight(.medium))
          }
        }.frame(maxWidth: .infinity, minHeight: 58).contentShape(Rectangle())
      }.accessibilityLabel(explore.deadline == nil ? "匹配" : "管理匹配")
      Button {
        compose = true
      } label: {
        Image(systemName: "plus").font(.system(size: 25, weight: .semibold))
          .foregroundStyle(.black).frame(width: 56, height: 56)
          .background(Color.courtYellow, in: Circle())
      }.frame(maxWidth: .infinity).accessibilityLabel("发动态")
      destination(.chat, "bubble.left.and.bubble.right")
      destination(.profile, "person")
    }
    .foregroundStyle(.primary).buttonStyle(CourtPress())
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .padding(8).background(.regularMaterial, in: Capsule())
    .overlay(Capsule().stroke(.white.opacity(0.42), lineWidth: 0.8))
    .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    .padding(.horizontal, 14).padding(.bottom, 4)
  }

  private func destination(_ tab: SectionTab, _ symbol: String) -> some View {
    let on = selection == tab
    return Button {
      if tab == .explore && on { recenter += 1 }
      selection = tab
    } label: {
      VStack(spacing: 3) {
        Group {
          if tab == .profile {
            Avatar(i: 0, size: 26)
          } else {
            Image(systemName: on ? symbol + ".fill" : symbol).font(.system(size: 21))
          }
        }.frame(height: 26)
        Text(tab.rawValue).font(.caption.weight(on ? .bold : .medium))
      }.frame(maxWidth: .infinity, minHeight: 58)
        .background(.primary.opacity(on ? 0.075 : 0), in: Capsule()).contentShape(Rectangle())
    }.accessibilityAddTraits(on ? .isSelected : [])
  }
}
