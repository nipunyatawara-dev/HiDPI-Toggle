import CoreGraphics
import Foundation
import Observation

@Observable @MainActor
final class ExternalDisplay: Identifiable {
    let id: CGDirectDisplayID
    let identity: DisplayIdentity
    let preferenceKey: String?
    var name: String
    let brightness: BrightnessController
    private let rotation: (any RotationBackend)?
    private(set) var orientation: Orientation?
    private(set) var canRotate = false
    private(set) var rotating = false
    private(set) var rotationError: String?
    @ObservationIgnored private var lastRequest: Orientation?
    @ObservationIgnored private var rotationTask: Task<Void, Never>?
    private let service: DisplayModeService
    private(set) var options: ModeOptions?
    private(set) var modeError: DisplayError?

    init(id: CGDirectDisplayID, name: String, identity: DisplayIdentity,
         preferenceKey: String?, backend: any ModeBackend, rotation: (any RotationBackend)? = nil) {
        self.id = id
        self.name = name
        self.identity = identity
        self.preferenceKey = preferenceKey
        self.rotation = rotation
        service = DisplayModeService(backend)
        brightness = BrightnessController(preferences: DisplayPreferences(key: preferenceKey))
    }

    func refresh(invalidate: Bool = false) {
        let angle = rotation?.current
        let changed = angle != orientation
        if changed {
            orientation = angle
            if angle == lastRequest { rotationError = nil }
        }
        if invalidate || changed {
            canRotate = angle != nil && rotation?.supported == true
        }
        do {
            update(try service.read(invalidate: invalidate || changed))
            if case .read = modeError { modeError = nil }
        } catch {
            options = nil
            report(error)
        }
    }

    func rotate(to target: Orientation, timeout: Duration = .seconds(10)) {
        guard !rotating, target != orientation, canRotate, let rotation else { return }
        rotationError = nil
        lastRequest = target
        guard rotation.request(target) else {
            rotationError = "macOS couldn’t rotate this display."
            refresh(invalidate: true)
            return
        }
        rotating = true
        // MonitorPanel accepts a request before WindowServer updates the display.
        rotationTask = Task { [weak self] in
            let deadline = ContinuousClock.now + timeout
            while ContinuousClock.now < deadline, rotation.current != target {
                do { try await Task.sleep(for: .milliseconds(150)) }
                catch { return }
            }
            guard let self, !Task.isCancelled else { return }
            rotating = false
            rotationTask = nil
            refresh(invalidate: true)
            if orientation != target {
                rotationError = "macOS didn’t confirm the requested orientation."
            }
        }
    }

    func disconnect(restore: Bool) {
        rotationTask?.cancel()
        rotationTask = nil
        rotating = false
        brightness.close(restore: restore)
    }

    func change(_ request: ModeChange) {
        guard !rotating else { return }
        modeError = nil
        do {
            update(try service.change(request))
        } catch {
            refresh(invalidate: true)
            report(error)
        }
    }

    func retryRotation() {
        rotationError = nil
        refresh(invalidate: true)
        if let lastRequest { rotate(to: lastRequest) }
    }

    func retryModeRead() {
        modeError = nil
        refresh(invalidate: true)
    }

    private func update(_ updated: ModeOptions) {
        guard updated != options else { return }
        let modeChanged = updated.current != options?.current
        options = updated
        if modeChanged { brightness.restoreAfterModeChange() }
    }

    private func report(_ error: DisplayError) {
        modeError = error
        Log.displays.error("Display \(self.id): \(error.localizedDescription, privacy: .public)")
    }
}
