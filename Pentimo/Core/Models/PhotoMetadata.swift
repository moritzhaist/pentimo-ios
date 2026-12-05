import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Technical details of a photo, read from the image file, for the info panel of the photo viewer.
nonisolated struct PhotoMetadata: Equatable, Sendable {
    var cameraModel: String?
    var lensModel: String?
    /// Real focal length in millimetres.
    var focalLength: Double?
    /// Focal length converted to 35 mm film, as shown in the Photos app.
    var focalLength35mm: Int?
    var aperture: Double?
    /// Exposure time in seconds.
    var exposureTime: Double?
    var iso: Int?
    var exposureBias: Double?
    var pixelWidth: Int?
    var pixelHeight: Int?
    /// Size of the image file in bytes.
    var fileSize: Int?
    /// File format, such as "HEIF" or "JPEG".
    var format: String?

    /// Megapixels, rounded, such as 12 or 48.
    var megapixels: Int? {
        guard let pixelWidth, let pixelHeight else { return nil }
        let value = Double(pixelWidth * pixelHeight) / 1_000_000
        return value >= 1 ? Int(value.rounded()) : nil
    }

    /// "1/120 s" for short exposures, "2 s" for long ones.
    static func shutterSpeed(_ seconds: Double) -> String? {
        guard seconds > 0 else { return nil }
        if seconds < 1 {
            return "1/\(Int((1 / seconds).rounded())) s"
        }
        return "\(seconds.formatted(.number.precision(.fractionLength(0...1)))) s"
    }

    /// Reads the details from encoded image data (HEIC, JPEG …).
    static func read(from data: Data) -> PhotoMetadata? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return nil
        }
        var metadata = PhotoMetadata(properties: properties)
        metadata.fileSize = data.count
        if let type = CGImageSourceGetType(source).flatMap({ UTType($0 as String) }) {
            metadata.format = type.conforms(to: .heic) || type.conforms(to: .heif) ? "HEIF" : type.preferredFilenameExtension?.uppercased()
        }
        return metadata
    }

    /// Reads the details from an image property dictionary as returned by ImageIO.
    init(properties: [CFString: Any]) {
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        cameraModel = tiff[kCGImagePropertyTIFFModel] as? String
        lensModel = exif[kCGImagePropertyExifLensModel] as? String
        focalLength = Self.double(exif[kCGImagePropertyExifFocalLength])
        focalLength35mm = Self.double(exif[kCGImagePropertyExifFocalLenIn35mmFilm]).map { Int($0) }
        aperture = Self.double(exif[kCGImagePropertyExifFNumber])
        exposureTime = Self.double(exif[kCGImagePropertyExifExposureTime])
        iso = (exif[kCGImagePropertyExifISOSpeedRatings] as? [Any])?.first.flatMap { Self.double($0) }.map { Int($0) }
        exposureBias = Self.double(exif[kCGImagePropertyExifExposureBiasValue])
        pixelWidth = Self.double(properties[kCGImagePropertyPixelWidth]).map { Int($0) }
        pixelHeight = Self.double(properties[kCGImagePropertyPixelHeight]).map { Int($0) }
    }

    init() {}

    private static func double(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber: number.doubleValue
        case let double as Double: double
        case let int as Int: Double(int)
        default: nil
        }
    }
}
