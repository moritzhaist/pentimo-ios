import Foundation
import UIKit

/// State and actions of the camera screen.
@Observable
final class CameraViewModel {
    /// What the screen shows instead of the live image, if anything.
    enum Status: Equatable {
        /// Waiting for the permission or for the camera to start.
        case starting
        /// The live image is shown.
        case running
        /// The camera cannot be used; the message explains why.
        case unavailable(message: String, canOpenSettings: Bool)
    }

    private let cameraService: any CameraService
    private let photoLibraryService: any PhotoLibraryService
    private let defaults: UserDefaults

    private(set) var status: Status = .starting
    private(set) var zoomLevels: [ZoomLevel] = []
    private(set) var currentZoom: ZoomLevel = .standard
    private(set) var hasFlash = false
    private(set) var flashMode: FlashMode = .off
    private(set) var isCapturing = false
    /// A small image of the last photo taken with Pentimo, shown next to the shutter.
    private(set) var lastPhotoThumbnail: UIImage?
    /// Where the user tapped to focus (relative 0…1), shown as a square for a moment.
    private(set) var focusIndicator: FocusIndicator?
    /// An error to show as an alert.
    var errorMessage: String?

    init(
        cameraService: any CameraService,
        photoLibraryService: any PhotoLibraryService,
        defaults: UserDefaults = .standard
    ) {
        self.cameraService = cameraService
        self.photoLibraryService = photoLibraryService
        self.defaults = defaults
    }

    /// The service, for connecting the preview view.
    var camera: any CameraService { cameraService }

    // MARK: - Lifecycle

    /// Asks for camera access if needed and starts the camera.
    func start() async {
        var authorization = cameraService.authorization
        if authorization == .notDetermined {
            authorization = await cameraService.requestAuthorization()
        }
        guard authorization == .authorized else {
            status = .unavailable(message: CameraError.notAuthorized.message, canOpenSettings: true)
            return
        }
        do {
            try await cameraService.start()
            zoomLevels = cameraService.zoomLevels
            currentZoom = cameraService.currentZoom
            hasFlash = cameraService.hasFlash
            status = .running
        } catch {
            status = .unavailable(message: error.message, canOpenSettings: false)
        }
        await loadLastPhotoThumbnail()
    }

    /// Stops the camera when the screen is hidden or the app goes to the background.
    func stop() {
        cameraService.stop()
    }

    // MARK: - Controls

    /// Switches to another zoom level.
    func selectZoom(_ level: ZoomLevel) {
        cameraService.setZoom(level)
        currentZoom = level
    }

    /// Switches the flash to the next mode (off → auto → on).
    func cycleFlashMode() {
        flashMode = flashMode.next
    }

    /// Focuses on a tapped point.
    /// - Parameter relativePoint: The tapped point in the preview, 0…1 in both axes.
    func showFocus(at relativePoint: CGPoint) {
        focusIndicator = FocusIndicator(point: relativePoint)
    }

    // MARK: - Capture

    /// Takes a photo and saves it to the photo library.
    func capture() async {
        guard status == .running, !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        do {
            let photo = try await cameraService.capturePhoto(flash: hasFlash ? flashMode : .off)
            try await save(photo)
        } catch let error as CameraError {
            errorMessage = error.message
        } catch let error as PhotoLibraryError {
            errorMessage = error.message
        } catch {
            errorMessage = CameraError.captureFailed.message
        }
    }

    private func save(_ photo: CapturedPhoto) async throws(PhotoLibraryError) {
        if photoLibraryService.authorization == .notDetermined {
            _ = await photoLibraryService.requestAuthorization()
        }
        let identifier = try await photoLibraryService.savePhoto(photo.data, location: nil)
        defaults.set(identifier, forKey: Self.lastPhotoKey)
        lastPhotoThumbnail = UIImage(data: photo.data)?.preparingThumbnail(of: Self.thumbnailPixelSize)
    }

    private func loadLastPhotoThumbnail() async {
        guard let identifier = lastPhotoIdentifier else { return }
        lastPhotoThumbnail = await photoLibraryService.image(for: identifier, targetSize: Self.thumbnailPixelSize)
    }

    /// The asset identifier of the last photo taken with Pentimo.
    var lastPhotoIdentifier: String? {
        defaults.string(forKey: Self.lastPhotoKey)
    }

    private static let lastPhotoKey = "lastCapturedAssetIdentifier"
    private static let thumbnailPixelSize = CGSize(width: 160, height: 160)
}

/// A focus square to show at a point; the id makes each tap animate anew.
struct FocusIndicator: Equatable, Identifiable {
    let id = UUID()
    let point: CGPoint
}
