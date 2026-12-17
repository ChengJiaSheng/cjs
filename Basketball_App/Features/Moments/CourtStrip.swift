import SwiftUI

private struct CourtShortcuts: View {
    let c: Court
    @EnvironmentObject private var d: Demo
    @EnvironmentObject private var nav: Router
    var body: some View {
        if d.checked == c.id || d.canEnter(c.id) {
        Button(d.checked == c.id ? "退场" : d.entryTitle(c.id), systemImage: "location") {
            if d.checked == c.id { d.leave() } else { nav.go(.check(c.id)) }
        }
        }
        Button("常驻球友", systemImage: "person.2") { nav.go(.ranks(c.id)) }
        Divider()
        Button(
            d.saved.contains(c.id) ? "取消收藏" : "收藏球场",
            systemImage: d.saved.contains(c.id) ? "bookmark.fill" : "bookmark"
        ) { toggle(&d.saved, c.id) }
        Button(d.regular.contains(c.id) ? "移出常打" : "设为常打", systemImage: "star") { toggle(&d.regular, c.id) }
    }
}

struct CourtStrip: View {
    let c: Court
    let imageHeight: CGFloat
    var onMap = false
    @EnvironmentObject private var d: Demo
    @EnvironmentObject private var nav: Router
    @Environment(\.dynamicTypeSize) private var type
    @State private var grid = false
    @State private var compose = false
    @State private var viewer: AlbumSelection?
    @State private var position: Int? = 0
    private var items: [CourtMoment] { d.moments(at: c.id) }
    private var current: Int { min(max(0, position ?? 0), max(0, items.count - 1)) }

    var body: some View {
        Group {
            if items.isEmpty {
                Button("还没有影像，添加第一张", systemImage: "photo.badge.plus") { compose = true }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            photo(i).containerRelativeFrame(.horizontal).id(i).accessibilityHidden(i != current)
                        }
                    }.scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $position)
                .scrollIndicators(.hidden)
                .overlay(alignment: .bottomLeading) {
                    if onMap {
                        VStack(alignment: .leading, spacing: CourtStyle.gap) {
                            Text(c.name).font(CourtStyle.title)
                            Text(d.distance(c.id) + "  ·  " + d.scene(c.id)).font(CourtStyle.metadata)
                        }
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                        .padding(.horizontal, CourtStyle.inset).padding(.bottom, 24)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: onMap ? .topTrailing : .bottomTrailing) {
                    Button {
                        grid = true
                    } label: {
                        Image(systemName: "square.on.square").font(.title3.weight(.medium))
                            .frame(width: CourtStyle.target, height: CourtStyle.target).contentShape(Rectangle())
                    }.buttonStyle(CourtPress()).foregroundStyle(.white)
                        .padding(.trailing, 4).padding(.vertical, 4)
                        .accessibilityLabel("浏览球场相册").accessibilityValue("\(items.count)项")
                }
                .overlay(alignment: .bottom) {
                    dots.padding(.bottom, 12).allowsHitTesting(false)
                }
            }
        }
        .frame(height: imageHeight)
        .onChange(of: d.media[c.id]?.count) { position = 0 }
        .sheet(isPresented: $grid) { AlbumGrid(c: c) }
        .sheet(isPresented: $compose) { Composer(c: c.id) }
        .fullScreenCover(item: $viewer) { selection in
            MomentViewer(items: items, initial: selection.id, court: c.name) { position = $0 }
        }
    }

    private var dots: some View {
        let first = max(0, min(current - 3, items.count - 7))
        return HStack(spacing: 5) {
            if items.count > 1 {
                ForEach(first..<min(items.count, first + 7), id: \.self) { i in
                    Capsule().fill(.white.opacity(i == current ? 1 : 0.55))
                        .frame(width: onMap && i == current ? 15 : 5, height: 5)
                }
            }
        }.accessibilityHidden(true)
    }

    private func photo(_ i: Int) -> some View {
        let m = items[i]
        return Button {
            if onMap { nav.go(.court(c.id)) }
            else { viewer = AlbumSelection(id: i) }
        } label: {
            MomentTile(moment: m, showAuthor: false, hero: true, inBubble: onMap)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, .black.opacity(0.56), .black.opacity(0.84)], startPoint: .top, endPoint: .bottom)
                        .frame(height: onMap ? 112 : 90)
                }
                .overlay(alignment: .top) {
                    if onMap {
                        LinearGradient(
                            colors: [.black.opacity(0.78), .black.opacity(0.48), .clear], startPoint: .top, endPoint: .bottom
                        ).frame(height: 76)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(onMap ? "进入球场，" + c.name : m.kind + "，" + m.title + "，第\(i+1)项")
        .accessibilityValue(onMap ? d.scene(c.id) + "，第\(i+1)项，共\(items.count)项" : "")
        .accessibilityHint(onMap ? "左右滑动预览，轻点查看球场" : "查看大图")
        .contextMenu {
            Button("发球场动态", systemImage: "plus") { compose = true }
            Button("查看相册", systemImage: "square.grid.3x3") { grid = true }
            if onMap { CourtShortcuts(c: c) }
        }
        .overlay(alignment: onMap ? .topLeading : .bottomLeading) {
            Button {
                nav.go(.local(m.author, c.id))
            } label: {
                HStack(spacing: 8) {
                    Avatar(i: m.author, size: 24)
                    Text(names[m.author]).font(CourtStyle.label)
                    if type < .xxLarge {
                        Text(m.title).font(.subheadline)
                    }
                }.foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 2, y: 1).frame(minHeight: CourtStyle.target).contentShape(Rectangle())
            }.padding(.leading, CourtStyle.inset).padding(.trailing, 56).padding(.vertical, onMap ? 4 : 12)
                .buttonStyle(CourtPress()).accessibilityLabel("球友主页，" + names[m.author])
        }
    }
}
