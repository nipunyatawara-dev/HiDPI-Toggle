import SwiftUI

struct DisplayCard: View {
    let display: ExternalDisplay

    var body: some View {
        VStack(spacing: 10) {
            if let options = display.options {
                scalingSwitch(options)
            }
            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    if let options = display.options {
                        ModeMenu(
                            title: "Resolution", value: options.current.resolution,
                            choices: options.resolutions, label: { $0.label },
                            select: { display.change(.resolution($0)) }
                        )
                        ModeMenu(
                            title: "Refresh rate", value: options.current.hertz,
                            choices: options.rates, label: DisplayMode.rateLabel,
                            select: { display.change(.refreshRate($0)) }
                        )
                    }
                    orientation
                }
                .disabled(display.rotating)
                if let error = display.rotationError {
                    PanelError(message: error, retry: display.retryRotation)
                }
                if let error = display.modeError {
                    PanelError(message: error.localizedDescription, retry: display.retryModeRead)
                }
                Divider()
                BrightnessSlider(controller: display.brightness) {
                    display.brightness.connect(display.id)
                }
            }
            .padding(10)
            .panelSurface()
        }
        .font(.system(size: 12, weight: .semibold))
    }

    private func scalingSwitch(_ options: ModeOptions) -> some View {
        let enabled = options.current.isHiDPI
        let scaling = enabled ? "Retina scaling" : "Standard scaling"
        return Toggle(isOn: Binding(
            get: { enabled },
            set: { display.change(.hiDPI($0)) }
        )) {
            HStack(spacing: 10) {
                Image(systemName: "square.on.square")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(enabled ? .white : PanelStyle.secondary)
                    .frame(width: 32, height: 32)
                    .background(enabled ? PanelStyle.accent : PanelStyle.control,
                                in: .rect(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("HiDPI").font(.system(size: 15, weight: .bold))
                    Text(options.canToggle ? scaling : "Scaling locked at this resolution")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(PanelStyle.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.regular)
        .disabled(!options.canToggle || display.rotating)
        .help(options.canToggle ? "Toggle Retina scaling" : "No matching mode at this resolution")
        .padding(12)
        .background(PanelStyle.accent.opacity(enabled ? 0.14 : 0),
                    in: .rect(cornerRadius: PanelStyle.cardRadius, style: .continuous))
        .panelSurface()
    }

    @ViewBuilder private var orientation: some View {
        if display.rotating {
            ModeTile(title: "Orientation", value: "Rotating…")
        } else if let angle = display.orientation, display.canRotate {
            ModeMenu(
                title: "Orientation", value: angle, choices: Orientation.allCases,
                label: { $0.label }, select: { display.rotate(to: $0) }
            )
        } else {
            ModeTile(title: "Orientation", value: "Unavailable")
                .help("This display or configuration doesn’t support rotation.")
        }
    }
}

private struct ModeMenu<Value: Hashable>: View {
    let title: String
    let value: Value
    let choices: [Value]
    let label: (Value) -> String
    let select: (Value) -> Void

    var body: some View {
        if choices.count > 1 {
            menu
        } else {
            ModeTile(title: title, value: label(value))
        }
    }

    private var menu: some View {
        Menu {
            ForEach(choices, id: \.self) { choice in
                Button {
                    select(choice)
                } label: {
                    if choice == value {
                        Label(label(choice), systemImage: "checkmark")
                    } else {
                        Text(label(choice))
                    }
                }
            }
        } label: {
            ModeTile(title: title, value: label(value), selectable: true)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(label(value))
    }
}

private struct ModeTile: View {
    let title: String
    let value: String
    var selectable = false
    @ViewState private var hovered = false

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 3) {
                Text(title)
                if selectable {
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(PanelStyle.secondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PanelStyle.primary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 4)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 48)
        .background(hovered && selectable ? PanelStyle.hoveredTile : PanelStyle.tile,
                    in: .rect(cornerRadius: PanelStyle.controlRadius, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
    }
}
