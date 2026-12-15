import Foundation
import Testing
@testable import HiDPIToggle

@MainActor final class FakeBrightness: BrightnessDevice {
    let method: BrightnessMethod
    let initialValue: Double
    var writes: [Double] = []
    var pending: CheckedContinuation<Bool, Never>?
    var restored = false

    init(_ method: BrightnessMethod = .hardware(maximum: 100), value: Double = 0.6) {
        self.method = method
        self.initialValue = value
    }

    func write(_ value: Double) async -> Bool {
        writes.append(value)
        return await withCheckedContinuation { pending = $0 }
    }

    func complete(_ success: Bool) {
        pending?.resume(returning: success)
        pending = nil
    }

    func close(restore: Bool) {
        restored = restore
        complete(true)
    }
}

@MainActor func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while !condition(), ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(2))
    }
    try #require(condition())
}

@Test func ambiguousMonitorsNeverSharePreferences() {
    func monitor(_ uuid: String?) -> DisplayIdentity {
        DisplayIdentity(vendor: 1, model: 2, serial: 0, uuid: uuid)
    }
    let a = monitor("a"), b = monitor("b")
    #expect(a.preferenceKey(among: [a, b]) != b.preferenceKey(among: [a, b]))
    #expect(a.preferenceKey(among: [a, a]) == nil)
    #expect(monitor(nil).preferenceKey(among: [monitor(nil)]) == nil)
    let known = DisplayIdentity(vendor: 1, model: 2, serial: 3, uuid: "x")
    #expect(known.preferenceKey(among: [known]) == "1.2.3")
}

@Test @MainActor func softwareClampsLegacyZeroAndRestoresOnClose() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(0.0, forKey: "softwareBrightness.test")
    let preferences = DisplayPreferences(key: "test", defaults: defaults)
    let brightness = BrightnessController(preferences: preferences)
    let device = FakeBrightness(.software, value: 1)
    brightness.attach(device)
    try await waitUntil { device.pending != nil }
    #expect(device.writes == [0.1])
    brightness.set(0)
    #expect(brightness.value == 0.1)
    device.complete(true)
    try await waitUntil { defaults.double(forKey: "softwareBrightness.test") == 0.1 }
    brightness.set(0.9)
    brightness.finishEditing()
    try await waitUntil { device.pending != nil }
    device.complete(false)
    try await waitUntil { brightness.error != nil }
    #expect(brightness.value == 0.1)
    #expect(preferences.softwareValue == 0.1)
    brightness.close(restore: true)
    #expect(device.restored)
}

@Test @MainActor func hardwareCoalescesWhileBusyAndRollsBackToLastSuccess() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let brightness = BrightnessController(preferences: .init(key: "test", defaults: defaults))
    let device = FakeBrightness()
    brightness.attach(device)
    brightness.set(0.601)
    brightness.finishEditing()
    await Task.yield()
    #expect(device.writes.isEmpty)
    brightness.set(0.7)
    try await waitUntil { device.pending != nil }
    for step in 71...95 { brightness.set(Double(step) / 100) }
    brightness.finishEditing()
    #expect(device.writes == [0.7])
    device.complete(true)
    try await waitUntil { device.pending != nil }
    #expect(device.writes == [0.7, 0.95])
    device.complete(false)
    try await waitUntil { brightness.error != nil }
    #expect(brightness.value == 0.7)
    #expect(defaults.object(forKey: "hardwareBrightness.test") == nil)
    #expect(defaults.object(forKey: "softwareBrightness.test") == nil)
}

@Test @MainActor func closeIgnoresLateResults() async throws {
    let brightness = BrightnessController(preferences: .init(key: nil))
    let first = FakeBrightness()
    brightness.attach(first)
    brightness.set(0.4)
    try await waitUntil { first.pending != nil }
    brightness.close(restore: false)
    brightness.attach(FakeBrightness(value: 0.8))
    await Task.yield()
    #expect(brightness.value == 0.8)
    #expect(brightness.error == nil)
}
