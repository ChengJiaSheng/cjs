import SwiftUI

enum PinMode { case hidden, icon, left, base, summary }
struct PinMetrics: Equatable {
  let base: CGSize
  let summary: CGSize
}
struct PinMeasurement: PreferenceKey {
  static let defaultValue: [Int: PinMetrics] = [:]
  static func reduce(value: inout [Int: PinMetrics], nextValue: () -> [Int: PinMetrics]) {
    value.merge(nextValue()) { _, new in new }
  }
}
struct PinInput: Equatable {
  let points: [Int: CGPoint]
  let location: CGPoint?
  let size: CGSize
  let metrics: [Int: PinMetrics]
  let active: Int?
  let focused: Int?
  let approaching: Bool
  let hasBar: Bool
  // At city scale the demo venues form one neighbourhood.
  var overviewPoint: CGPoint? {
    guard active == nil, focused == nil, points.count > 1, let first = points.values.first else { return nil }
    let bounds = points.values.reduce(CGRect(origin: first, size: .zero)) {
      $0.union(CGRect(origin: $1, size: .zero))
    }
    guard max(bounds.width, bounds.height) < 78 else { return nil }
    var center = CGPoint(x: bounds.midX, y: bounds.midY)
    if let location, hypot(center.x - location.x, center.y - location.y) < 46 {
      center.y = location.y - 48
    }
    let area = CGRect(origin: .zero, size: size).inset(
      by: UIEdgeInsets(top: 146, left: 24, bottom: 156, right: 24))
    return area.contains(center) ? center : nil
  }
  static func card(at p: CGPoint, in size: CGSize) -> CGRect {
    let w = min(352, size.width - 32, size.height * 0.46)
    let bottom: CGFloat = 123
    let h = min(w * 1.30, size.height * 0.58, size.height - bottom - 127)
    let y = p.y > size.height / 2 ? p.y - h - 18 : p.y + 18
    return CGRect(
      x: max(16, min(size.width - w - 16, p.x - w / 2)), y: max(127, min(size.height - h - bottom, y)),
      width: w, height: h)
  }
}
struct PinLayout {
  var metrics: [Int: PinMetrics] = [:]
  var offsets: [Int: CGFloat] = [:]
  var modes: [Int: PinMode] = [:]
  mutating func update(_ input: PinInput) {
    let screen = CGRect(origin: .zero, size: input.size)
    let safe = screen.inset(by: UIEdgeInsets(top: 62, left: 4, bottom: 125, right: 4))
    var occupied = [
      CGRect(x: 0, y: 0, width: 144, height: 118),
      CGRect(x: screen.width - 72, y: 0, width: 72, height: 118)
    ]
    if input.hasBar {
      occupied.append(CGRect(x: screen.midX - 130, y: screen.height - 188, width: 260, height: 68))
    }
    if let pin = input.location {
      occupied.append(CGRect(x: pin.x - 22, y: pin.y - 22, width: 44, height: 44))
    }
    if let id = input.active, let p = input.points[id] {
      occupied.append(PinInput.card(at: p, in: input.size))
    }
    var next = [Int: PinMode]()
    var icons = [Int: CGRect]()
    let ids = input.points.keys.sorted()
    func fits(_ r: CGRect) -> Bool {
      safe.contains(r) && !occupied.contains(where: { $0.intersects(r) })
    }
    var labels = [Int: CGRect]()
    func reserveSummary(_ id: Int) {
      guard let p = input.points[id], let m = metrics[id], m.summary.width > 0 else { return }
      // The short line and court name share a centre axis. Only the wider one determines width.
      let room: CGFloat = modes[id] == .summary ? 2 : 7
      let parts = [
        CGRect(x: p.x - m.summary.width / 2, y: p.y - 90, width: m.summary.width, height: 53),
        CGRect(x: p.x - 32, y: p.y - 32, width: 64, height: 64),
        CGRect(
          x: p.x - m.summary.width / 2, y: p.y + 32, width: m.summary.width,
          height: m.summary.height - 122),
      ]
      let others = occupied.filter { $0 != icons[id] && $0 != labels[id] }
      if parts.allSatisfy({ part in
        let test = part.insetBy(dx: -room, dy: -room)
        return safe.contains(test) && !others.contains(where: { $0.intersects(test) })
      }) {
        next[id] = .summary
        occupied = others + parts.map { $0.insetBy(dx: -2, dy: -2) }
      }
    }
    // The tapped court gets first choice of space, ahead of neighbouring labels.
    if let focus = input.focused, input.active == nil, !input.approaching {
      reserveSummary(focus)
    }
    for id in ids where id != input.active && next[id] == nil {
      guard let p = input.points[id] else { continue }
      let r = CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)
      if fits(r) {
        icons[id] = r
        occupied.append(r)
      }
    }
    // Reserve the other basic markers before expanding any automatic summaries.
    for id in ids {
      guard let p = input.points[id], icons[id] != nil, let m = metrics[id], m.base.width > 0 else {
        continue
      }
      let h = max(26, m.base.height + 4)
      let right = CGRect(x: p.x + 14, y: p.y - h / 2, width: m.base.width + 3, height: h)
      let left = right.offsetBy(dx: -right.width - 30, dy: 0)
      let keepLeft = input.focused == id && modes[id] == .left
      let options = keepLeft ? [left, right] : [right, left]
      if let label = options.first(where: fits) {
        labels[id] = label
        next[id] = label == left ? .left : .base
        occupied.append(label)
      } else {
        next[id] = .icon
      }
    }
    // A new summary needs extra clearance. Keep it until its actual footprint no longer fits.
    let order = ids.sorted {
      (modes[$0] == .summary ? 0 : 1, $0) < (modes[$1] == .summary ? 0 : 1, $1)
    }
    for id in order where icons[id] != nil {
      if id != input.focused { reserveSummary(id) }
    }
    // A tightly packed pin gets a short leader to its original coordinate.
    var shifts = [Int: CGFloat]()
    for id in ids where id != input.active && (next[id] == nil || next[id] == .icon) {
      guard let p = input.points[id], safe.contains(p), let m = metrics[id], m.base.width > 0 else {
        continue
      }
      if let active = input.active, let center = input.points[active],
        PinInput.card(at: center, in: input.size).contains(p)
      {
        continue
      }
      let h = max(28, m.base.height + 6)
      for dy in [-h, h, -2 * h, 2 * h, -3 * h, 3 * h, -4 * h, 4 * h, -5 * h, 5 * h] {
        let right = CGRect(x: p.x - 13, y: p.y + dy - h / 2, width: m.base.width + 30, height: h)
        let left = right.offsetBy(dx: 26 - right.width, dy: 0)
        if fits(right) {
          next[id] = .base
          occupied.append(right)
        } else if fits(left) {
          next[id] = .left
          occupied.append(left)
        } else {
          continue
        }
        shifts[id] = dy
        break
      }
    }
    if offsets != shifts { offsets = shifts }
    if modes != next { modes = next }
  }
}
