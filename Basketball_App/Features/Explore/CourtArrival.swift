import SwiftUI

struct ArrivalFlight {
  let court: Int
  let center: CGPoint
  let compact: Bool
  let first: Bool
  let speed: CGFloat
  var landing: TimeInterval { 0.31 }
  var readTime: TimeInterval { landing + (first ? 0.38 : 0.22) }
  var revealStart: TimeInterval { readTime + 0.045 }
  var revealTime: TimeInterval { 0.48 - 0.04 * speed }
  var duration: TimeInterval { revealStart + revealTime }
}

struct VisitClock: View {
  let start: Date
  var body: some View {
    TimelineView(.periodic(from: start, by: 1)) { tick in
      let elapsed = max(0, Int(tick.date.timeIntervalSince(start)))
      let time = elapsed < 3600
        ? String(format: "%02d:%02d", elapsed / 60, elapsed % 60)
        : String(format: "%d:%02d:%02d", elapsed / 3600, elapsed / 60 % 60, elapsed % 60)
      Text("在场 " + time).monospacedDigit().fixedSize()
    }
  }
}

struct AttendanceBar: View {
  let site: Int?
  let target: CGPoint
  let compact: Bool
  @EnvironmentObject private var demo: Demo
  @Environment(ExploreSession.self) private var state
  @Environment(\.accessibilityReduceMotion) private var reduce

  var body: some View {
    Group {
      if let visit = demo.attendance.current {
        HStack(spacing: 12) {
          VisitClock(start: visit.start).font(.subheadline.bold())
            .accessibilityHint(courts[visit.court].name)
          Divider().frame(height: 15)
          Button { demo.leave() } label: {
            Text("退场").font(.subheadline.weight(.medium))
              .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
          }.buttonStyle(CourtPress())
        }
        .padding(.leading, 19).padding(.trailing, 12)
        .background(.regularMaterial, in: Capsule())
        .transition(.asymmetric(
          insertion: .opacity.animation(.easeOut(duration: 0.14).delay(state.arrival == nil ? 0.12 : 0.38)),
          removal: .opacity))
      } else if let site {
        EntrySlider(court: site) { speed in
          if let entry = demo.enter(site) {
            state.arrival = ArrivalFlight(court: site, center: target, compact: compact,
                                          first: entry == .checkIn, speed: speed)
          }
        }.id(site)
          .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.13))))
      }
    }
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
    .shadow(color: .black.opacity(0.14), radius: 9, y: 3)
    .animation(reduce ? .easeOut(duration: 0.14) : .spring(duration: 0.34, bounce: 0.1), value: demo.checked)
  }
}

/// A little travel back after the cue is normal when lifting a thumb.
private enum EntryTravel {
  static let ready: CGFloat = 0.88
  static let cancel: CGFloat = 0.80
}

private struct EntrySlider: View {
  let court: Int
  let commit: (CGFloat) -> Void
  @EnvironmentObject private var demo: Demo
  @Environment(ExploreSession.self) private var state
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduce
  @GestureState private var dragging = false
  @State private var ready = false
  @State private var finishing = false
  private let travel: CGFloat = 192
  private var progress: CGFloat { state.entryProgress }
  private var thumbX: CGFloat { 27 + travel * progress }
  private var releaseHint: String {
    demo.attendance.hasCheckedIn(court, on: .now) ? "松开入场" : "松开打卡"
  }

  private func fraction(_ drag: DragGesture.Value) -> CGFloat {
    guard drag.startLocation.x <= 66, abs(drag.translation.height) < 66,
          phase == .active else { return 0 }
    return min(1, max(0, drag.translation.width / travel))
  }

