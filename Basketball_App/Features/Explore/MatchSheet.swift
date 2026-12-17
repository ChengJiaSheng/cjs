import SwiftUI

struct MatchClock: View {
  let until: Date
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { item in
      let remaining = max(0, Int(ceil(until.timeIntervalSince(item.date))))
      Text(String(format: "%02d:%02d", remaining / 60, remaining % 60)).monospacedDigit()
    }
  }
}

struct MatchSheet: View {
  var started: () -> Void
  @Environment(ExploreSession.self) private var explore
  @Environment(\.dismiss) private var dismiss
  @State private var plan = MatchPlan()
  @State private var step = 0
  private var editing: Bool { explore.deadline != nil }
  private var managing: Bool { editing && step == 0 }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 22) {
          if managing, let end = explore.deadline {
            Text("匹配中").font(.title.bold())
            MatchClock(until: end).font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text("后自动结束").foregroundStyle(.secondary)
            Divider()
            Text(plan.intent.rawValue).font(.title3.bold())
            Text("\(plan.people) 人 · \(plan.play) · \(plan.area)").foregroundStyle(.secondary)
          } else if step < 2 {
            Text("现在想怎么打？").font(.title.bold())
            ForEach(MatchIntent.allCases, id: \.self) { kind in
              Button {
                plan.intent = kind
              } label: {
                HStack(spacing: 14) {
                  Image(systemName: kind.symbol).font(.title2).frame(width: 32)
                  VStack(alignment: .leading, spacing: 5) {
                    Text(kind.rawValue).font(.headline)
                    Text(kind.detail).font(.subheadline).foregroundStyle(.secondary)
                  }
                  Spacer()
                  if plan.intent == kind {
                    Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette)
                      .foregroundStyle(.black, Color.courtYellow).font(.title2)
                  } else {
                    Image(systemName: "circle").foregroundStyle(.tertiary).font(.title2)
                  }
                }.frame(minHeight: 54).contentShape(Rectangle())
              }.accessibilityAddTraits(plan.intent == kind ? .isSelected : [])
            }
          } else {
            Text(plan.intent.rawValue).font(.title.bold())
            Stepper(
              (plan.intent.team ? "我的队伍" : "同行人数") + "　\(plan.people) 人", value: $plan.people,
              in: 1...10)
            if plan.intent.team {
              Stepper(
                (plan.intent == .versus ? "对手人数" : "还缺几人") + "　\(plan.needed) 人",
                value: $plan.needed, in: 1...10)
            }
            Menu {
              if !plan.intent.team {
                ForEach([1, 3, 5], id: \.self) { km in
                  Button("附近 \(km) km") {
                    plan.court = nil
                    plan.radius = km
                  }
                }
              }
              ForEach(nearbyCourts) { court in Button(court.name) { plan.court = court.id } }
            } label: {
              HStack {
                Text("球场")
                Spacer()
                Text(plan.area).foregroundStyle(.secondary)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
              }
              .frame(minHeight: 44).contentShape(Rectangle())
            }
            Text("玩法").font(.headline)
            Picker("玩法", selection: $plan.play) {
              ForEach(["不限", "半场 3v3", "全场 5v5"], id: \.self) { Text($0) }
            }.pickerStyle(.segmented)
            Text("持续时间").font(.headline)
            Picker("持续时间", selection: $plan.minutes) {
              Text("30 分钟").tag(30)
              Text("1 小时").tag(60)
              Text("2 小时").tag(120)
            }.pickerStyle(.segmented)
            Label("只展示打球意愿，不公开精确位置。到时自动结束，也可随时停止。", systemImage: "eye")
              .font(.footnote).foregroundStyle(.secondary)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22)
      }
      .safeAreaInset(edge: .bottom) {
        HStack {
          if managing {
            Button("调整条件") { step = 1 }.frame(maxWidth: .infinity, minHeight: 50).background(
              .quaternary, in: Capsule())
            Button("停止匹配") { explore.stop() }.buttonStyle(CourtAction())
          } else {
            Button(step < 2 ? "下一步" : (editing ? "保存条件" : "开启匹配")) {
              if step < 2 {
                if plan.intent.team && plan.court == nil { plan.court = 0 }
                step = 2
              } else {
                explore.start(plan)
                started()
                dismiss()
              }
            }.buttonStyle(CourtAction())
          }
        }.padding(.horizontal, 20).padding(.vertical, 8)
      }
      .toolbar {
        if step > 0 {
          ToolbarItem(placement: .topBarLeading) {
            Button("返回", systemImage: "chevron.left") { step = step == 2 && editing ? 1 : 0 }
              .labelStyle(.iconOnly)
          }
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button("关闭", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
        }
      }
    }.tint(.primary).buttonStyle(.plain)
      .onAppear { plan = explore.plan }
      .presentationDetents([.fraction(managing ? 0.54 : step == 2 ? 0.87 : 0.7), .large])
      .presentationDragIndicator(.visible).presentationBackground(Color(.systemBackground))
  }
}
