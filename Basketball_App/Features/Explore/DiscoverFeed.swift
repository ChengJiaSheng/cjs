import AVFoundation
import SwiftUI

extension Post {
  var noteTitle: String {
    let line = caption.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
    if line.isEmpty { return movieURL == nil ? "球场随拍" : "球场短片" }
    return line.components(separatedBy: " · 照片剪辑").first ?? line
  }

  var movieURL: URL? {
    if case .video(let url) = clip { return url }
    return nil
  }

  var authorRoute: Route { c.map { .local(author, $0) } ?? .player(author) }

  func location(in demo: Demo) -> String? {
    guard let c else { return nil }
    let court = courts[c]
    if let city = court.city { return city + " · " + court.name }
    return court.name + " · " + demo.distance(c)
  }
}

func clipTime(_ time: Double) -> String {
  let seconds = time.isFinite ? max(0, Int(time)) : 0
  return String(format: "%d:%02d", seconds / 60, seconds % 60)
}

struct DiscoverFeed: View {
  @EnvironmentObject private var demo: Demo
  @EnvironmentObject private var nav: Router
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dynamicTypeSize) private var typeSize
  @Namespace private var covers
  @State private var video: Post?

  // Unlinked posts from the local composer are personal only.
  private var notes: [Post] {
    demo.posts.filter { $0.clip != nil && ($0.c != nil || $0.author != 0) }
  }

  private var canvas: Color { scheme == .dark ? Color(white: 0.07) : .white }

  var body: some View {
    ScrollView {
      NoteColumns(count: typeSize.isAccessibilitySize ? 1 : 2) {
        ForEach(notes) { post in
          DiscoverTile(post: post, covers: covers) {
            if post.movieURL != nil { video = post }
            else { nav.go(.sharedPost(post.id)) }
          }
        }
      }
      .padding(.horizontal, 8).padding(.bottom, 128)
    }
    .scrollIndicators(.hidden)
    .overlay(alignment: .bottom) {
      // Let covers continue behind the dock without stray captions below it.
      LinearGradient(colors: [canvas.opacity(0), canvas.opacity(0.65), canvas, canvas],
                     startPoint: .top, endPoint: .bottom)
        .frame(height: 112).allowsHitTesting(false)
    }
    .overlay {
      if notes.isEmpty { ContentUnavailableView("还没有公开影像", systemImage: "photo") }
    }
    .padding(.top, CourtStyle.target + 12)
    .background(canvas.ignoresSafeArea())
    .ignoresSafeArea(edges: .bottom)
    .fullScreenCover(item: $video) { selected in
      if let url = selected.movieURL {
        Flow {
          VideoNote(id: selected.id, url: url, poster: selected.poster) { video = nil }
        }
        .preferredColorScheme(.dark)
        .navigationTransition(.zoom(sourceID: selected.id, in: covers))
      }
    }
  }
}

/// Measure the whole note so a wrapped title only affects its own column.
private struct NoteColumns: Layout {
  let count: Int
  private let gap: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions().width
    return CGSize(width: width, height: arrange(subviews, width: width))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    arrange(subviews, width: bounds.width, origin: bounds.origin)
  }

  @discardableResult
  private func arrange(_ subviews: Subviews, width: CGFloat, origin: CGPoint? = nil) -> CGFloat {
    let columnWidth = max(0, (width - gap * CGFloat(count - 1)) / CGFloat(count))
    let proposal = ProposedViewSize(width: columnWidth, height: nil)
    var heights = Array(repeating: CGFloat.zero, count: count)
    for note in subviews {
      let column = count == 2 && heights[1] < heights[0] ? 1 : 0
      if let origin {
        let x = origin.x + CGFloat(column) * (columnWidth + gap)
        note.place(at: CGPoint(x: x, y: origin.y + heights[column]), anchor: .topLeading, proposal: proposal)
      }
      heights[column] += note.sizeThatFits(proposal).height + gap
    }
    return max(0, (heights.max() ?? 0) - gap)
  }
}

private struct DiscoverTile: View {
  let post: Post
  let covers: Namespace.ID
  let open: () -> Void
  @EnvironmentObject private var demo: Demo
  @State private var duration: Double?

  private var preview: String {
    let text = post.caption.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? post.noteTitle : text
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button(action: open) {
        VStack(alignment: .leading, spacing: 10) {
          if let clip = post.clip {
            MomentTile(moment: CourtMoment(clip: clip, author: post.author, title: post.noteTitle,
                                           poster: post.poster, demo: false),
                       showAuthor: false, showKind: post.movieURL == nil,
                       posterAlignment: post.movieURL.flatMap(SampleFraming.init)?.cover ?? .center)
              .aspectRatio(3.0 / 4, contentMode: .fit)
              .overlay(alignment: .topTrailing) {
                if post.movieURL != nil {
                  HStack(spacing: 4) {
                    Image(systemName: "play.fill").font(.system(size: 10))
                    if let duration { Text(clipTime(duration)).font(.caption.monospacedDigit()) }
                  }
                  .foregroundStyle(.white).padding(.horizontal, 8).frame(height: 24)
                  .background(.black.opacity(0.48), in: Capsule()).padding(8)
                }
              }
              .clipShape(.rect(cornerRadius: 4))
              .matchedTransitionSource(id: post.id, in: covers)
          }
          Text(preview).font(.callout.weight(.medium)).lineLimit(2).lineSpacing(3)
            .multilineTextAlignment(.leading).padding(.horizontal, 8)
        }.contentShape(Rectangle())
      }
      .accessibilityLabel((post.movieURL == nil ? "查看笔记，" : "播放视频，") + post.noteTitle)
      .task(id: post.movieURL) {
        guard let url = post.movieURL, duration == nil else { return }
        let seconds = try? await AVURLAsset(url: url).load(.duration).seconds
        if let seconds, seconds.isFinite, !Task.isCancelled { duration = seconds.rounded() }
      }

      HStack(spacing: 0) {
        NavigationLink(value: post.authorRoute) {
          Avatar(i: post.author, size: 20)
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(demo.playerName(post.author) + "的主页")
        if let id = post.c, let place = post.location(in: demo) {
          NavigationLink(value: Route.court(id)) {
            Text(place).font(.footnote).lineLimit(2).minimumScaleFactor(0.88).multilineTextAlignment(.leading)
              .foregroundStyle(Color.primary.opacity(0.66)).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
              .contentShape(Rectangle())
          }.accessibilityLabel("球场详情，" + courts[id].name)
        } else {
          Text(demo.playerName(post.author)).font(.footnote).foregroundStyle(.secondary)
        }
      }.padding(.leading, -4).padding(.trailing, 8)
    }.buttonStyle(CourtPress())
  }
}
