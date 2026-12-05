import CoreImage
import UIKit

/// A ``CameraService`` for the Simulator, which has no camera.
///
/// Shows a drawn sample scene instead of a live image. Every photo advances the scene by one
/// "season", so overlaying an earlier photo shows visible differences, as in real use.
final class SimulatedCameraService: CameraService {
    private weak var previewView: CameraPreviewUIView?
    private var sceneIndex = 0
    private var frameTask: Task<Void, Never>?

    var authorization: CameraAuthorization = .authorized
    let zoomLevels: [ZoomLevel] = [
        ZoomLevel(displayFactor: 0.5, deviceFactor: 1),
        ZoomLevel(displayFactor: 1, deviceFactor: 2),
        ZoomLevel(displayFactor: 2, deviceFactor: 4),
    ]
    let zoomRange: ClosedRange<Double> = 0.5...10
    private(set) var currentZoom = ZoomLevel(displayFactor: 1, deviceFactor: 2)
    let hasFlash = true

    func requestAuthorization() async -> CameraAuthorization {
        authorization
    }

    func start() async throws(CameraError) {
        updatePreview()
    }

    func stop() {}

    func setZoom(_ level: ZoomLevel, animated: Bool) {
        currentZoom = level
        updatePreview()
    }

    func focus(atDevicePoint devicePoint: CGPoint) {}

    func capturePhoto(flash: FlashMode) async throws(CameraError) -> CapturedPhoto {
        guard let data = SampleScene.image(index: sceneIndex, zoom: currentZoom.displayFactor).jpegData(compressionQuality: 0.9) else {
            throw .captureFailed
        }
        sceneIndex += 1
        updatePreview()
        return CapturedPhoto(data: data, zoomFactor: currentZoom.displayFactor)
    }

    func connectPreview(_ view: CameraPreviewUIView) {
        previewView = view
        updatePreview()
    }

    /// Sends the drawn scene a few times per second, like a camera that holds still.
    func setFrameConsumer(_ consumer: (any LiveFrameConsumer)?) {
        frameTask?.cancel()
        guard let consumer else { return }
        frameTask = Task { [weak self] in
            while !Task.isCancelled {
                if let self, let frame = SampleScene.image(index: self.sceneIndex, zoom: self.currentZoom.displayFactor).cgImage {
                    await Self.deliver(frame, to: consumer)
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    @concurrent
    private static func deliver(_ frame: CGImage, to consumer: any LiveFrameConsumer) async {
        consumer.consume(CIImage(cgImage: frame))
    }

    private func updatePreview() {
        previewView?.placeholderImageView.image = SampleScene.image(index: sceneIndex, zoom: currentZoom.displayFactor)
    }
}

/// Draws a simple landscape (sky, hill, tree, house) whose colours change with the season.
private enum SampleScene {
    private static let size = CGSize(width: 900, height: 1200)

    static func image(index: Int, zoom: Double) -> UIImage {
        let season = index % 4
        let skies: [UIColor] = [.systemTeal, .systemBlue, .systemOrange, .systemGray]
        let leaves: [UIColor] = [.systemGreen, UIColor(red: 0.1, green: 0.5, blue: 0.1, alpha: 1), .systemOrange, .white]
        let ground: [UIColor] = [.systemGreen, .systemGreen, .brown, .white]

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let drawing = context.cgContext
            // Zoom around the centre, like a real lens.
            let scale = CGFloat(zoom)
            drawing.translateBy(x: size.width / 2, y: size.height / 2)
            drawing.scaleBy(x: scale, y: scale)
            drawing.translateBy(x: -size.width / 2, y: -size.height / 2)
            // Small drift per photo, so aligning the next shot is necessary.
            drawing.translateBy(x: CGFloat(index % 3) * 12, y: CGFloat(index % 2) * 10)

            skies[season].setFill()
            drawing.fill(CGRect(x: -200, y: -200, width: size.width + 400, height: size.height + 400))
            ground[season].setFill()
            drawing.fillEllipse(in: CGRect(x: -300, y: 760, width: size.width + 600, height: 900))
            UIColor.brown.setFill()
            drawing.fill(CGRect(x: 230, y: 520, width: 40, height: 300))
            leaves[season].setFill()
            drawing.fillEllipse(in: CGRect(x: 120, y: 330, width: 260, height: 260))
            UIColor.systemRed.setFill()
            drawing.fill(CGRect(x: 520, y: 620, width: 220, height: 170))
            UIColor.darkGray.setFill()
            drawing.move(to: CGPoint(x: 500, y: 620))
            drawing.addLine(to: CGPoint(x: 630, y: 520))
            drawing.addLine(to: CGPoint(x: 760, y: 620))
            drawing.fillPath()
            UIColor.white.withAlphaComponent(0.9).setFill()
            drawing.fillEllipse(in: CGRect(x: 640, y: 160, width: 120, height: 120))
        }
    }
}
