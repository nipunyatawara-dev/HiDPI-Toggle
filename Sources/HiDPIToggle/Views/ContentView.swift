import SwiftUI

struct ContentView: View {
    let manager: DisplayManager
    let launchAtLogin: LaunchAtLogin
    @ViewState private var selectedID: CGDirectDisplayID?
    @ViewState private var settings = false
    @ViewState private var arranging = false
    @ViewState private var refreshCount = 0

    private var selected: ExternalDisplay? {
        manager.displays.first { $0.id == selectedID } ?? manager.displays.first
    }

    var body: some View {
        Group {
            if arranging {
                ArrangementView(manager: manager, initialSelection: selected?.id) {
                    arranging = false
                }
            } else {
                controls
            }
        }
        .padding(12)
        .frame(width: arranging ? 464 : 332)
        .fixedSize(horizontal: true, vertical: true)
        .background { PanelBackground().ignoresSafeArea().allowsHitTesting(false) }
        .foregroundStyle(PanelStyle.primary)
        .tint(PanelStyle.accent)
        .environment(\.colorScheme, .dark)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            Image(systemName: "sparkles.tv")
                .font(.system(size: 29, weight: .medium))
                .foregroundStyle(.white)
                .frame(height: 52)
                .accessibilityLabel("HiDPI Toggle")

            if settings {
                SettingsView(login: launchAtLogin)
            } else {
                if let display = selected {
                    DisplaySelector(displays: manager.displays, display: display, selection: $selectedID)
                    sectionHeader
                    DisplayCard(display: display)
                        .id(display.id)
                } else {
                    sectionHeader
                    VStack(spacing: 8) {
                        Image(systemName: "display.trianglebadge.exclamationmark")
                            .font(.title)
                            .foregroundStyle(PanelStyle.secondary)
                        Text("No external displays").font(.headline)
                        Text("Connect a monitor to adjust its settings.")
                            .font(.callout)
                            .foregroundStyle(PanelStyle.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 138)
                    .panelSurface()
                }
                if let error = manager.error {
                    PanelError(message: error) { manager.refresh(force: true) }
                        .padding(.top, 10)
                }
            }

            HStack(spacing: 8) {
                Button(settings ? "Back" : "Settings", systemImage: settings ? "chevron.left" : "gearshape") {
                    settings.toggle()
                }
                .keyboardShortcut(",", modifiers: .command)
                Button("Quit", systemImage: "power") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .buttonStyle(FooterButton())
            .padding(.top, 16)
        }
    }

    private var sectionHeader: some View {
        HStack {
            Text("DISPLAY")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
            Spacer()
            Button("Arrange", systemImage: "rectangle.2.swap") {
                manager.refreshLayout()
                arranging = true
            }
            .font(.system(size: 11, weight: .semibold))
            .buttonStyle(.plain)
            .disabled(manager.displays.contains { $0.rotating })
            .keyboardShortcut("l", modifiers: .command)
            .help("Arrange displays")
            Divider().frame(height: 13)
            Button {
                refreshCount += 1
                manager.refresh(force: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .symbolEffect(.bounce, value: refreshCount)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Refresh displays and brightness")
            .accessibilityLabel("Refresh displays")
            .keyboardShortcut("r", modifiers: .command)
        }
        .foregroundStyle(PanelStyle.secondary)
        .padding(.top, 9)
        .padding(.bottom, 5)
    }
}

private struct DisplaySelector: View {
    let displays: [ExternalDisplay]
    let display: ExternalDisplay
    @Binding var selection: CGDirectDisplayID?

    private func label(_ item: ExternalDisplay) -> String {
        let matches = displays.filter { $0.name == item.name }
        guard matches.count > 1, let index = matches.firstIndex(where: { $0.id == item.id }) else {
            return item.name
        }
        return "\(item.name) (\(index + 1))"
    }

    var body: some View {
        Group {
            if displays.count == 1 {
                HStack(spacing: 10) {
                    Image(systemName: "display")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PanelStyle.accent)
                        .frame(width: 36, height: 30)
                        .background(PanelStyle.accent.opacity(0.20), in: .rect(cornerRadius: 8, style: .continuous))
                    Text(display.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(display.name)
                    Spacer(minLength: 4)
                    Circle().fill(.green).frame(width: 7, height: 7).accessibilityLabel("Connected")
                }
                .padding(.trailing, 9)
            } else if displays.count > 6 {
                ScrollView { tiles }
                    .frame(height: 3 * 32 + 2 * 4)
            } else {
                tiles
            }
        }
        .padding(4)
        .panelSurface(radius: PanelStyle.selectorRadius)
    }

    private var tiles: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 2), spacing: 4) {
            ForEach(displays) { item in
                let active = item.id == display.id
                let name = label(item)
                Button {
                    selection = item.id
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "display")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(active ? PanelStyle.accent : PanelStyle.secondary)
                        Text(name)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(active ? PanelStyle.accent.opacity(0.20) : PanelStyle.tile,
                                in: .rect(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(name)
                .accessibilityLabel(name)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }
}

private struct SettingsView: View {
    let login: LaunchAtLogin

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SETTINGS").font(.caption.bold()).tracking(0.6)
                .foregroundStyle(PanelStyle.secondary)
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: Binding(get: { login.isEnabled }, set: login.setEnabled)) {
                    HStack {
                        Label("Launch at Login", systemImage: "power")
                        Spacer()
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                if let error = login.lastError {
                    Text(error).font(.caption).foregroundStyle(.orange)
                }
                Divider()
                HStack {
                    Label("HiDPI Toggle", systemImage: "sparkles.tv")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development")
                }
                .foregroundStyle(PanelStyle.secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(13)
            .panelSurface()
        }
        .padding(.top, 8)
    }
}
