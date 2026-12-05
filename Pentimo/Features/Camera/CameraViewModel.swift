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
    private let library: SeriesLibrary
    private let locationService: any LocationService
    private let motionService: any MotionService
    private let defaults: UserDefaults
    /// A zoom to apply once the camera has started, for example from a series.
    private var pendingZoomFactor: Double?
    /// Compares the live image with the reference for the alignment guide.
    @ObservationIgnored var alignmentAnalyzer: AlignmentAnalyzer?
    /// The generation of the reference the analyzer works with; older results are ignored.
    @ObservationIgnored var alignmentGeneration = 0
    @ObservationIgnored var alignmentSmoother = AlignmentSmoother()
    /// How the iPhone is held, for placing the reference in the analysis and phrasing the hints.
    @ObservationIgnored var holding: HoldingOrientation = .portrait

    private(set) var status: Status = .starting
    private(set) var zoomLevels: [ZoomLevel] = []
    private(set) var currentZoom: ZoomLevel = .standard
    /// The displayed zoom factors reachable by pinching or with the zoom dial.
    private(set) var zoomRange: ClosedRange<Double> = 1...1
    /// Whether the zoom dial replaces the lens buttons, while pinching or scrubbing.
    private(set) var isZoomDialVisible = false
    private var zoomDialHideTask: Task<Void, Never>?
    private(set) var hasFlash = false
    private(set) var flashMode: FlashMode = .off
    private(set) var isCapturing = false
    /// Whether the pending photo is being saved; further save requests are ignored meanwhile.
    private(set) var isSavingPendingPhoto = false
    /// A small image of the last photo taken with Pentimo, shown next to the shutter.
    private(set) var lastPhotoThumbnail: UIImage?
    /// The photo ``lastPhotoThumbnail`` shows, to notice when it was deleted.
    @ObservationIgnored private var thumbnailIdentifier: String?
    /// Where the user tapped to focus (relative 0…1), shown as a square for a moment.
    private(set) var focusIndicator: FocusIndicator?
    /// An error to show as an alert.
    var errorMessage: String?

    /// The earlier photo shown over the camera image, if any.
    private(set) var reference: ReferencePhoto?
    /// How the iPhone was held for the reference, if it was taken with Pentimo.
    private(set) var referenceAttitude: CaptureAttitude?
    /// The outlines of the reference, computed when the edge style is first used.
    private(set) var referenceEdges: UIImage?
    /// Whether the outlines are being computed.
    private(set) var isPreparingEdges = false
    private(set) var overlayStyle: OverlayStyle = .photo
    /// The opacity of the reference chosen with the slider (0…1).
    var overlayOpacity = 0.5
    /// Whether the reference is hidden for a moment to see the plain camera image.
    private(set) var isOverlayHidden = false
    /// What the alignment guide currently suggests; `nil` while it is off or not possible.
    var alignmentGuidance: AlignmentGuidance?
    /// Whether the camera image is compared with the reference; kept across launches.
    var isAlignmentGuideEnabled: Bool {
        didSet { defaults.set(isAlignmentGuideEnabled, forKey: Self.alignmentGuideKey) }
    }
    /// Whether the rule-of-thirds grid is shown over the camera image; kept across launches.
    private(set) var isGridVisible: Bool {
        didSet { defaults.set(isGridVisible, forKey: Self.gridKey) }
    }

    /// A photo just taken, waiting for the user to decide where it goes.
    private(set) var pendingPhoto: PendingPhoto?
    /// The series the user is currently photographing for, if any.
    private(set) var activeSeries: Series?

    init(
        cameraService: any CameraService,
        library: SeriesLibrary,
        locationService: any LocationService,
        motionService: any MotionService = FixedMotionService(),
        defaults: UserDefaults = .standard
    ) {
        self.cameraService = cameraService
        self.library = library
        self.locationService = locationService
        self.motionService = motionService
        self.defaults = defaults
        isGridVisible = defaults.bool(forKey: Self.gridKey)
        isAlignmentGuideEnabled = defaults.object(forKey: Self.alignmentGuideKey) as? Bool ?? true
        alignmentAnalyzer = AlignmentAnalyzer(onEstimate: Self.makeEstimateHandler(for: self))
    }

    /// The series library, for the series screens.
    var seriesLibrary: SeriesLibrary { library }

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
        motionService.start()
        do {
            try await cameraService.start()
            zoomLevels = cameraService.zoomLevels
            zoomRange = cameraService.zoomRange
            currentZoom = cameraService.currentZoom
            hasFlash = cameraService.hasFlash
            status = .running
            applyPendingZoom()
            await updateAlignmentReference()
        } catch {
            status = .unavailable(message: error.message, canOpenSettings: false)
        }
        await refreshLastPhotoThumbnail()
    }

    /// Stops the camera when the screen is hidden or the app goes to the background.
    func stop() {
        cameraService.stop()
        motionService.stop()
    }

    // MARK: - Controls

    /// Switches to a lens level, gliding there like the system Camera app.
    func selectZoom(_ level: ZoomLevel) {
        cameraService.setZoom(level, animated: true)
        currentZoom = level
    }

    /// Zooms to any displayed factor within ``zoomRange``, for pinching and the zoom dial.
    func setZoomFactor(_ displayFactor: Double) {
        guard !zoomLevels.isEmpty else { return }
        let clamped = min(max(displayFactor, zoomRange.lowerBound), zoomRange.upperBound)
        // Snap to a lens when close, so the lens buttons show a clean "1×" or "2×".
        let factor = zoomLevels.first { abs($0.displayFactor - clamped) < 0.02 }?.displayFactor ?? clamped
        let level = zoomLevels.first { $0.displayFactor == factor } ?? ZoomLevel.continuous(displayFactor: factor, in: zoomLevels)
        guard level != currentZoom else { return }
        cameraService.setZoom(level, animated: false)
        currentZoom = level
    }

    /// Shows the zoom dial while the user pinches or scrubs.
    func beginZoomAdjustment() {
        zoomDialHideTask?.cancel()
        isZoomDialVisible = true
    }

    /// Hides the zoom dial shortly after the user lets go, unless they touch it again.
    func endZoomAdjustment() {
        zoomDialHideTask?.cancel()
        zoomDialHideTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            isZoomDialVisible = false
        }
    }

    /// The lens button that stands for the current zoom.
    var currentLens: ZoomLevel? {
        currentZoom.lens(in: zoomLevels)
    }

    /// Shows or hides the rule-of-thirds grid.
    func toggleGrid() {
        isGridVisible.toggle()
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

    // MARK: - Level

    /// How far the iPhone is from the reference's attitude, or from level without a reference attitude.
    /// `nil` when the level is not shown: without motion data, or with neither grid nor reference attitude.
    var attitudeDeviation: AttitudeDeviation? {
        guard let current = motionService.attitude, current.tilt != nil else { return nil }
        guard referenceAttitude != nil || isGridVisible else { return nil }
        return AttitudeDeviation(current: current, target: referenceAttitude)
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
        library.lastPhotoIdentifier != nil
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
        guard let identifier = library.lastPhotoIdentifier else { return }
        await useReference(assetIdentifier: identifier)
    }

    /// Uses a photo from the library, identified by its asset identifier, as reference.
    func useReference(assetIdentifier: String) async {
        let size = CGSize(width: ImageProcessing.referenceMaxPixelSize, height: ImageProcessing.referenceMaxPixelSize)
        guard let image = await library.image(for: assetIdentifier, targetSize: size) else {
            errorMessage = String(localized: "The photo is no longer in your photo library.")
            return
        }
        await useReference(image: image, assetIdentifier: assetIdentifier)
    }

    /// Shows an image as reference over the camera.
    func useReference(image: UIImage, assetIdentifier: String?) async {
        let image = await ImageProcessing.downscale(image)
        reference = ReferencePhoto(image: image, assetIdentifier: assetIdentifier)
        referenceAttitude = assetIdentifier.flatMap { library.attitude(for: $0) }
        referenceEdges = nil
        isOverlayHidden = false
        await updateAlignmentReference()
        if overlayStyle == .edges {
            await prepareEdges()
        }
    }

    /// Removes the reference.
    func removeReference() {
        reference = nil
        referenceAttitude = nil
        referenceEdges = nil
        overlayStyle = .photo
        isOverlayHidden = false
        stopAlignment()
    }

    /// Switches between the semi-transparent photo and its outlines.
    func toggleOverlayStyle() async {
        await setOverlayStyle(overlayStyle == .edges ? .photo : .edges)
    }

    /// Draws the reference in another style; computes the outlines when they are first needed.
    func setOverlayStyle(_ style: OverlayStyle) async {
        overlayStyle = style
        if style == .edges, referenceEdges == nil {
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

    /// Takes a photo. It is kept as ``pendingPhoto`` until the user decides where it goes.
    func capture() async {
        guard status == .running, !isCapturing, pendingPhoto == nil else { return }
        isCapturing = true
        defer { isCapturing = false }
        // Read before the capture, which takes a moment: this is how the iPhone was held when the shutter was pressed.
        let attitude = motionService.attitude
        do {
            let photo = try await cameraService.capturePhoto(flash: hasFlash ? flashMode : .off)
            // The location is looked up while the user decides where the photo goes.
            let location = Task { await currentLocation() }
            let preview = await ImageProcessing.decodeImage(photo.data, maxPixelSize: 1200)
            pendingPhoto = PendingPhoto(
                photo: photo,
                preview: preview,
                capturedAt: .now,
                attitude: attitude,
                location: location
            )
        } catch {
            errorMessage = error.message
        }
    }

    /// Saves the pending photo to the photo library and, if chosen, to a series.
    func savePendingPhoto(to destination: PhotoDestination) async {
        // A quick second tap (for example on a series in the picker) must not save the photo twice.
        guard let pending = pendingPhoto, !isSavingPendingPhoto else { return }
        isSavingPendingPhoto = true
        defer { isSavingPendingPhoto = false }
        do {
            let series = try await library.save(
                pending.photo,
                to: destination,
                location: await pending.location.value,
                attitude: pending.attitude,
                capturedAt: pending.capturedAt
            )
            pendingPhoto = nil
            lastPhotoThumbnail = pending.preview?.preparingThumbnail(of: Self.thumbnailPixelSize)
            thumbnailIdentifier = library.lastPhotoIdentifier
            if let series {
                activeSeries = series
            }
        } catch {
            errorMessage = error.alertMessage
        }
    }

    /// Throws the pending photo away without saving it.
    func discardPendingPhoto() {
        guard !isSavingPendingPhoto else { return }
        pendingPhoto?.location.cancel()
        pendingPhoto = nil
    }

    /// Asks for location access on first use, then reads the location.
    private func currentLocation() async -> GeoCoordinate? {
        if locationService.authorization == .notDetermined {
            _ = await locationService.requestAuthorization()
        }
        return await locationService.currentLocation()
    }

    // MARK: - Series

    /// Prepares the camera for the next photo of a series: its latest photo becomes the reference
    /// and the zoom of the last photo is restored.
    func startNewPhoto(in series: Series) async {
        activeSeries = series
        if let zoom = series.zoomFactor {
            pendingZoomFactor = zoom
            applyPendingZoom()
        }
        if let latest = series.latestPhoto {
            await useReference(assetIdentifier: latest.assetIdentifier)
        }
    }

    /// Leaves the series mode; new photos are no longer suggested for that series.
    func endSeries() {
        activeSeries = nil
    }

    /// Clears the active series if it was deleted in the meantime.
    func refreshActiveSeries() {
        if let activeSeries, !library.series.contains(where: { $0 === activeSeries }) {
            self.activeSeries = nil
        }
    }

    private func applyPendingZoom() {
        guard let factor = pendingZoomFactor, status == .running, !zoomLevels.isEmpty else { return }
        pendingZoomFactor = nil
        // The exact zoom of the last photo, so the next one lines up; clamped on another iPhone.
        setZoomFactor(factor)
    }

    fileprivate static let thumbnailPixelSize = CGSize(width: 160, height: 160)
    static let gridKey = "showsGrid"
    static let alignmentGuideKey = "showsAlignmentGuide"
}

// MARK: - Last photo

extension CameraViewModel {
    /// Shows the newest photo taken with Pentimo that still exists next to the shutter, or nothing.
    /// Called on start and whenever the recent photos change, for example after a deletion in the Photos app.
    func refreshLastPhotoThumbnail() async {
        let identifier = library.lastPhotoIdentifier
        guard identifier != thumbnailIdentifier || lastPhotoThumbnail == nil else { return }
        thumbnailIdentifier = identifier
        guard let identifier else {
            lastPhotoThumbnail = nil
            return
        }
        let image = await library.image(for: identifier, targetSize: Self.thumbnailPixelSize)
        // Another refresh may have started meanwhile.
        guard thumbnailIdentifier == identifier else { return }
        lastPhotoThumbnail = image
    }
}

/// A photo that was taken but not saved yet.
struct PendingPhoto: Identifiable {
    let id = UUID()
    let photo: CapturedPhoto
    /// A downscaled image for the review sheet.
    let preview: UIImage?
    let capturedAt: Date
    /// How the iPhone was held when the photo was taken.
    let attitude: CaptureAttitude?
    /// Finds where the photo was taken; may take a few seconds.
    let location: Task<GeoCoordinate?, Never>
}

/// A focus square to show at a point; the id makes each tap animate anew.
struct FocusIndicator: Equatable, Identifiable {
    let id = UUID()
    let point: CGPoint
}