  private func advance(_ drag: DragGesture.Value, released: Bool) {
    guard !finishing, state.arrival == nil, demo.checked == nil else { return }
    let distance = fraction(drag)
    state.entryProgress = distance
    if distance >= EntryTravel.ready { ready = true }
    if distance < EntryTravel.cancel { ready = false }
    guard released, ready else { return }

    finishing = true
    let speed = min(1, max(0, drag.velocity.width / 1000))
    let duration = max(0.06, (1 - distance) * 0.6)
    withAnimation(reduce ? nil : .easeOut(duration: duration)) {
      state.entryProgress = 1
    } completion: {
      guard finishing, state.entryProgress == 1 else { return }
      commit(speed)
      reset()
    }
  }

  private func reset() {
    ready = false
    finishing = false
    state.entryProgress = 0
  }

  var body: some View {
    ZStack {
      Capsule().fill(Color.courtYellow)
        .overlay(Capsule().fill(.white.opacity((ready ? 0.72 : 0.38) * progress * progress))
          .animation(reduce ? nil : .easeOut(duration: 0.1), value: ready))
        .overlay {
          EntryInk()
            .mask(alignment: .leading) { Rectangle().frame(width: thumbX) }
            .clipShape(Capsule())
            .opacity(min(1, max(0, (progress - 0.06) / 0.17)))
            .opacity(ready ? 0 : 1)
            .animation(reduce ? nil : .easeOut(duration: 0.08), value: ready)
        }
        .overlay(Capsule().strokeBorder(.white, lineWidth: 2))
      VStack(spacing: 1) {
        Text(demo.entryTitle(court)).font(.headline.bold())
        Label(courts[court].name, systemImage: "mappin")
          .labelStyle(.titleAndIcon).font(.caption.weight(.medium))
      }
      .lineLimit(1).minimumScaleFactor(0.85).frame(width: 136)
      .foregroundStyle(.black).opacity(max(0, 1 - progress * 4))
      Text(releaseHint)
        .font(.callout.bold()).foregroundStyle(.black)
        .fixedSize().offset(x: -14, y: ready || reduce ? 0 : 4)
        .opacity(ready ? 1 : 0)
        .animation(reduce ? nil : .easeOut(duration: 0.10), value: ready)
      HStack(spacing: 2) {
        ForEach(0..<3) { i in
          Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
            .opacity(0.70 + Double(i) * 0.15)
            .offset(x: reduce ? 0 : 4 * sin(.pi * progress - Double(i) * 0.32))
        }
      }.foregroundStyle(.black).opacity(ready ? 0 : min(1, (1 - progress) * 4))
        .position(x: 213, y: 26)
      Avatar(i: 0, size: 44).overlay(Circle().stroke(.white, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.17), radius: 3, y: 1)
        .scaleEffect(reduce ? 1 : 1 + 0.075 * min(1, progress * 10))
        .position(x: thumbX, y: 26)
    }
    .frame(width: 246, height: 52)
    .contentShape(Capsule())
    .gesture(DragGesture(minimumDistance: 2)
      .updating($dragging) { _, active, _ in active = true }
      .onChanged { advance($0, released: false) }
      .onEnded { advance($0, released: true) })
    .onChange(of: dragging) { _, active in
      guard !active, !finishing, progress > 0 else { return }
      withAnimation(reduce ? .easeOut(duration: 0.16) : .spring(duration: 0.36, bounce: 0)) {
        reset()
      }
    }
    .sensoryFeedback(.selection, trigger: ready) { _, showHint in showHint }
    .onChange(of: phase) { if phase != .active { reset() } }
    .onDisappear { reset() }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(demo.entryTitle(court) + "，" + courts[court].name)
    .accessibilityValue(ready ? releaseHint : "")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction { commit(0) }
  }
}

