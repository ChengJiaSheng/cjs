import SwiftUI

let brand = Color(uiColor:.systemIndigo)

struct Faces:View {
    @EnvironmentObject var nav:Router
    var count:Int
    var body:some View {
        HStack(spacing:-6){
            ForEach(0..<min(4,count),id:\.self){ n in
                Avatar(i:(n+1)%4,size:30).overlay(Circle().stroke(Color(uiColor:.systemBackground),lineWidth:2)).highPriorityGesture(TapGesture().onEnded{nav.go(.player((n+1)%4))})
            }
        }.accessibilityLabel("球友头像")
    }
}

struct Portrait:View {
    let file:String
    let size:CGFloat
    var body:some View {
        Group{
            if let img=PhotoLibrary.image(file, extension: "png"){
                Image(uiImage:img).resizable().scaledToFill()
            } else {Image(systemName:"person.circle.fill").resizable()}
        }.frame(width:size,height:size).clipShape(Circle()).accessibilityHidden(true)
    }
}
struct Avatar:View {
    let i:Int
    let size:CGFloat
    var body:some View {Portrait(file:"person"+String(i),size:size)}
}

// Only this policy translates court evidence into a local standing.

enum CourtStyle {
    static let gap: CGFloat = 4
    static let inset: CGFloat = 16
    static let target: CGFloat = 44
    static let title = Font.headline
    static let label = Font.subheadline.weight(.semibold)
    static let metadata = Font.footnote.weight(.medium).monospacedDigit()
    static let transition = Animation.easeOut(duration: 0.22)
}

struct CourtPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.74 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.98 : 1)
            .animation(reduce ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Dismiss a local selection without dismissing its parent screen.
struct ClearSelectionButton: View {
    let label: String
    let clear: () -> Void

    var body: some View {
        Button(action: clear) {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(.regularMaterial, in: Circle())
                .frame(width: CourtStyle.target, height: CourtStyle.target)
                .contentShape(Rectangle())
        }
        .buttonStyle(CourtPress())
        .accessibilityLabel(label)
    }
}
