import SwiftUI
import AVKit
import CoreTransferable

struct MovieFile:Transferable {
    let url:URL
    static var transferRepresentation:some TransferRepresentation {
        FileRepresentation(importedContentType:.movie){ file in
            let u=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(file.file.pathExtension)
            try FileManager.default.copyItem(at:file.file,to:u)
            return MovieFile(url:u)
        }
    }
}
enum Clip { case sample(Int), pic(UIImage), video(URL)
    var isCover:Bool {if case .sample=self{return true};return false}
    var panorama:Bool {
        if case .pic(let im)=self { return im.size.width/im.size.height>2.4 }
        return false
    }
}
struct MediaView:View {
    let clip:Clip
    var full=false
    @State var player:AVPlayer?
    @State var zoom:CGFloat=1
    var body:some View {
        GeometryReader { geo in
            switch clip {
            case .video(let u):
                VideoPlayer(player:player).onAppear{player=AVPlayer(url:u)}.onDisappear{player?.pause()}
            default:
                let image:Image = {
                    if case .pic(let im)=clip{return Image(uiImage:im)}
                    if case .sample(let n)=clip, let im=PhotoLibrary.image("court\(n)", extension: "png"){return Image(uiImage:im)}
                    return Image(systemName:"photo")
                }()
                if full && clip.panorama {
                    ScrollView(.horizontal){image.resizable().scaledToFit().frame(height:geo.size.height)}
                } else if full {
                    image.resizable().scaledToFit().frame(width:geo.size.width,height:geo.size.height).scaleEffect(zoom)
                        .gesture(MagnifyGesture().onChanged{zoom=min(3,max(1,$0.magnification))}.onEnded{_ in withAnimation{zoom=1}})
                } else {
                    image.resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
                }
            }
        }
    }
}