/// A cropped print of the poster, uncovered only on the travelled side.
private struct EntryInk: View {
  var body: some View {
    Canvas { context, _ in
      let white = GraphicsContext.Shading.color(.white.opacity(0.68))
      let pen = StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
      var ball = context
      ball.translateBy(x: 18, y: 32)
      ball.rotate(by: .degrees(-27))
      ball.scaleBy(x: 0.24, y: 0.24)
      ball.stroke(Path(ellipseIn: CGRect(x: -145, y: -145, width: 290, height: 290)),
                  with: white, style: pen)
      ball.stroke(CourtInk.seams, with: white, style: pen)

      var brush = context
      brush.translateBy(x: 65, y: -27)
      brush.scaleBy(x: 0.41, y: 0.34)
      brush.stroke(CourtInk.marks, with: white, style: pen)
      brush.stroke(CourtInk.marks.offsetBy(dx: 7, dy: -1), with: white, lineWidth: 2)

      var streaks = Path()
      for i in 0..<3 {
        let x = CGFloat(i) * 12
        streaks.move(to: CGPoint(x: 114 + x, y: 43 - CGFloat(i) * 2))
        streaks.addQuadCurve(to: CGPoint(x: 146 + x, y: i == 1 ? 5 : 11),
                             control: CGPoint(x: 128 + x, y: 21))
        streaks.addLine(to: CGPoint(x: 126 + x, y: 34))
        streaks.closeSubpath()
      }
      context.fill(streaks, with: white)
    }
    .allowsHitTesting(false).accessibilityHidden(true)
  }
}

