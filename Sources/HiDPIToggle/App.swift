import AppKit
import SwiftUI

@main @MainActor
final class HiDPIToggleApp: NSObject, NSApplicationDelegate {
    fileprivate let manager = DisplayManager()
    private let launchAtLogin = LaunchAtLogin()
    private let panel = NSPopover()
    private var statusItem: NSStatusItem?

    static func main() {
        let app = NSApplication.shared
        let delegate = HiDPIToggleApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "sparkles.tv", accessibilityDescription: "HiDPI Toggle")
        item.button?.action = #selector(togglePanel)
        item.button?.target = self
        statusItem = item

        let host = NSHostingController(rootView: ContentView(manager: manager, launchAtLogin: launchAtLogin))
        host.sizingOptions = [.preferredContentSize]
        panel.behavior = .transient
        panel.hasFullSizeContent = PanelStyle.fullSizePopover
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentViewController = host
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(woke), name: NSWorkspace.screensDidWakeNotification, object: nil
        )
        CGDisplayRegisterReconfigurationCallback(connectionChanged, nil)
        manager.refresh()
    }

    @objc private func togglePanel() {
        guard let button = statusItem?.button else { return }
        if panel.isShown {
            panel.performClose(nil)
        } else {
            launchAtLogin.refresh()
            NSApp.activate()
            panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            panel.contentViewController?.view.window?.makeKey()
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        manager.scheduleRefresh()
    }

    @objc private func woke(_ notification: Notification) {
        manager.scheduleRefresh(force: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        CGDisplayRemoveReconfigurationCallback(connectionChanged, nil)
        manager.stop()
    }
}

// A fast unplug/replug can reuse the same ID before AppKit delivers its coalesced update.
// Invalidate cached transport handles even if the final display list looks identical.
private func connectionChanged(
    _ id: CGDirectDisplayID, _ flags: CGDisplayChangeSummaryFlags, _ context: UnsafeMutableRawPointer?
) {
    guard !flags.isDisjoint(with: [.addFlag, .removeFlag]) else { return }
    Task { @MainActor in
        (NSApp.delegate as? HiDPIToggleApp)?.manager.scheduleRefresh(force: true)
    }
}
