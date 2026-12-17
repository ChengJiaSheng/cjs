import UIKit

enum PhotoLibrary {
    static func url(_ name: String, extension ext: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Photos")
    }

    static func image(_ name: String, extension ext: String) -> UIImage? {
        url(name, extension: ext).flatMap { UIImage(contentsOfFile: $0.path) }
    }
}
