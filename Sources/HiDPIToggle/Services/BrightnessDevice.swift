import CGSPrivate
import CoreGraphics
import Foundation
import OSLog

enum BrightnessMethod: Equatable {
    case hardware(maximum: UInt16)
    case software

    var range: ClosedRange<Double> {
        self == .software ? DisplayPreferences.minimumDimming...1 : 0...1
    }

    func normalize(_ value: Double) -> Double {
        guard value.isFinite else { return 1 }
        let bounded = min(1, max(range.lowerBound, value))
        if case .hardware(let maximum) = self, maximum > 0 {
            return (bounded * Double(maximum)).rounded() / Double(maximum)
        }
        return (bounded * 100).rounded() / 100
    }
}

@MainActor
protocol BrightnessDevice {
    var method: BrightnessMethod { get }
    var initialValue: Double { get }
    func write(_ value: Double) async -> Bool
    func close(restore: Bool)
}

/// A successful probe retains just one service for the life of this display connection.
/// The handle is immutable and all I2C transactions run on the same serial queue.
private final class DDCConnection: @unchecked Sendable {
    static let queue = DispatchQueue(label: "HiDPIToggle.DDC", qos: .userInitiated)
    let handle: OpaquePointer
    let maximum: UInt16
    let current: UInt16

    init?(_ id: CGDirectDisplayID) {
        var connection: OpaquePointer?
        var current: UInt16 = 0, maximum: UInt16 = 0
        let status = HDTDDCOpen(id, &connection, &current, &maximum)
        guard status == HDTDDCReady, let connection, maximum > 0 else {
            Log.brightness.debug("DDC unavailable for \(id), status \(status.rawValue)")
            return nil
        }
        self.handle = connection
        self.maximum = maximum
        self.current = current
    }

    deinit { HDTDDCClose(handle) }
}

@MainActor
final class HardwareBrightness: BrightnessDevice {
    private var connection: DDCConnection?
    let method: BrightnessMethod
    let initialValue: Double

    private init(_ connection: DDCConnection) {
        self.connection = connection
        method = .hardware(maximum: connection.maximum)
        initialValue = Double(connection.current) / Double(connection.maximum)
    }

    static func probe(_ id: CGDirectDisplayID) async -> HardwareBrightness? {
        let result = await withCheckedContinuation { continuation in
            DDCConnection.queue.async {
                continuation.resume(returning: DDCConnection(id))
            }
        }
        return result.map(HardwareBrightness.init)
    }

    func write(_ value: Double) async -> Bool {
        guard let connection else { return false }
        let raw = UInt16((value * Double(connection.maximum)).rounded())
        let success = await withCheckedContinuation { continuation in
            DDCConnection.queue.async {
                continuation.resume(returning: HDTDDCWriteBrightness(connection.handle, raw))
            }
        }
        if !success { self.connection = nil }
        return success
    }

    func close(restore: Bool) { connection = nil }
}

@MainActor
final class SoftwareBrightness: BrightnessDevice {
    private let id: CGDirectDisplayID
    private let formula: SoftwareDimming
    private let queue = DispatchQueue(label: "HiDPIToggle.Gamma", qos: .userInteractive)
    private var touched = false
    let method = BrightnessMethod.software
    let initialValue: Double = 1

    init?(_ id: CGDirectDisplayID) {
        guard let formula = SoftwareDimming.capture(id) else { return nil }
        self.formula = formula
        self.id = id
    }

    func write(_ value: Double) async -> Bool {
        touched = true
        return await withCheckedContinuation { continuation in
            queue.async { [id, formula] in
                continuation.resume(returning: formula.apply(to: id, brightness: value) == .success)
            }
        }
    }

    func close(restore: Bool) {
        guard touched else { return }
        // Drain in-flight gamma writes before restoring the original curve on quit.
        queue.sync {
            if restore, formula.apply(to: id, brightness: 1) != .success {
                Log.brightness.error("Couldn’t restore the original display transfer function.")
            }
        }
        touched = false
    }
}
