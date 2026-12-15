import CoreGraphics
import Foundation
import Observation

@Observable @MainActor
final class BrightnessController {
    enum State: Equatable {
        case checking, unavailable, ready(BrightnessMethod)
    }

    private(set) var state: State = .checking
    private(set) var value: Double = 1
    private(set) var error: String?

    private let preferences: DisplayPreferences
    @ObservationIgnored private var device: (any BrightnessDevice)?
    @ObservationIgnored private var confirmed: Double = 1
    @ObservationIgnored private var probe: Task<Void, Never>?
    @ObservationIgnored private var writer: Task<Void, Never>?
    @ObservationIgnored private var delay: Task<Void, Never>?
    @ObservationIgnored private var nextWrite = ContinuousClock.now
    @ObservationIgnored private var reapply = false
    @ObservationIgnored private var flushPending = false

    init(preferences: DisplayPreferences) {
        self.preferences = preferences
    }

    func connect(_ id: CGDirectDisplayID) {
        close(restore: true)
        state = .checking
        error = nil
        probe = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let hardware = await HardwareBrightness.probe(id)
            guard !Task.isCancelled, let self else { return }
            probe = nil
            if let hardware {
                // The monitor is authoritative. Never override a physical button adjustment.
                attach(hardware)
            } else if let software = SoftwareBrightness(id) {
                attach(software)
            } else {
                state = .unavailable
            }
        }
    }

    func attach(_ device: any BrightnessDevice) {
        self.device = device
        state = .ready(device.method)
        confirmed = device.initialValue
        value = confirmed
        if device.method == .software { set(preferences.softwareValue) }
    }

    func set(_ requested: Double) {
        guard let device else { return }
        let normalized = device.method.normalize(requested)
        guard normalized != value else { return }
        value = normalized
        error = nil
        schedule()
    }

    func finishEditing() {
        flushPending = true
        delay?.cancel()
        delay = nil
        schedule()
    }

    func restoreAfterModeChange() {
        guard device?.method == .software, value < 1 else { return }
        reapply = true
        finishEditing()
    }

    // One in-flight write and one replaceable desired value, even on slow DDC links.
    private func schedule() {
        guard let device, writer == nil, delay == nil else { return }
        guard value != confirmed || reapply else {
            flushPending = false
            return
        }
        if !flushPending, nextWrite > .now {
            delay = Task { [weak self, nextWrite] in
                do { try await Task.sleep(until: nextWrite, clock: .continuous) }
                catch { return }
                guard !Task.isCancelled else { return }
                self?.delay = nil
                self?.schedule()
            }
            return
        }
        writer = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            let target = value
            let force = reapply
            reapply = false
            flushPending = false
            guard target != confirmed || force else {
                writer = nil
                return
            }
            nextWrite = .now + .milliseconds(device.method == .software ? 16 : 60)
            let success = await device.write(target)
            guard !Task.isCancelled else { return }
            writer = nil
            if success {
                confirmed = target
                if device.method == .software {
                    preferences.saveSoftwareValue(target)
                }
            } else {
                Log.brightness.error("Brightness write failed. Restoring last confirmed level.")
                if device.method != .software {
                    // Discard invalid hardware handles. Retry will probe the connection again.
                    self.device = nil
                    value = confirmed
                    error = "Monitor didn’t respond. Retry the connection."
                    return
                }
                if value == target {
                    value = confirmed
                    error = "Couldn’t apply software dimming."
                }
            }
            schedule()
        }
    }

    func close(restore: Bool) {
        probe?.cancel()
        writer?.cancel()
        delay?.cancel()
        probe = nil
        writer = nil
        delay = nil
        flushPending = false
        reapply = false
        nextWrite = .now
        device?.close(restore: restore)
        device = nil
    }
}
