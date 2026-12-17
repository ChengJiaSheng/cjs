import MapKit
import SwiftUI

struct Nearby: View {
  var recenter = 0
  @EnvironmentObject private var d: Demo
  @EnvironmentObject private var nav: Router
  @Environment(ExploreSession.self) private var state
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var points: [Int: CGPoint] = [:]
  @State private var selected: Int?
  @State private var focused: Int?
  @State private var lastCamera: MapCamera?
  @State private var layout = PinLayout()
  @State private var locationPoint: CGPoint?
  @State private var moving = false
  @State private var pulse = false
  @Environment(\.scenePhase) private var phase
  @State private var loadedFeed = false
  @State private var filterOpen = false
  @State private var locationPicker = false
  private var location: CLLocationCoordinate2D { d.position.coordinate }
  @State private var camera: MapCameraPosition = .region(region)
  static let region = MKCoordinateRegion(
    center: .init(latitude: 31.1900, longitude: Demo.origin.coordinate.longitude),
    span: .init(latitudeDelta: 0.027, longitudeDelta: 0.014))
  private var results: [Court] {
    state.filter.results(in: d)
  }
  private var matching: Bool {
    state.deadline != nil && phase == .active && !state.discovering && nav.path.isEmpty
      && !state.composing && !filterOpen && !locationPicker
  }
  private func select(_ id: Int?) {
    if let id, id != focused { focused = nil }
    withAnimation(
      reduce ? .easeOut(duration: 0.14) : .spring(duration: id == nil ? 0.28 : 0.35, bounce: 0.04)
    ) { selected = id }
  }
  private func focus(_ court: Court) {
    select(nil)
    focused = court.id
    // Keep a closer view, including the user's bearing and tilt.
    let target = MapCamera(
      centerCoordinate: court.point, distance: min(lastCamera?.distance ?? 3600, 3600),
      heading: lastCamera?.heading ?? 0, pitch: lastCamera?.pitch ?? 0)
    withAnimation(reduce ? nil : .easeInOut(duration: 0.42)) {
      camera = .camera(target)
    }
  }
  private var surface: some View {
    map
      .allowsHitTesting(!state.discovering)
      .accessibilityHidden(state.discovering)
      .overlay {
        // Keep both surfaces mounted. A tab change must not recreate MapKit or reset the feed.
        if state.discovering || loadedFeed {
          DiscoverFeed()
            .onAppear { loadedFeed = true }
            .opacity(state.discovering ? 1 : 0)
            .allowsHitTesting(state.discovering)
            .accessibilityHidden(!state.discovering)
        }
      }
      .overlay(alignment: .top) {
        header.opacity(max(0, 1 - state.entryProgress * 2))
      }
      .overlay(alignment: .bottom) {
        if let feedback = state.feedback {
          Text(feedback).font(.subheadline.bold()).padding(.horizontal, 18).padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule()).padding(.bottom, !state.discovering && (d.checked != nil || d.arrivalSite != nil) ? 162 : 96)
        }
      }
      .sheet(isPresented: $filterOpen) { FilterSheet(filter: state.filter) }
      .confirmationDialog("模拟定位", isPresented: $locationPicker, titleVisibility: .visible) {
        Button("滨江公园 · 东场") { d.simulateLocation(at: Demo.parkEast.coordinate) }
        ForEach(nearbyCourts) { c in Button(c.name) { d.simulateLocation(near: c) } }
        Button("远离球场") { d.simulateLocation(at: .init(latitude: 31.1929, longitude: 121.4572)) }
      }
      .toolbar(.hidden, for: .navigationBar)
  }
  private var reactive: some View {
    surface
      .onChange(of: state.filter) { focused = nil; select(nil) }
      .onChange(of: results.map(\.id)) {
        if let selected, !results.contains(where: { $0.id == selected }) { select(nil) }
      }
      .onChange(of: state.matchRevision) {
        select(nil)
        if state.deadline != nil {
          if state.offersExpired || results.allSatisfy({ !state.suitable($0.id, demo: d) }) {
            state.feedback = "附近暂时没有合适的队伍"
          }
        }
      }
      .onChange(of: d.posts.first?.id) {
        if let post = d.posts.first {
          state.feedback = post.c.map { "已发布到 " + courts[$0].name } ?? "已发布到个人空间"
        }
      }
      .task(id: state.feedback) {
        guard state.feedback != nil else { return }
        try? await Task.sleep(for: .seconds(2))
        if !Task.isCancelled { state.feedback = nil }
      }
  }
  var body: some View {
    reactive
      .onChange(of: recenter) {
        focused = nil
        state.discovering = false
        select(nil)
        var region = Self.region
        region.center = location
        withAnimation(reduce ? nil : .easeOut(duration: 0.38)) { camera = .region(region) }
        pulse = true
      }
      .task(id: pulse) {
        guard pulse else { return }
        try? await Task.sleep(for: .seconds(0.9))
        if !Task.isCancelled { pulse = false }
      }
      .sensoryFeedback(.impact(weight: .light), trigger: recenter)
  }

  private var header: some View {
    HStack(spacing: 16) {
      ForEach([false, true], id: \.self) { discover in
        let selected = discover == state.discovering
        Button {
          withAnimation(reduce ? nil : .easeOut(duration: 0.18)) {
            state.discovering = discover
          }
        } label: {
          Text(discover ? "发现" : "地图")
            .font(.title3.weight(selected ? .bold : .medium))
            .foregroundStyle(Color.primary.opacity(selected ? 1 : 0.62))
            .frame(minWidth: CourtStyle.target, minHeight: CourtStyle.target)
            .overlay(alignment: .bottom) {
              Circle().fill(Color.courtYellow).frame(width: 7, height: 7)
                .opacity(selected ? 1 : 0)
            }
            .shadow(color: Color(.systemBackground).opacity(state.discovering ? 0 : 0.65), radius: 3)
            .contentShape(Rectangle())
        }.buttonStyle(CourtPress()).accessibilityAddTraits(selected ? .isSelected : [])
      }
      Spacer()
      if !state.discovering {
        Menu {
          Button("球场列表", systemImage: "list.bullet") { nav.go(.courtBrowser) }
          Button("筛选", systemImage: "slider.horizontal.3") { filterOpen = true }
        } label: {
          Image(systemName: "slider.horizontal.3").font(.body.weight(.semibold))
            .foregroundStyle(.primary).frame(width: 36, height: 36)
            .background(.regularMaterial, in: Circle())
            .overlay(alignment: .topTrailing) {
              if state.filter != CourtFilter() {
                Circle().fill(Color.courtYellow).frame(width: 8, height: 8)
              }
            }
            .frame(width: CourtStyle.target, height: CourtStyle.target).contentShape(Circle())
        }.buttonStyle(.plain).tint(.primary).accessibilityLabel("球场列表和筛选")
      }
    }
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
    .padding(.horizontal, 20)
  }

  private var map: some View {
    GeometryReader { g in
      MapReader { proxy in
        Map(position: $camera) {}
          .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
          .mapControls {}
          .onTapGesture {
            if selected == nil { focused = nil }
            select(nil)
          }
          .onChange(of: camera.positionedByUser) { if camera.positionedByUser { focused = nil } }
          .onMapCameraChange(frequency: .continuous) { _ in
            moving = true
            locationPoint = proxy.convert(location, to: .local)
            points = nearbyCourts.reduce(into: [:]) { $0[$1.id] = proxy.convert($1.point, to: .local) }
          }
          .onChange(of: d.position.timestamp) {
            locationPoint = proxy.convert(location, to: .local)
          }
          .onMapCameraChange(frequency: .onEnd) { context in
            lastCamera = context.camera
            moving = false
          }
          .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
              if let origin = locationPoint {
                if matching {
                  MatchWaves(
                    origin: origin, targets: matchingPoints, reduced: reduce,
                    dimmed: selected != nil || state.showMatch
                  )
                  .allowsHitTesting(false).accessibilityHidden(true)
                }
                locationButton.position(origin)
              }
              pins(g.size)
            }.frame(width: g.size.width, height: g.size.height).clipped()
          }
      }
    }.ignoresSafeArea()
  }

  private var matchingPoints: [CGPoint] {
    guard selected == nil, !state.offersExpired else { return [] }
    return results.compactMap { court in
      guard layout.modes[court.id] == .summary, state.suitable(court.id, demo: d),
        !d.inRange(court.id)
      else { return nil }
      return points[court.id]
    }
  }

  private var locationButton: some View {
    Menu {
      Button("模拟定位", systemImage: "location") { locationPicker = true }
      Button("新增球场", systemImage: "plus") { nav.go(.choose) }
      Button("常打球场", systemImage: "star") { nav.go(.regular) }
    } label: {
      Circle().fill(.blue).frame(width: 16, height: 16)
        .overlay(Circle().stroke(.white, lineWidth: 2))
        .background(Circle().fill(.blue.opacity(0.12)).frame(width: 42, height: 42))
        .background { if pulse && !reduce { SearchWave().allowsHitTesting(false) } }
        .frame(width: 44, height: 44).contentShape(Circle())
    }.buttonStyle(.plain).accessibilityLabel("模拟当前位置")
  }

  // The location fix never moves to make room for a photo. Offset only its label.
  private func visiblePoints(in size: CGSize, ids: Set<Int>) -> [Int: CGPoint] {
    var display = points.filter { ids.contains($0.key) }
    guard let here = locationPoint else { return display }
    for (id, p) in display {
      let priority = id == focused
      guard abs(p.x - here.x) < (priority ? 100 : 64), abs(p.y - here.y) < (priority ? 120 : 58),
        priority || d.inRange(id), p.x > 0, p.x < size.width, p.y > 0, p.y < size.height
      else { continue }
      // Preserve the bearing when two nearby courts straddle the blue dot.
      let left = here.x >= 84 && (p.x < here.x || here.x > size.width - 84)
      let room = left ? here.x : size.width - here.x
      let offset = min(100, max(58, room - 80))
      display[id] = CGPoint(x: here.x + (left ? -offset : offset), y: p.y)
    }
    return display
  }

  private func pins(_ size: CGSize) -> some View {
    let ids = Set(results.map(\.id))
    let site = selected == nil ? d.arrivalSite : nil
    // Tie the reveal to the pin's actual travel, including interrupted camera animations.
    let approaching = focused.flatMap { points[$0] }.map {
      hypot($0.x - size.width / 2, $0.y - size.height / 2) > 54
    } ?? false
    let input = PinInput(
      points: visiblePoints(in: size, ids: ids), location: locationPoint, size: size,
      metrics: layout.metrics, active: selected, focused: focused, approaching: approaching,
      hasBar: selected == nil && (d.checked != nil || site.map(ids.contains) == true))
    let group = input.overviewPoint
    let target = site.flatMap { id -> CGPoint? in
      guard group == nil, let pin = input.points[id], (layout.modes[id] ?? .hidden) != .hidden else { return nil }
      return CGPoint(x: pin.x, y: pin.y + (layout.offsets[id] ?? 0))
    }
    return ZStack(alignment: .topLeading) {
      if let group {
        Button {
          withAnimation(reduce ? nil : .easeOut(duration: 0.32)) { camera = .region(Self.region) }
        } label: {
          Text(String(ids.count)).font(.headline.bold()).foregroundStyle(.black)
            .frame(width: 42, height: 42).background(Color.courtYellow, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2)).shadow(
              color: .black.opacity(0.13), radius: 4, y: 2)
        }.buttonStyle(CourtPress()).accessibilityLabel("展开 \(ids.count) 座球场").position(group)
      }
      ForEach(results) { c in
        if let p = input.points[c.id] {
          if let actual = points[c.id], actual != p, group == nil, selected == nil,
            layout.modes[c.id] != .hidden
          {
            Path { path in
              path.move(to: actual)
              path.addLine(to: p)
            }
            .stroke(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            .opacity(max(0, 1 - state.entryProgress * 4)).allowsHitTesting(false)
          }
          MapStory(
            c: c, point: p, size: size, open: selected == c.id, lift: layout.offsets[c.id] ?? 0,
            mode: group == nil ? layout.modes[c.id] ?? .hidden : .hidden,
            paused: moving || state.composing || selected != nil || state.discovering || state.showMatch
              || filterOpen || locationPicker || !nav.path.isEmpty,
            isArrivalSite: site == c.id && group == nil, focused: focused == c.id,
            focus: focus, select: select
          )
          .allowsHitTesting(state.entryProgress == 0)
          .zIndex(selected == c.id || site == c.id ? 2 : focused == c.id ? 1 : 0)
        }
      }
      if selected == nil, !state.discovering, target != nil || d.checked != nil {
        AttendanceBar(site: site, target: target ?? .zero,
                      compact: site.map { layout.modes[$0] != .summary } ?? false)
          .position(x: size.width / 2, y: size.height - 154)
          .transition(.opacity.combined(with: .offset(y: reduce ? 0 : 8)))
          .zIndex(3)
      }
    }.frame(width: size.width, height: size.height)
    .animation(.easeOut(duration: 0.23), value: site)
    .overlay {
      if results.isEmpty, state.feedback == nil {
        Button("没有符合条件的球场 · 重置") { state.filter = CourtFilter() }
          .buttonStyle(.plain).padding(.horizontal, 16).frame(height: 44)
          .background(.regularMaterial, in: Capsule())
          .position(x: size.width / 2, y: size.height - (d.checked == nil ? 154 : 210))
      }
    }
    .onPreferenceChange(PinMeasurement.self) { layout.metrics = $0 }
    .onChange(of: input, initial: true) { layout.update(input) }
  }
}

