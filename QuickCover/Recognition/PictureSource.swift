import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// An opened picture, kept as its file so full pixels are decoded only when needed.
final class PictureSource: @unchecked Sendable {

    enum Failure: Error {
        case cannotOpen
    }

    let source: CGImageSource
    /// The EXIF orientation stored with the pixels.
    let orientation: CGImagePropertyOrientation
    /// Pixel size of the upright picture.
    let size: CGSize
    let fileType: UTType?
    /// Optional PhotoKit localIdentifier when opened from the system Photo Library, enabling post-export cleanup.
    let assetLocalIdentifier: String?
    private let decodeOptions = [kCGImageSourceShouldCache: false] as CFDictionary

    init(data: Data, assetLocalIdentifier: String? = nil) throws {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { throw Failure.cannotOpen }
        self.source = source
        self.assetLocalIdentifier = assetLocalIdentifier
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let rawOrientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
        orientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up
        let width = CGFloat((properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 0)
        let height = CGFloat((properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 0)
        let swapsSides = (5...8).contains(orientation.rawValue)
        size = CGSize(width: swapsSides ? height : width, height: swapsSides ? width : height)
        fileType = (CGImageSourceGetType(source) as String?).flatMap(UTType.init)
    }

    convenience init(url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    /// Full-resolution upright pixels. Decoded afresh on every call: use once, for the export.
    func uprightImage() throws -> CGImage {
        guard let raw = CGImageSourceCreateImageAtIndex(source, 0, decodeOptions) else { throw Failure.cannotOpen }
        return raw.oriented(orientation)
    }

    /// Upright, longest side at most `maxLongSide`. Cheap enough for recognition and the preview.
    func thumbnail(maxLongSide: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxLongSide,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCache: false,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// High-clarity upright image for recognition: preserves short-side fidelity on tall/wide long
    /// screenshots (e.g. 1170×4800 stays full width instead of shrinking to 499×2048) while capping
    /// large camera photos to `maxPhotoLongSide`.
    func recognitionImage(maxShortSide: CGFloat = 1440, maxLongSide: CGFloat = 6400, maxPhotoLongSide: CGFloat = 2560) -> CGImage? {
        guard size.width > 0, size.height > 0 else { return thumbnail(maxLongSide: Int(maxPhotoLongSide)) }
        let shortSide = min(size.width, size.height)
        let longSide = max(size.width, size.height)
        let aspect = longSide / max(shortSide, 1)
        let targetMaxLong: Int
        if aspect > 2.2 {
            let scale = min(1.0, min(maxShortSide / shortSide, maxLongSide / longSide))
            targetMaxLong = max(1, Int((longSide * scale).rounded()))
        } else {
            targetMaxLong = max(1, Int(min(longSide, maxPhotoLongSide).rounded()))
        }
        return thumbnail(maxLongSide: targetMaxLong)
    }
}
