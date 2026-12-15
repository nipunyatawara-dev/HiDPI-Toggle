import SwiftUI

struct BrightnessSlider: View {
    let controller: BrightnessController
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "sun.max")
                Text("Brightness")
                Spacer()
                switch controller.state {
                case .checking:
                    ProgressView().controlSize(.small)
                case .unavailable:
                    Button("Retry", action: retry).buttonStyle(.link)
                case .ready:
                    Text(controller.value.formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit()
                        .foregroundStyle(PanelStyle.primary)
                }
            }
            .foregroundStyle(PanelStyle.secondary)
            if case .ready(let method) = controller.state {
                Slider(
                    value: Binding(get: { controller.value }, set: { controller.set($0) }),
                    in: method.range,
                    onEditingChanged: { if !$0 { controller.finishEditing() } }
                )
                .disabled(controller.error != nil && method != .software)
                .accessibilityLabel("Brightness")
                .accessibilityValue(controller.value.formatted(.percent.precision(.fractionLength(0))))
                Divider()
                Label(method == .software ? "Software dimming" : "Hardware brightness · DDC/CI",
                      systemImage: method == .software ? "circle.lefthalf.filled" : "cable.connector")
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(PanelStyle.secondary)
                .help(method == .software ? "Dims the image without changing the monitor’s backlight."
                      : "Adjusts the monitor’s physical backlight.")
            } else if controller.state == .unavailable {
                Text("Brightness control is unavailable for this display.")
                    .font(.caption)
                    .foregroundStyle(PanelStyle.secondary)
            }
            if let error = controller.error {
                PanelError(message: error, retry: retry)
            }
        }
    }
}
