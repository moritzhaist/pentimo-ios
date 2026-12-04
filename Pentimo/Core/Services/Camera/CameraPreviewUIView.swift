import AVFoundation
import SwiftUI
import UIKit

/// The UIKit view that shows the live camera image.
///
/// Backed by an `AVCaptureVideoPreviewLayer`. On the Simulator the service puts a still image
/// into ``placeholderImageView`` instead.
final class CameraPreviewUIView: UIView {
    override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    /// The layer that renders the capture session.
    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }

    /// Shows a still image instead of the live feed (used on the Simulator).
    let placeholderImageView = UIImageView()

    /// Called with the tapped point in the camera's coordinate space.
    var onFocusTap: ((CGPoint) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
        placeholderImageView.contentMode = .scaleAspectFill
        placeholderImageView.clipsToBounds = true
        placeholderImageView.frame = bounds
        placeholderImageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(placeholderImageView)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Camera preview")
        accessibilityHint = String(localized: "Double-tap to focus.")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc
    private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let point = recognizer.location(in: self)
        let devicePoint = previewLayer.session == nil
            ? CGPoint(x: point.x / bounds.width, y: point.y / bounds.height)
            : previewLayer.captureDevicePointConverted(fromLayerPoint: point)
        onFocusTap?(devicePoint)
    }
}

/// SwiftUI wrapper around ``CameraPreviewUIView``.
struct CameraPreview: UIViewRepresentable {
    let cameraService: any CameraService
    /// Called with the tapped point in view coordinates (0…1), for the focus indicator.
    var onFocus: (CGPoint) -> Void = { _ in }

    func makeUIView(context: Context) -> CameraPreviewUIView {
        let view = CameraPreviewUIView()
        cameraService.connectPreview(view)
        return view
    }

    func updateUIView(_ view: CameraPreviewUIView, context: Context) {
        let service = cameraService
        let onFocus = onFocus
        view.onFocusTap = { [weak view] devicePoint in
            service.focus(atDevicePoint: devicePoint)
            guard let view, let layerPoint = Self.layerPoint(for: devicePoint, in: view) else { return }
            onFocus(layerPoint)
        }
    }

    /// Converts a camera point back to relative view coordinates for drawing the focus square.
    private static func layerPoint(for devicePoint: CGPoint, in view: CameraPreviewUIView) -> CGPoint? {
        guard view.bounds.width > 0, view.bounds.height > 0 else { return nil }
        let point = view.previewLayer.session == nil
            ? CGPoint(x: devicePoint.x * view.bounds.width, y: devicePoint.y * view.bounds.height)
            : view.previewLayer.layerPointConverted(fromCaptureDevicePoint: devicePoint)
        return CGPoint(x: point.x / view.bounds.width, y: point.y / view.bounds.height)
    }
}
