import SwiftUI

/// The alignment guide: compares the live image with the reference and suggests how to move.
extension CameraViewModel {
    /// Switches the alignment guide on or off.
    func toggleAlignmentGuide() async {
        isAlignmentGuideEnabled.toggle()
        await updateAlignmentReference()
    }

    /// Tells the guide how the iPhone is held, which changes how the reference lies over the camera image.
    func updateHolding(_ holding: HoldingOrientation) async {
        guard holding != self.holding else { return }
        self.holding = holding
        await updateAlignmentReference()
    }

    /// Starts or stops comparing frames, depending on the reference, its placement and the setting.
    func updateAlignmentReference() async {
        alignmentSmoother.reset()
        alignmentGuidance = nil
        guard let analyzer = alignmentAnalyzer else { return }
        // Only a reference that covers the camera image exactly can be compared reliably.
        guard isAlignmentGuideEnabled, status == .running, let reference,
              let placement = overlayPlacement(holding: holding), placement.fillsFrame, placement.hint == nil else {
            stopAlignment()
            return
        }
        let referenceID = reference.id
        let heldAs = holding
        let image = await AlignmentAnalyzer.analysisImage(of: reference.image, rotation: placement.rotation)
        // The reference or the way the iPhone is held may have changed meanwhile.
        guard self.reference?.id == referenceID, holding == heldAs, isAlignmentGuideEnabled else { return }
        alignmentGeneration = analyzer.setReference(image)
        camera.setFrameConsumer(image == nil ? nil : analyzer)
    }

    func stopAlignment() {
        alignmentGuidance = nil
        guard let analyzer = alignmentAnalyzer else { return }
        alignmentGeneration = analyzer.setReference(nil)
        camera.setFrameConsumer(nil)
    }

    /// Built outside the main actor, because the analyzer calls it on a background queue.
    nonisolated static func makeEstimateHandler(
        for viewModel: CameraViewModel
    ) -> @Sendable (AlignmentEstimate?, Int) -> Void {
        { [weak viewModel] estimate, generation in
            Task { @MainActor in
                viewModel?.receive(estimate, generation: generation)
            }
        }
    }

    private func receive(_ estimate: AlignmentEstimate?, generation: Int) {
        guard generation == alignmentGeneration, isAlignmentGuideEnabled, reference != nil else { return }
        guard let estimate else {
            alignmentGuidance = nil
            return
        }
        let smoothed = alignmentSmoother.add(estimate)
        alignmentGuidance = AlignmentGuidance(estimate: smoothed, uprightRotation: holding.uprightRotation.degrees)
    }
}
