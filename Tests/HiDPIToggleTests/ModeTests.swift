import Testing
@testable import HiDPIToggle

let fullHD = Resolution(width: 1920, height: 1080)
let scaled = Resolution(width: 1600, height: 900)

func mode(_ index: Int32, _ rate: Int, density: Float = 2,
          size: Resolution = fullHD, flags: UInt32 = 0) -> DisplayMode {
    DisplayMode(index: index, resolution: size, hertz: rate, density: density, flags: flags)
}

final class FakeModes: ModeBackend {
    var entries: [DisplayMode]
    var currentIndex: Int32 = 0
    var reads = 0
    var applied: [Int32] = []
    var count: Int32 { Int32(entries.count) }

    init(_ entries: [DisplayMode]) { self.entries = entries }

    func mode(at index: Int32) -> DisplayMode {
        reads += 1
        return entries[Int(index)]
    }

    func apply(_ index: Int32) {
        currentIndex = index
        applied.append(index)
    }
}

@Test func filtersStubsAndRequiresRealCounterpartInBothDirections() throws {
    for density: Float in [1, 2] {
        let backend = FakeModes([
            mode(0, 120, density: density),
            mode(1, 60, density: 3 - density, flags: 0x4000_0000),
            mode(2, 120, density: density)
        ])
        let service = DisplayModeService(backend)
        let options = try service.read()
        #expect(!options.canToggle)
        #expect(options.rates == [120])
        #expect(options.resolutions == [fullHD])
        #expect(throws: DisplayError.self) { try service.change(.hiDPI(density == 1)) }
        #expect(backend.applied.isEmpty)
    }
}

@Test func exactThenHighestRateIncludingVariable() throws {
    let backend = FakeModes([
        mode(0, 120), mode(1, 60, size: scaled), mode(2, 144, size: scaled),
        mode(3, 120, size: scaled), mode(4, 0, density: 1, size: scaled),
        mode(5, 60, density: 1, size: scaled), mode(6, 100, density: 1, size: scaled),
        mode(7, 0, density: 1), mode(8, 60, density: 1)
    ])
    let service = DisplayModeService(backend)
    #expect(try service.change(.resolution(scaled)).current.hertz == 120)
    #expect(try service.change(.hiDPI(false)).current.hertz == 100)
    #expect(try service.change(.refreshRate(0)).current.hertz == 0)
    #expect(try service.change(.resolution(fullHD)).current.hertz == 0)
    #expect(backend.applied == [3, 6, 4, 7])
}

@Test func cachedSwitchAndNotificationAvoidFullEnumeration() throws {
    let backend = FakeModes((0..<100).map { mode(Int32($0), 60 + $0) })
    let service = DisplayModeService(backend)
    _ = try service.read()
    #expect(backend.reads == 100)
    _ = try service.change(.refreshRate(120))
    _ = try service.read()
    #expect(backend.reads == 103)
    backend.entries.append(mode(100, 240))
    #expect(try service.read().rates.first == 240)
    backend.entries[100] = mode(100, 200)
    #expect(throws: DisplayError.self) { try service.change(.refreshRate(240)) }
    #expect(backend.applied == [60])
    #expect(try service.read().rates.first == 200)
}

@Test @MainActor func errorsAreIsolatedPerMonitor() {
    let identity = DisplayIdentity(vendor: 1, model: 1, serial: 0, uuid: nil)
    func display(_ id: UInt32) -> ExternalDisplay {
        ExternalDisplay(id: id, name: "Monitor", identity: identity,
                        preferenceKey: nil, backend: FakeModes([mode(0, 60)]))
    }
    let first = display(1), second = display(2)
    first.change(.refreshRate(240))
    second.refresh()
    #expect(first.modeError != nil)
    #expect(second.modeError == nil)
}
