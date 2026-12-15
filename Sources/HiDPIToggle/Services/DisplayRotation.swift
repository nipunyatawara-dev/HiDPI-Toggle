import CoreGraphics
import CGSPrivate

enum Orientation: Int32, CaseIterable {
    case standard = 0, clockwise = 90, inverted = 180, counterclockwise = 270

    var label: String { "\(rawValue)°" }
}

protocol RotationBackend {
    var current: Orientation? { get }
    var supported: Bool { get }
    func request(_ orientation: Orientation) -> Bool
}

struct SystemRotation: RotationBackend {
    let id: CGDirectDisplayID

    var current: Orientation? {
        guard CGDisplayIsActive(id) != 0,
              let angle = Int32(exactly: CGDisplayRotation(id)) else { return nil }
        return Orientation(rawValue: angle)
    }

    var supported: Bool { HDTCanRotateDisplay(id) }

    func request(_ orientation: Orientation) -> Bool {
        HDTRequestRotation(id, orientation.rawValue)
    }
}
