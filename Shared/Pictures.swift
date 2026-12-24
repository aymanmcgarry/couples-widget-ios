import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Shrinks photos. Reading through ImageIO never loads the full-size picture into memory.
enum Pictures {
    static let sentSize = 1600
    static let smallSize = 720

    /// Turns any picture into an upright JPEG no larger than `size` on its long side, without its location or camera details.
    static func shrink(_ data: Data, to size: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return shrink(source, to: size)
    }

    static func shrink(_ file: URL, to size: Int) -> Data? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return shrink(source, to: size)
    }

    private static func shrink(_ source: CGImageSource, to size: Int) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.72] as CFDictionary)
        return CGImageDestinationFinalize(target) ? output as Data : nil
    }
}
