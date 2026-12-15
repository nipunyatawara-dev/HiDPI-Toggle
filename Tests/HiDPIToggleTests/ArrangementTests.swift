import CoreGraphics
import Testing
@testable import HiDPIToggle

private func screen(_ id: UInt32, x: Int = 0, y: Int = 0, width: Int = 1920, height: Int = 1080,
                    mirrored: Bool = false) -> ScreenPlacement {
    ScreenPlacement(id: id, name: "Screen", main: id == 1, mirrored: mirrored,
                    bounds: CGRect(x: x, y: y, width: width, height: height))
}

@Test func dropsSnapToEachSideIncludingNegativeCoordinates() {
    let original = DisplayLayout(screens: [screen(1), screen(2, x: 1920)])
    let origins = [CGPoint(x: -1920, y: 0), CGPoint(x: 1920, y: 0),
                   CGPoint(x: 0, y: -1080), CGPoint(x: 0, y: 1080)]
    for origin in origins {
        var layout = original
        layout.move(2, to: CGPoint(x: origin.x + 14, y: origin.y - 12), tolerance: 20)
        #expect(layout.screens[1].bounds.origin == origin)
        #expect(layout.validChange(from: original))
    }
}

@Test func draggingMainRebasesDesktopAndPreservesPrimary() {
    let original = DisplayLayout(screens: [screen(1), screen(2, x: 1920)])
    var layout = original
    layout.move(1, to: CGPoint(x: 3840, y: 100), tolerance: 5)
    #expect(layout.screens[0].bounds.origin == .zero)
    #expect(layout.screens[1].bounds.origin == CGPoint(x: -1920, y: -100))
    #expect(layout.validChange(from: original))
}

@Test func alignsPortraitEdgesAndCenterWithoutLosingFreeOffsets() {
    let original = DisplayLayout(screens: [screen(1), screen(2, x: 1920, width: 1080, height: 1920)])
    for (requested, expected) in [(-835, -840), (-423, -420), (8, 0), (356, 356)] {
        var layout = original
        layout.move(2, to: CGPoint(x: 1980, y: requested), tolerance: 10)
        #expect(layout.screens[1].bounds.minY == CGFloat(expected))
        #expect(layout.validChange(from: original))
    }
}

@Test func preventsOverlapsAndRequiresConnectedScreens() {
    let original = DisplayLayout(screens: [screen(1), screen(2, x: 1920), screen(3, x: 3840)])
    var layout = original
    layout.move(3, to: .zero, tolerance: 5)
    #expect(layout.validChange(from: original))
    layout = original
    layout.move(2, to: CGPoint(x: -1920, y: 0), tolerance: 5)
    #expect(!layout.connected)
    #expect(!layout.validChange(from: original))
    layout.move(3, to: CGPoint(x: 1920, y: 0), tolerance: 5)
    #expect(layout.validChange(from: original))
}

@Test func rejectsMirrorsStaleScreensAndCornerOnlyContact() {
    let original = DisplayLayout(screens: [screen(1), screen(2, x: 1920)])
    #expect(DisplayLayout(screens: [screen(1)]).restriction != nil)
    for invalid in [
        screen(2, x: 1920, mirrored: true), screen(2, x: 1920, y: 1080),
        screen(2, x: 1919), screen(2, x: 1921), screen(3, x: 1920),
        screen(2, x: 1920, width: 1280)
    ] {
        let layout = DisplayLayout(screens: [screen(1), invalid])
        #expect(!layout.validChange(from: original))
    }
}
