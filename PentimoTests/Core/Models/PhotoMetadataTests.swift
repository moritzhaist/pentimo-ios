import Foundation
import ImageIO
@testable import Pentimo
import Testing
import UIKit
import UniformTypeIdentifiers

@Suite("PhotoMetadata")
struct PhotoMetadataTests {
    @Test("Lens, exposure and size are read from the image file")
    func readsExif() throws {
        let data = try Self.jpeg(properties: [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifLensModel: "Back Camera 6.86mm f/1.78",
                kCGImagePropertyExifFocalLength: 6.86,
                kCGImagePropertyExifFocalLenIn35mmFilm: 24,
                kCGImagePropertyExifFNumber: 1.78,
                kCGImagePropertyExifExposureTime: 1.0 / 120,
                kCGImagePropertyExifISOSpeedRatings: [64],
            ],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "iPhone"],
        ])

        let metadata = try #require(PhotoMetadata.read(from: data))

        #expect(metadata.lensModel == "Back Camera 6.86mm f/1.78")
        #expect(metadata.focalLength35mm == 24)
        #expect(metadata.aperture == 1.78)
        #expect(metadata.iso == 64)
        #expect(metadata.cameraModel == "iPhone")
        #expect(metadata.pixelWidth == 40)
        #expect(metadata.pixelHeight == 30)
        #expect(metadata.fileSize == data.count)
        #expect(metadata.format == "JPEG")
    }

    @Test("Shutter speeds read like in the Photos app")
    func shutterSpeed() {
        #expect(PhotoMetadata.shutterSpeed(1.0 / 120) == "1/120 s")
        #expect(PhotoMetadata.shutterSpeed(0) == nil)
    }

    @Test("Megapixels are rounded; tiny images have none")
    func megapixels() {
        var metadata = PhotoMetadata()
        metadata.pixelWidth = 4032
        metadata.pixelHeight = 3024
        #expect(metadata.megapixels == 12)
        metadata.pixelWidth = 40
        #expect(metadata.megapixels == nil)
    }

    private static func jpeg(properties: [CFString: Any]) throws -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30), format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return format
        }()).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
        }
        let data = NSMutableData()
        let cgImage = try #require(image.cgImage)
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