private struct SearchWave: View {
  @State private var spread = false
  var body: some View {
    Circle().stroke(Color.blue, lineWidth: 2)
      .frame(width: spread ? 98 : 22, height: spread ? 98 : 22)
      .opacity(spread ? 0 : 0.95)
      .onAppear { withAnimation(.easeOut(duration: 0.78)) { spread = true } }
  }
}

/// Screen-space waves track the projected location. Their radius is not a distance scale.
private struct MatchWaves: View {
  let origin: CGPoint
  let targets: [CGPoint]
  let reduced: Bool
  let dimmed: Bool
  @Environment(\.colorScheme) private var scheme
  @State private var start = Date.now

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduced)) { tick in
      Canvas { context, size in
        let time = reduced ? 0.0 : tick.date.timeIntervalSince(start)
        let warm = scheme == .dark ? Color.courtYellow : Color(red: 1, green: 0.76, blue: 0)
        let reach = min(400.0, size.width * 0.91)
        context.translateBy(x: origin.x, y: origin.y)
        func disk(_ radius: Double) -> Path {
          Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
        }
        if !reduced {
          // One leading rim and a softer wake, staggered so there is no dead frame.
          for offset in [0.0, 0.5] {
            let t = (time / 5.6 + offset).truncatingRemainder(dividingBy: 1)
            let radius = 24 + reach * t
            let strength = min(1, t * 14) * pow(1 - t, 1.25)
            let fill = Gradient(colors: [warm.opacity(0), warm.opacity(strength * 0.17)])
            context.fill(
              disk(radius),
              with: .radialGradient(
                fill, center: .zero, startRadius: radius * 0.60, endRadius: radius))
            context.stroke(disk(radius), with: .color(warm.opacity(0.9 * strength)), lineWidth: 1.6)
            // The sweep briefly traces the edges of matching player portraits.
            for target in targets {
              let x = target.x - origin.x
              let y = target.y - origin.y
              let phase = (radius - hypot(x, y) + 34) / 92
              if phase > 0 && phase < 1 {
                let r = 32 + phase * 7
                let ring = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                context.stroke(
                  ring, with: .color(warm.opacity(sin(phase * Double.pi) * 0.94)), lineWidth: 2.3)
              }
            }
          }
        }
        let radius = 32.0 + sin(time * 2.24) * 3
        context.stroke(disk(radius), with: .color(warm.opacity(0.38)), lineWidth: 1.2)
        for side in [0.0, Double.pi] {
          let angle = side + time * 1.38
          var arc = Path()
          arc.addArc(
            center: .zero, radius: radius, startAngle: .radians(angle - 0.88),
            endAngle: .radians(angle), clockwise: false)
          context.stroke(arc, with: .color(warm), style: StrokeStyle(lineWidth: 3, lineCap: .round))
          let tip = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
          context.fill(
            Path(ellipseIn: CGRect(x: tip.x - 3, y: tip.y - 3, width: 6, height: 6)),
            with: .color(warm))
        }
      }.opacity(dimmed ? 0.36 : 1)
    }
  }
}
