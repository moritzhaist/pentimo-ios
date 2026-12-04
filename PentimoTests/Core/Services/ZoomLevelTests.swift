@testable import Pentimo
import Testing

@Suite("ZoomLevel")
struct ZoomLevelTests {
    @Test("Triple camera offers 0.5×, 1×, 2× and telephoto")
    func tripleCamera() {
        let levels = ZoomLevel.levels(switchOverFactors: [2, 8], displayMultiplier: 0.5, maxDeviceFactor: 30)

        #expect(levels.map(\.displayFactor) == [0.5, 1, 2, 4])
        #expect(levels.map(\.deviceFactor) == [1, 2, 4, 8])
    }

    @Test("Single wide camera offers 1× and a cropped 2×")
    func singleCamera() {
        let levels = ZoomLevel.levels(switchOverFactors: [], displayMultiplier: 1, maxDeviceFactor: 10)

        #expect(levels.map(\.displayFactor) == [1, 2])
    }

    @Test("A native 2× lens is not duplicated")
    func dualCameraWithTelephoto() {
        let levels = ZoomLevel.levels(switchOverFactors: [2], displayMultiplier: 1, maxDeviceFactor: 10)

        #expect(levels.map(\.displayFactor) == [1, 2])
    }

    @Test("Levels above the maximum zoom are left out")
    func respectsMaximum() {
        let levels = ZoomLevel.levels(switchOverFactors: [], displayMultiplier: 1, maxDeviceFactor: 1.5)

        #expect(levels.map(\.displayFactor) == [1])
    }

    @Test("Closest level is found for a saved zoom")
    func closestLevel() {
        let levels = ZoomLevel.levels(switchOverFactors: [2, 6], displayMultiplier: 0.5, maxDeviceFactor: 30)

        #expect(ZoomLevel.closest(to: 5, in: levels)?.displayFactor == 3)
        #expect(ZoomLevel.closest(to: 0.5, in: levels)?.displayFactor == 0.5)
    }
}