/// Drag and playback share one motion curve. The thumb stays under the finger;
/// each layer of the poster catches up at a different point in the swipe.
struct EntryReveal: View, Animatable {
  let court: Court
  let center: CGPoint
  let compact: Bool
  let total: Int
  let size: CGSize
  var progress: CGFloat
  @EnvironmentObject private var demo: Demo
  @Environment(\.accessibilityReduceMotion) private var reduce

  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  var body: some View {
    if progress > 0 {
      let returning = demo.attendance.hasCheckedIn(court.id, on: .now)
      let motion = ArrivalMotion(progress: progress, reduced: reduce, returning: returning)
      ArrivalPoster(name: court.name, value: returning ? total : total + 1, center: center,
                    compact: compact, size: size, motion: motion)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

/// Only a cancelled drag reverses the opening. Confirmation reveals the map
/// through a new aperture anchored at the court, with the score held in place.
private struct ArrivalMotion {
  let progress: CGFloat
  let reduced: Bool
  let returning: Bool
  var flight: ArrivalFlight?
  var elapsed: CGFloat = 0

  private func ease(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
    let t = min(1, max(0, (value - start) / (end - start)))
    return t * t * (3 - 2 * t)
  }

  // Hold the handoff frame throughout the thumb's release tolerance.
  var swipe: CGFloat {
    if reduced { return 1 }
    let lead = (1 - EntryTravel.cancel) * ease(progress, 0.5, EntryTravel.cancel)
    return min(1, max(0, progress + lead))
  }
  var spread: CGFloat { ease(swipe, 0, 0.89) }
  var travel: CGFloat { ease(swipe, 0.035, 0.84) }
  var portrait: CGFloat { ease(swipe, 0.11, 0.30) }
  var title: CGFloat { ease(swipe, 0.22, 0.37) }
  var rise: CGFloat { ease(swipe, 0.18, 0.50) }
  var digits: CGFloat { ease(swipe, 0.29, 0.53) }
  var ink: CGFloat { ease(swipe, 0.035, 0.28) }
  var lift: CGFloat { sin(.pi * travel) }

  // Scrub the start of the original numericText spring. Only the remaining
  // time runs on the clock, starting at the same frame the drag ends on.
  private static let jumpSpring = Spring(duration: 0.37, bounce: 0.19)
  private static let handoff = 0.034
  var jump: CGFloat {
    if reduced { return flight == nil ? 0 : 1 }
    let scrub = min(1, max(0, (swipe - 0.42) / 0.58))
    let time = Self.handoff * scrub + elapsed
    return min(1, Self.jumpSpring.value(fromValue: 0.0, toValue: 1.0, initialVelocity: 0.0, time: time))
  }

  private static let scale = KeyframeTimeline(initialValue: CGFloat(0.72)) {
    CubicKeyframe(0.96, duration: 0.12)
    CubicKeyframe(1.075, duration: 0.15)
    CubicKeyframe(1, duration: 0.15)
  }
  var numberScale: CGFloat {
    reduced ? 1 : Self.scale.value(time: min(0.42, 0.15 * digits + elapsed))
  }

  var confirmation: CGFloat {
    guard let flight else { return 0 }
    return reduced ? 1 : ease(elapsed, flight.landing - 0.10, flight.landing + 0.045)
  }

  var lettering: CGFloat {
    guard let flight, !reduced else { return 1 }
    return 1 - ease(elapsed, flight.readTime, flight.readTime + 0.14)
  }

  var reveal: CGFloat {
    guard let flight, !reduced else { return 0 }
    return max(0, min(1, (elapsed - flight.revealStart) / flight.revealTime))
  }

  var inkExit: CGFloat { ease(reveal, 0.16, 0.94) }

  func aperture(at point: CGPoint, in size: CGSize) -> CGFloat {
    guard let flight, reveal > 0 else { return 0 }
    let marker: CGFloat = flight.compact ? 14 : 31
    let farEdge = hypot(max(point.x, size.width - point.x), max(point.y, size.height - point.y)) + 2
    // Uncover the actual marker first, then the surrounding streets and controls.
    let streets = max(0, (reveal - 0.30) / 0.70)
    return marker * ease(reveal, 0, 0.23) + (farEdge - marker) * streets * streets
  }

  var fade: CGFloat {
    guard let flight else { return ease(progress, 0, reduced ? 0.85 : 0.085) }
    return reduced ? 1 - ease(elapsed, flight.duration - 0.19, flight.duration) : 1
  }
}

/// The paper, ink and lettering stay on one clock through the handoff at release.
private struct ArrivalPoster: View {
  let name: String
  let value: Int
  let center: CGPoint
  let compact: Bool
  let size: CGSize
  let motion: ArrivalMotion

  var body: some View {
    let m = motion
    let mid = CGPoint(x: size.width / 2, y: size.height / 2)
    let side: CGFloat = center.x < mid.x ? 1 : -1
    let bend = min(23, hypot(center.x - mid.x, center.y - mid.y) * 0.14)
    let origin = CGPoint(
      x: center.x + (mid.x - center.x) * m.travel + side * bend * m.lift * 0.55,
      y: center.y + (mid.y - center.y) * m.travel - bend * m.lift)
    let base: CGFloat = compact ? 14 : 33
    let cover = hypot(mid.x, mid.y) + 4
    let radius = base + (cover - base) * m.spread
    let aperture = m.aperture(at: center, in: size)
    let headerScale = (0.78 + 0.22 * m.portrait + 0.065 * sin(.pi * m.portrait))
    let portraitLift = 20 + 120 * m.rise + 7 * sin(.pi * m.rise)
    return ZStack {
      Color.courtYellow
      CourtInk(origin: origin, radius: radius)
        .scaleEffect(1 + 0.16 * m.inkExit)
        .opacity(m.ink)
      ArrivalHeader(name: name, confirmation: m.confirmation, titleOpacity: m.title, captionOpacity: m.digits)
        .scaleEffect(headerScale)
        .position(x: origin.x, y: origin.y - portraitLift)
        .opacity(m.portrait * m.lettering)
      ArrivalCount(value: value, width: size.width, motion: m)
        .scaleEffect(m.numberScale)
        .rotationEffect(.degrees(side * -6 * (1 - m.digits)))
        .position(x: origin.x, y: origin.y + 45 + 22 * (1 - m.digits))
        .opacity(m.digits * m.lettering)
    }
    .frame(width: size.width, height: size.height)
    .foregroundStyle(.black)
    .mask {
      Path { path in
        path.addEllipse(in: CGRect(origin: origin, size: .zero).insetBy(dx: -radius, dy: -radius))
        if aperture > 0 {
          path.addEllipse(in: CGRect(origin: center, size: .zero).insetBy(dx: -aperture, dy: -aperture))
        }
      }.fill(style: FillStyle(eoFill: true))
    }
    .opacity(m.fade)
  }
}

/// Shared placement prevents a jump when the gesture hands off to the count.
private struct ArrivalHeader: View {
  let name: String
  let confirmation: CGFloat
  let titleOpacity: CGFloat
  let captionOpacity: CGFloat

  var body: some View {
    Avatar(i: 0, size: 66)
      .overlay(Circle().stroke(.white, lineWidth: 3))
      .overlay(alignment: .bottomTrailing) {
        Image(systemName: "checkmark.circle.fill").font(.system(size: 22))
          .background(Color.courtYellow, in: Circle()).offset(x: 3, y: 1)
          .scaleEffect(0.6 + 0.4 * confirmation).opacity(confirmation)
      }
      .overlay {
        Text(name).font(.title2.bold()).fixedSize().opacity(titleOpacity).offset(y: 64 + 7 * (1 - titleOpacity))
      }
      .overlay {
        Text("本场累计打卡").font(.subheadline.weight(.semibold))
          .fixedSize().opacity(captionOpacity).offset(y: 91)
      }
  }
}

private struct ArrivalCount: View {
  let value: Int
  let width: CGFloat
  let motion: ArrivalMotion

  var body: some View {
    let current = Array(String(value))
    let previous = Array(String(motion.returning ? value : max(0, value - 1)))
    let added = current.count - previous.count
    let size = min(168, (width - 76) / (0.46 * CGFloat(current.count)))
    let t = motion.jump
    HStack(alignment: .firstTextBaseline, spacing: 9) {
      HStack(spacing: 0) {
        ForEach(current.indices, id: \.self) { i in
          let old = i < added ? nil : previous[i - added]
          let new = current[i]
          // Re-entry echoes just the last digit, without inventing another visit.
          if old == new && !(motion.returning && i == current.count - 1) {
            Text(String(new))
          } else {
            Text(String(new)).hidden().overlay {
              if let old, t < 1 { glyph(old, position: -t, size: size) }
              if t > 0 { glyph(new, position: 1 - t, size: size) }
            }
          }
        }
      }
      .font(.system(size: size, weight: .black).width(.compressed).italic())
      .monospacedDigit().fixedSize()
      Text("次").font(.title.bold()).fixedSize().frame(width: 30)
    }
    .offset(x: -CGFloat(added) * size * 0.22 * (1 - t))
  }

  // Both glyphs sample the same phase. A paused gesture must freeze the blur
  // as well as the baseline, including the faint incoming digit below it.
  private func glyph(_ digit: Character, position: CGFloat, size: CGFloat) -> some View {
    let distance = abs(position)
    return Text(String(digit))
      .scaleEffect(1 - 0.36 * distance * (2 - distance))
      .offset(y: size * 0.36 * position)
      .blur(radius: size * 0.18 * distance)
      .opacity(1 - distance)
  }
}

struct CourtArrival: View {
  let flight: ArrivalFlight
  @Environment(ExploreSession.self) private var state
  @EnvironmentObject private var demo: Demo
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var started = Date.now
  @State private var landed = false

  var body: some View {
    GeometryReader { g in
      TimelineView(.animation) { tick in
        let elapsed = max(0, tick.date.timeIntervalSince(started))
        let motion = ArrivalMotion(progress: 1, reduced: reduce, returning: !flight.first,
                                   flight: flight, elapsed: elapsed)
        let total = demo.total(flight.court)
        ArrivalPoster(name: courts[flight.court].name,
                      value: total, center: flight.center, compact: flight.compact,
                      size: g.size, motion: motion)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("\(courts[flight.court].name)，本场累计打卡 \(total) 次")
      }
    }
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
    .onChange(of: phase) { if phase != .active { state.arrival = nil } }
    .onDisappear { state.arrival = nil }
    .sensoryFeedback(.success, trigger: landed)
    .task {
      do {
        let landing = reduce ? 0 : flight.landing - 0.045
        try await Task.sleep(for: .seconds(landing))
        landed = true
        try await Task.sleep(for: .seconds(flight.duration - landing))
        state.arrival = nil
      } catch { return }
    }
  }
}

/// Cropped ball seams and a hand-drawn court keep the centre clear for the player's number.
private struct CourtInk: View {
  static let seams = Path { p in
    p.move(to: CGPoint(x: 0, y: -144))
    p.addQuadCurve(to: CGPoint(x: 0, y: 144), control: CGPoint(x: -58, y: 0))
    p.move(to: CGPoint(x: -144, y: 0))
    p.addQuadCurve(to: CGPoint(x: 144, y: 0), control: CGPoint(x: 0, y: 46))
    p.move(to: CGPoint(x: -97, y: -105))
    p.addCurve(to: CGPoint(x: -96, y: 108), control1: CGPoint(x: -150, y: -16),
               control2: CGPoint(x: -13, y: 35))
    p.move(to: CGPoint(x: 83, y: -117))
    p.addCurve(to: CGPoint(x: 85, y: 117), control1: CGPoint(x: -5, y: -5),
               control2: CGPoint(x: 151, y: 18))
  }

  static let marks = Path { p in
    p.move(to: CGPoint(x: -12, y: 198))
    p.addLine(to: CGPoint(x: 87, y: 97))
    p.addLine(to: CGPoint(x: 33, y: 177))
    p.addLine(to: CGPoint(x: 125, y: 114))
    p.addQuadCurve(to: CGPoint(x: 66, y: 211), control: CGPoint(x: 90, y: 160))
  }

  let origin: CGPoint
  let radius: CGFloat

  var body: some View {
    Canvas { context, size in
      // Keep the seams and brushwork on the growing edge, even at half travel.
      let w = min(size.width, radius * 1.54)
      // Keep the lower arc outside the score while the yellow disc is still expanding.
      let h = min(size.height, radius * 2.12)
      let scale = min(w / 400, h / 850)
      let inset = max(0, 1 - radius / 400)
      context.translateBy(x: origin.x, y: origin.y)
      context.rotate(by: .degrees(-13 * (1 - h / size.height)))
      context.translateBy(x: -w / 2, y: -h / 2)
      func pen(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
      }
      let white = GraphicsContext.Shading.color(.white.opacity(0.70))
      var ball = context
      ball.translateBy(x: w - (38 - 76 * inset) * scale, y: 45 * scale)
      ball.scaleBy(x: scale, y: scale)
      ball.rotate(by: .degrees(-23 - (1 - h / size.height) * 46))
      ball.stroke(Path(ellipseIn: CGRect(x: -145, y: -145, width: 290, height: 290)),
                  with: white, style: pen(7))
      ball.stroke(Self.seams, with: white, style: pen(6))

      var floor = context
      floor.translateBy(x: (45 - 110 * inset) * scale, y: h + (63 + 38 * inset) * scale)
      floor.scaleBy(x: scale, y: scale)
      floor.rotate(by: .degrees(18 + (1 - h / size.height) * 14))
      floor.stroke(Path(ellipseIn: CGRect(x: -280, y: -280, width: 560, height: 560)),
                   with: white, style: pen(7))
      floor.stroke(Path(CGRect(x: -94, y: -146, width: 188, height: 230)), with: white, style: pen(6))
      floor.stroke(Path(ellipseIn: CGRect(x: -60, y: -206, width: 120, height: 120)),
                   with: white, style: pen(5))
      // Brush marks along the two open corners.
      for index in 0...1 {
        var ink = context
        ink.translateBy(x: index == 0 ? 0 : w, y: index == 0 ? 0 : h)
        ink.scaleBy(x: scale, y: scale)
        if index == 1 { ink.rotate(by: .degrees(180)) }
        ink.stroke(Self.marks, with: white, style: pen(9))
        ink.stroke(Self.marks.offsetBy(dx: 6, dy: -1), with: white, style: pen(1.4))
      }
    }.allowsHitTesting(false).accessibilityHidden(true)
  }
}
