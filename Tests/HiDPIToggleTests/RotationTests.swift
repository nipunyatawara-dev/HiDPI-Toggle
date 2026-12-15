import Testing
@testable import HiDPIToggle

private final class FakeRotation: RotationBackend {
    var current: Orientation? = .standard
    var supported = true
    var accepts = true
    var requests = [Orientation]()

    func request(_ orientation: Orientation) -> Bool {
        requests.append(orientation)
        return accepts
    }
}

@MainActor private func monitor(_ rotation: FakeRotation, modes: FakeModes) -> ExternalDisplay {
    let display = ExternalDisplay(
        id: 1, name: "Monitor", identity: .init(vendor: 1, model: 2, serial: 3, uuid: nil),
        preferenceKey: nil, backend: modes, rotation: rotation
    )
    display.refresh()
    return display
}

@Test @MainActor func rotationWaitsForConfirmationAndRebuildsModeList() async throws {
    let backend = FakeRotation()
    let modes = FakeModes([mode(0, 60), mode(1, 120)])
    let display = monitor(backend, modes: modes)
    display.rotate(to: .clockwise)
    #expect(display.rotating)
    #expect(display.orientation == .standard)
    display.rotate(to: .inverted)
    display.change(.refreshRate(120))
    #expect(backend.requests == [.clockwise])
    #expect(modes.applied.isEmpty)
    modes.entries[1] = mode(1, 75)
    backend.current = .clockwise
    try await waitUntil { !display.rotating }
    #expect(!display.rotating)
    #expect(display.orientation == .clockwise)
    #expect(display.options?.rates == [75, 60])
    #expect(display.rotationError == nil)
}

@Test @MainActor func rotationHandlesUnavailableRejectedAndUnconfirmedRequests() async throws {
    let backend = FakeRotation()
    backend.supported = false
    let display = monitor(backend, modes: FakeModes([mode(0, 60)]))
    display.rotate(to: .clockwise)
    #expect(backend.requests.isEmpty)
    backend.supported = true
    backend.accepts = false
    display.refresh(invalidate: true)
    display.rotate(to: .inverted)
    #expect(display.rotationError != nil)
    backend.accepts = true
    display.rotate(to: .counterclockwise, timeout: .zero)
    try await waitUntil { !display.rotating }
    #expect(display.orientation == .standard)
    #expect(!display.rotating)
    #expect(display.rotationError != nil)
    display.retryRotation()
    #expect(backend.requests.last == .counterclockwise)
    #expect(display.rotating)
    display.disconnect(restore: false)
    #expect(!display.rotating)
}
