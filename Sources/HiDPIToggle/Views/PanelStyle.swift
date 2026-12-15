import SwiftUI

enum PanelStyle {
    // Older AppKit releases place full-size content off-center. Let the
    // system draw the backing and the arrow on those systems.
    static var fullSizePopover: Bool {
        if #available(macOS 26, *) { return true }
        return false
    }

    static let surface = Color.white.opacity(0.075)
    static let control = Color.white.opacity(0.085)
    static let tile = Color.primary.opacity(0.045)
    static let hoveredTile = Color.white.opacity(0.14)
    static let primary = Color.primary
    static let secondary = Color.secondary
    static let accent = Color.accentColor
    static let cardRadius: CGFloat = 10
    static let selectorRadius: CGFloat = 12
    static let controlRadius: CGFloat = 7
}

struct PanelBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            Color(white: 0.14)
        } else if PanelStyle.fullSizePopover {
            Color.black.opacity(0.42).background(.regularMaterial)
        } else {
            Color.clear
        }
    }
}

private struct PanelSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    let radius: CGFloat
    let lineWidth: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border = Color.white.opacity(contrast == .increased ? 0.28 : 0.11)
        content
            .background(PanelStyle.surface, in: shape)
            .overlay { shape.strokeBorder(border, lineWidth: lineWidth).allowsHitTesting(false) }
    }
}

extension View {
    func panelSurface(radius: CGFloat = PanelStyle.cardRadius, lineWidth: CGFloat = 0.7) -> some View {
        modifier(PanelSurface(radius: radius, lineWidth: lineWidth))
    }
}

struct FooterButton: ButtonStyle {
    @ViewState private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(hovered ? .white : PanelStyle.secondary)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(.white.opacity(configuration.isPressed ? 0.13 : hovered ? 0.06 : 0),
                        in: .rect(cornerRadius: PanelStyle.controlRadius, style: .continuous))
            .panelSurface(radius: PanelStyle.controlRadius, lineWidth: 0.8)
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
    }
}

struct PanelError: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(message)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Retry", action: retry)
                .buttonStyle(.link)
        }
        .font(.caption)
    }
}

// Select the State property wrapper on CLI toolchains that lack the SwiftUI macro plugin.
typealias ViewState<Value> = SwiftUI.State<Value>
