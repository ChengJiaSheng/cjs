import SwiftUI

struct GroupRoom: View {
  let i: Int
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  @State private var page = 0
  @Namespace private var indicator
  @Environment(\.accessibilityReduceMotion) var reduced
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 32) {
        ForEach(0..<2, id: \.self) { index in
          Button {
            withAnimation(reduced ? nil : .snappy(duration: 0.26)) { page = index }
          } label: {
            Text(index == 0 ? "聊天" : "群空间").font(
              .system(size: 16, weight: page == index ? .semibold : .regular)
            )
            .fixedSize().foregroundStyle(page == index ? .primary : .secondary).frame(
              minWidth: 60, minHeight: 44
            )
            .overlay(alignment: .bottom) {
              if page == index {
                Capsule().fill(brand).frame(width: 22, height: 3).matchedGeometryEffect(
                  id: "page", in: indicator)
              }
            }
          }.layoutPriority(1).buttonStyle(.plain).accessibilityAddTraits(
            page == index ? .isSelected : [])
        }
      }.padding(.top, -10).padding(.bottom, 5)
      TabView(selection: $page) {
        Conversation(i: i, pageActive: page == 0).tag(0)
        GroupHome(i: i).tag(1)
      }.tabViewStyle(.page(indexDisplayMode: .never))
    }
    .toolbar {
      ToolbarItem(placement: .principal) {
        HStack(spacing: 6) {
          Text(d.roomTitle(i)).font(.system(size: 18, weight: .semibold)).lineLimit(1)
          Text("(\(d.members(i).count+1))").font(.system(size: 14, weight: .medium))
            .foregroundStyle(.secondary).fixedSize()
        }
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          nav.go(.threadInfo(i))
        } label: {
          Image(systemName: "gearshape").foregroundStyle(.primary)
        }.accessibilityLabel("群设置")
      }
    }
    .sensoryFeedback(.selection, trigger: page)
  }
}
extension Demo {
  func groupSessions(_ room: Int) -> [Session] {
    let ids = Set(
      lines(room).compactMap { line -> Int? in
        if case .game(let id) = line.content { return id }
        return nil
      })
    return games.filter {
      ids.contains($0.id) || $0.id == room - 10
        || (clubGames.contains($0.id) && $0.court == room - 2)
    }
  }
}
struct GroupShare: Identifiable {
  let post: UUID
  let sender: Int
  var id: UUID { post }
}

private struct GroupHome: View {
  let i: Int
  @EnvironmentObject var d: Demo
  @EnvironmentObject var nav: Router
  var activities: [Session] {
    d.groupSessions(i).filter { !$0.ended && $0.state != "已取消" }
  }
  var shares: [GroupShare] { d.groupShares[i] ?? [] }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if let note = d.chat.extras[i]?.announcement,
          !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
          NavigationLink {
            ScrollView { Text(note).frame(maxWidth: .infinity, alignment: .leading).padding() }
              .navigationTitle("群公告")
          } label: {
            HStack(spacing: 10) {
              Image(systemName: "megaphone").foregroundStyle(brand)
              Text(note).lineLimit(1)
              Spacer()
              Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }.font(.subheadline).frame(height: 44).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel("群公告")
          Divider()
        }
        let previews = activities
        if !previews.isEmpty {
          ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
              ForEach(previews) { game in ActivityCard(game: game).containerRelativeFrame(.horizontal) }
            }.scrollTargetLayout()
          }.scrollTargetBehavior(.viewAligned).frame(height: ActivityCard.height).padding(.top, 12)
        }
        GroupAlbumLink(room: i).padding(.top, 22)
        Text("动态").font(.title3.bold()).padding(.top, 22).padding(.bottom, 12)
        if shares.isEmpty {
          ContentUnavailableView("还没有球友分享动态", systemImage: "paperplane")
        } else {
          HStack(alignment: .top, spacing: 10) {
            ForEach(0..<2, id: \.self) { column in
              LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(Array(stride(from: column, to: shares.count, by: 2)), id: \.self) { index in
                  let share = shares[index]
                  if let post = d.posts.first(where: { $0.id == share.post }) {
                    SharedPostTile(post: post, sender: share.sender, tall: index % 4 == 0 || index % 4 == 3)
                  }
                }
              }.frame(maxWidth: .infinity)
            }
          }
        }
      }.padding(.horizontal, 13).padding(.bottom, 30)
    }
  }
}
