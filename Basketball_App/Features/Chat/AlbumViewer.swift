import AVKit
import SwiftUI

struct AlbumViewer: View {
    let items: [GroupPhoto]
    let viewed: (UUID) -> Void
    @State private var index: Int
    @State private var zoomed = false
    @State private var pull: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(items: [GroupPhoto], start: Int, viewed: @escaping (UUID) -> Void) {
        self.items = items
        self.viewed = viewed
        _index = State(initialValue: start)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $index) {
                ForEach(items.indices, id: \.self) { n in
                    let item = items[n]
                    Group {
                        if let url = item.movie {
                            if n == index {
                                AlbumMovie(url: url, poster: item.image)
                            } else {
                                Image(uiImage: item.image).resizable().scaledToFit()
                            }
                        } else {
                            ZoomPhoto(image: item.image, active: n == index) { zoomed = $0 }
                        }
                    }.tag(n)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .offset(y: reduced ? 0 : pull)
            .scaleEffect(reduced ? 1 : max(0.82, 1 - pull / 1200))
            .simultaneousGesture(
                DragGesture(minimumDistance: 12).onChanged { value in
                    guard !zoomed, value.translation.height > abs(value.translation.width) * 1.4 else { return }
                    pull = max(0, value.translation.height)
                }.onEnded { value in
                    if !zoomed && pull > 0 && (pull > 100 || value.predictedEndTranslation.height > 220) {
                        dismiss()
                    } else {
                        withAnimation(reduced ? nil : .snappy(duration: 0.24)) { pull = 0 }
                    }
                }
            )
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Text("\(index + 1) / \(items.count)").font(.subheadline.monospacedDigit().weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(alignment: .leading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.body.weight(.medium)).frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }.accessibilityLabel("关闭预览").padding(.leading, 8)
                }.foregroundStyle(.white).background(.black)
        }
        .preferredColorScheme(.dark)
        .onChange(of: index) {
            zoomed = false
            pull = 0
            viewed(items[index].id)
        }
    }
}

struct AlbumMovie: View {
    let url: URL
    let poster: UIImage
    @State private var player: AVPlayer?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Image(uiImage: poster).resizable().scaledToFit().opacity(player == nil ? 1 : 0)
            if let player {
                VideoPlayer(player: player)
            } else {
                Button {
                    let movie = AVPlayer(url: url)
                    player = movie
                    movie.play()
                } label: {
                    Image(systemName: "play.fill").font(.title2).foregroundStyle(.white)
                        .frame(width: 60, height: 60).background(.black.opacity(0.55), in: Circle())
                }.accessibilityLabel("播放视频")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        .onDisappear { player?.pause(); player = nil }
        .onChange(of: phase) { if phase != .active { player?.pause() } }
    }
}

private struct ZoomPhoto: UIViewRepresentable {
    let image: UIImage
    let active: Bool
    let changed: (Bool) -> Void

    func makeUIView(context: Context) -> PhotoScroll {
        PhotoScroll(image: image)
    }

    func updateUIView(_ view: PhotoScroll, context: Context) {
        view.changed = active ? changed : nil
        if !active && view.zoomScale != 1 { view.setZoomScale(1, animated: false) }
    }
}

private final class PhotoScroll: UIScrollView, UIScrollViewDelegate {
    private let photo: UIImageView
    private var viewport: CGSize = .zero
    private var enlarged = false
    var changed: ((Bool) -> Void)?

    init(image: UIImage) {
        photo = UIImageView(image: image)
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 5
        contentInsetAdjustmentBehavior = .never
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        panGestureRecognizer.isEnabled = false
        addSubview(photo)
        let tap = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
        tap.numberOfTapsRequired = 2
        addGestureRecognizer(tap)
        isAccessibilityElement = true
        accessibilityLabel = "照片预览"
        accessibilityTraits = .image
        accessibilityValue = "适屏"
    }
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0, let size = photo.image?.size else { return }
        if bounds.size != viewport {
            viewport = bounds.size
            setZoomScale(1, animated: false)
            let factor = min(bounds.width / size.width, bounds.height / size.height)
            photo.frame = CGRect(x: 0, y: 0, width: size.width * factor, height: size.height * factor)
            contentSize = photo.bounds.size
        }
        recenter()
    }

    private func recenter() {
        photo.center = CGPoint(x: max(bounds.width, photo.frame.width) / 2,
                               y: max(bounds.height, photo.frame.height) / 2)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { photo }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        recenter()
        let zooming = zoomScale > 1.001
        guard zooming != enlarged else { return }
        enlarged = zooming
        panGestureRecognizer.isEnabled = zooming
        accessibilityValue = zooming ? "已放大" : "适屏"
        changed?(zooming)
    }

    @objc private func doubleTap(_ gesture: UITapGestureRecognizer) {
        if enlarged {
            setZoomScale(1, animated: !UIAccessibility.isReduceMotionEnabled)
        } else {
            let center = gesture.location(in: photo)
            let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
            zoom(to: CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                            width: size.width, height: size.height), animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }
}
