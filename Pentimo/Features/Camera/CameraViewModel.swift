import Foundation
import PhotosUI
import SwiftUI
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

    /// The earlier photo shown over the camera image, if any.
    private(set) var reference: ReferencePhoto?
    /// The outlines of the reference, computed when the edge style is first used.
    private(set) var referenceEdges: UIImage?
    /// Whether the outlines are being computed.
    private(set) var isPreparingEdges = false
    private(set) var overlayStyle: OverlayStyle = .photo
    /// The opacity of the reference chosen with the slider (0…1).
    var overlayOpacity = 0.5
    /// Whether the reference is hidden for a moment to see the plain camera image.
    private(set) var isOverlayHidden = false

    init(
        cameraService: any CameraService,
        photoLibraryService: any PhotoLibraryService,
        defaults: UserDefaults = .standard
    ) {
        self.cameraService = cameraService
        self.photoLibraryService = photoLibraryService
        self.defaults = defaults
        self.lastPhotoIdentifier = defaults.string(forKey: Self.lastPhotoKey)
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

    // MARK: - Reference overlay

    /// The image to draw over the camera: the photo or its outlines.
    var overlayImage: UIImage? {
        switch overlayStyle {
        case .photo: reference?.image
        case .edges: referenceEdges
        }
    }

    /// The opacity actually used, taking the hide toggle into account.
    var effectiveOverlayOpacity: Double {
        isOverlayHidden ? 0 : overlayOpacity
    }

    /// How the reference is placed for the way the iPhone is held.
    func overlayPlacement(holding: HoldingOrientation) -> OverlayPlacement? {
        reference.map { OverlayPlacement.placement(imageSize: $0.image.size, holding: holding) }
    }

    /// Whether a photo taken with Pentimo exists that can serve as reference.
    var canUseLastPhoto: Bool {
        lastPhotoIdentifier != nil
    }

    /// Uses a photo picked from the photo library as reference.
    func useReference(from item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = await ImageProcessing.decodeImage(data) else {
                errorMessage = String(localized: "The photo could not be loaded.")
                return
            }
            await useReference(image: image, assetIdentifier: item.itemIdentifier)
        } catch {
            errorMessage = String(localized: "The photo could not be loaded.")
        }
    }

    /// Uses the last photo taken with Pentimo as reference.
    func useLastPhotoAsReference() async {
        guard let identifier = lastPhotoIdentifier else { return }
        await useReference(assetIdentifier: identifier)
    }

    /// Uses a photo from the library, identified by its asset identifier, as reference.
    func useReference(assetIdentifier: String) async {
        let size = CGSize(width: ImageProcessing.referenceMaxPixelSize, height: ImageProcessing.referenceMaxPixelSize)
        guard let image = await photoLibraryService.image(for: assetIdentifier, targetSize: size) else {
            errorMessage = String(localized: "The photo is no longer in your photo library.")
            return
        }
        await useReference(image: image, assetIdentifier: assetIdentifier)
    }

    /// Shows an image as reference over the camera.
    func useReference(image: UIImage, assetIdentifier: String?) async {
        let image = await ImageProcessing.downscale(image)
        reference = ReferencePhoto(image: image, assetIdentifier: assetIdentifier)
        referenceEdges = nil
        isOverlayHidden = false
        if overlayStyle == .edges {
            await prepareEdges()
        }
    }

    /// Removes the reference.
    func removeReference() {
        reference = nil
        referenceEdges = nil
        overlayStyle = .photo
        isOverlayHidden = false
    }

    /// Switches between the semi-transparent photo and its outlines.
    func toggleOverlayStyle() async {
        overlayStyle = overlayStyle == .photo ? .edges : .photo
        if overlayStyle == .edges, referenceEdges == nil {
            await prepareEdges()
        }
    }

    /// Hides the reference for a moment, or shows it again.
    func toggleOverlayVisibility() {
        isOverlayHidden.toggle()
    }

    private func prepareEdges() async {
        guard let reference else { return }
        isPreparingEdges = true
        defer { isPreparingEdges = false }
        let edges = await ImageProcessing.edgeImage(from: reference.image)
        // The reference may have changed while the outlines were computed.
        guard self.reference?.id == reference.id else { return }
        referenceEdges = edges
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
        lastPhotoIdentifier = identifier
        lastPhotoThumbnail = UIImage(data: photo.data)?.preparingThumbnail(of: Self.thumbnailPixelSize)
    }

    private func loadLastPhotoThumbnail() async {
        guard let identifier = lastPhotoIdentifier else { return }
        lastPhotoThumbnail = await photoLibraryService.image(for: identifier, targetSize: Self.thumbnailPixelSize)
    }

    /// The asset identifier of the last photo taken with Pentimo, kept across launches.
    private(set) var lastPhotoIdentifier: String? {
        didSet { defaults.set(lastPhotoIdentifier, forKey: Self.lastPhotoKey) }
    }

    private static let lastPhotoKey = "lastCapturedAssetIdentifier"
    private static let thumbnailPixelSize = CGSize(width: 160, height: 160)
}

/// A focus square to show at a point; the id makes each tap animate anew.
struct FocusIndicator: Equatable, Identifiable {
    let id = UUID()
    let point: CGPoint
}
