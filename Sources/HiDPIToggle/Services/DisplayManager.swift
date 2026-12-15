import AppKit
import Observation

@MainActor @Observable
final class DisplayManager {
    private(set) var displays: [ExternalDisplay]
    private(set) var layout: DisplayLayout
    private(set) var error: String?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var forcePending = false

    init(displays: [ExternalDisplay] = [], layout: DisplayLayout = DisplayLayout(screens: [])) {
        self.layout = layout
        self.displays = displays
    }

    func refreshLayout() {
        let current = ArrangementService.read()
        if current != layout { layout = current }
    }

    func scheduleRefresh(force: Bool = false) {
        forcePending = forcePending || force
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) }
            catch { return }
            guard let self, !Task.isCancelled else { return }
            refresh(force: forcePending)
            forcePending = false
        }
    }

    func refresh(force: Bool = false) {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else {
            error = "Couldn’t read connected displays."
            return
        }
        var online = [CGDirectDisplayID](repeating: 0, count: max(1, Int(count)))
        guard CGGetOnlineDisplayList(UInt32(online.count), &online, &count) == .success else {
            error = "Couldn’t read connected displays."
            return
        }
        if error != nil { error = nil }
        let ids = online.prefix(Int(count)).filter { CGDisplayIsBuiltin($0) == 0 }
        let identities = ids.map(DisplayIdentity.read)
        let old = Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0) })
        let topologyChanged = old.count != ids.count || zip(ids, identities).contains {
            old[$0]?.identity != $1
        }
        let wasMirrored = layout.screens.contains(where: \.mirrored)
        refreshLayout()
        let mirroringChanged = wasMirrored != layout.screens.contains(where: \.mirrored)
        let names = Dictionary(uniqueKeysWithValues: layout.screens.map { ($0.id, $0.name) })

        for display in displays where !ids.contains(display.id) {
            display.disconnect(restore: false)
        }
        let next = zip(ids, identities).map { id, identity -> ExternalDisplay in
            let name = names[id] ?? "Display \(id)"
            let key = identity.preferenceKey(among: identities)
            let display: ExternalDisplay
            if let existing = old[id], existing.identity == identity, existing.preferenceKey == key {
                display = existing
                if display.name != name { display.name = name }
            } else {
                old[id]?.disconnect(restore: old[id]?.identity == identity)
                display = ExternalDisplay(
                    id: id, name: name, identity: identity,
                    preferenceKey: key, backend: WindowServer(id: id), rotation: SystemRotation(id: id)
                )
            }
            display.refresh(invalidate: force || topologyChanged || mirroringChanged)
            if force || topologyChanged || old[id] !== display {
                display.brightness.connect(id)
            }
            return display
        }
        if !displays.elementsEqual(next, by: { $0 === $1 }) {
            displays = next
            Log.displays.info("Connected external displays: \(next.count)")
        }
    }

    func stop() {
        refreshTask?.cancel()
        for display in displays { display.disconnect(restore: true) }
    }
}
