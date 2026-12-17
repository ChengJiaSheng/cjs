import SwiftUI

extension CourtFilter {
  func results(in demo: Demo) -> [Court] {
    nearbyCourts.filter { includes($0, demo: demo) }.sorted { demo.metres($0.id) < demo.metres($1.id) }
  }
}

struct CourtListPage: View {
  @EnvironmentObject private var demo: Demo
  @Environment(ExploreSession.self) private var explore
  @State private var filtering = false

  var body: some View {
    CourtBrowser(results: explore.filter.results(in: demo))
      .navigationTitle("球场列表")
      .toolbar {
        Button("筛选", systemImage: "slider.horizontal.3") { filtering = true }
      }
      .tint(.primary)
      .sheet(isPresented: $filtering) { FilterSheet(filter: explore.filter) }
  }
}

private struct CourtBrowser: View {
  @EnvironmentObject private var demo: Demo
  @Environment(ExploreSession.self) private var explore
  var results: [Court]
  var body: some View {
    @Bindable var state = explore
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 22) {
          ForEach([false, true], id: \.self) { regular in
            Button {
              state.regular = regular
            } label: {
              Text(regular ? "常打" : "附近").font(.title3.bold())
                .foregroundStyle(state.regular == regular ? .primary : .secondary)
                .frame(minHeight: 44)
                .overlay(alignment: .bottom) {
                  if regular == state.regular {
                    Capsule().fill(Color.courtYellow).frame(width: 26, height: 4)
                  }
                }
            }
          }
          Spacer()
          Text("距离优先").font(.subheadline).foregroundStyle(.secondary)
        }
        let shown = results.filter { !state.regular || demo.regular.contains($0.id) }
        if shown.isEmpty {
          ContentUnavailableView(
            state.regular ? "暂无符合条件的常打球场" : "附近暂无符合条件的球场", systemImage: "basketball")
          Button("查看附近全部球场") {
            state.regular = false
            state.filter = CourtFilter()
          }
        }
        ForEach(shown) { c in
          NavigationLink(value: Route.court(c.id)) {
            HStack(spacing: 14) {
              MediaView(clip: .sample(c.id)).frame(width: 124, height: 132).clipShape(
                .rect(cornerRadius: 17)
              ).allowsHitTesting(false)
              VStack(alignment: .leading, spacing: 8) {
                Text(c.name).font(.headline)
                Text(
                  demo.distance(c.id) + " · " + c.type + " · "
                    + (c.price.hasPrefix("¥") ? "收费" : c.price)
                ).font(.footnote).foregroundStyle(.secondary)
                Spacer(minLength: 10)
                Text("现场" + demo.pin(c.id)).font(.body.weight(.semibold))
                Text(demo.scene(c.id).components(separatedBy: " · ").last ?? "").font(.footnote)
                  .foregroundStyle(.secondary)
              }.padding(.vertical, 6)
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
          }
          Divider()
        }
        NavigationLink("找不到球场？补录球场", value: Route.choose).font(.subheadline).foregroundStyle(
          .secondary
        ).frame(minHeight: 44)
      }.padding(.horizontal, 20).padding(.bottom, 20)
    }.buttonStyle(CourtPress())
  }
}

struct FilterSheet: View {
  @Environment(ExploreSession.self) private var explore
  @EnvironmentObject private var demo: Demo
  @Environment(\.dismiss) private var dismiss
  @State var filter: CourtFilter
  private func options<V: Hashable>(
    _ title: String, _ values: [V], _ value: Binding<V>, name: @escaping (V) -> String
  ) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title).font(.headline)
      HStack(spacing: 8) {
        ForEach(values, id: \.self) { item in
          Button {
            value.wrappedValue = item
          } label: {
            Text(name(item)).font(.subheadline.weight(.medium))
              .foregroundStyle(value.wrappedValue == item ? Color.black : Color.primary)
              .frame(maxWidth: .infinity, minHeight: 44)
              .background(
                value.wrappedValue == item ? Color.courtYellow : Color.primary.opacity(0.06),
                in: Capsule())
          }.accessibilityAddTraits(value.wrappedValue == item ? .isSelected : [])
        }
      }
    }
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 23) {
        HStack {
          Text("筛选球场").font(.title2.bold())
          Spacer()
          Button("重置") { filter = CourtFilter() }.frame(minWidth: 44, minHeight: 44)
          Button("关闭", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).frame(
            width: 44, height: 44)
        }
        options("距离", [0, 1, 3, 5], $filter.radius) { $0 == 0 ? "不限" : "\($0) km" }
        options("场地", ["全部", "室外", "室内"], $filter.venue) { $0 }
        options("现场", ["全部", "有人在打", "有球局"], $filter.live) { $0 }
        Toggle("只看免费球场", isOn: $filter.free).tint(.courtYellow)
      }.padding(22)
    }.buttonStyle(CourtPress())
      .safeAreaInset(edge: .bottom) {
        Button("查看 \(filter.results(in: demo).count) 座球场") {
          explore.filter = filter
          dismiss()
        }.buttonStyle(CourtAction()).padding(.horizontal, 20).padding(.bottom, 8)
      }.presentationDetents([.height(556), .large]).presentationDragIndicator(.visible)
      .presentationBackground(Color(.systemBackground))
  }
}
