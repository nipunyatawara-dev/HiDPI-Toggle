import SwiftUI

struct ArrangementView: View {
    let manager: DisplayManager
    let initialSelection: CGDirectDisplayID?
    let back: () -> Void
    @ViewState private var draft: DisplayLayout?
    @ViewState private var selectedID: CGDirectDisplayID?
    @ViewState private var error: String?

    private var layout: DisplayLayout { draft ?? manager.layout }
    private var changed: Bool { layout != manager.layout }
    private var selected: CGDirectDisplayID? { selectedID ?? initialSelection }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button(action: back) { Label("Back", systemImage: "chevron.left") }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Text("Arrange Displays").font(.headline)
                Spacer()
                Button("Reset") {
                    draft = nil
                    error = nil
                }
                .disabled(!changed)
                .buttonStyle(.link)
                .frame(width: 48, alignment: .trailing)
            }
            .padding(.top, 8)
            if let restriction = layout.restriction {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.2.swap").font(.title)
                    Text(restriction).multilineTextAlignment(.center)
                }
                .foregroundStyle(PanelStyle.secondary)
                .frame(maxWidth: .infinity, minHeight: 180)
                .panelSurface()
            } else {
                Text("Drag screens to match your desk. The white bar marks the main display.")
                    .font(.system(size: 12))
                    .foregroundStyle(PanelStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ScreenMap(layout: layout, selected: selected, select: { selectedID = $0 }) { updated in
                    draft = updated
                    error = nil
                }
                .frame(height: 228)
                .panelSurface()
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(layout.screens.enumerated()), id: \.element.id) { index, screen in
                            Button { selectedID = screen.id } label: {
                                HStack(spacing: 9) {
                                    Text("\(index + 1)")
                                        .font(.caption.bold())
                                        .frame(width: 21, height: 21)
                                        .background(selected == screen.id ? PanelStyle.accent : PanelStyle.control,
                                                    in: .rect(cornerRadius: 6))
                                    Text(screen.name).lineLimit(1).truncationMode(.middle)
                                    if screen.main {
                                        Text("Main").font(.caption).foregroundStyle(PanelStyle.secondary)
                                    }
                                    Spacer()
                                    Text(Resolution(width: Int(screen.bounds.width), height: Int(screen.bounds.height)).label)
                                        .monospacedDigit()
                                        .foregroundStyle(PanelStyle.secondary)
                                }
                                .padding(.horizontal, 6)
                                .frame(height: 26)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: CGFloat(min(layout.screens.count, 4) * 30 - 4))
                Divider()
                HStack {
                    if let error {
                        Text(error).foregroundStyle(.orange)
                    } else if !layout.connected {
                        Text("Join all screens along an edge.").foregroundStyle(.orange)
                    } else {
                        Text(changed ? "Previewing changes" : "Current arrangement")
                            .foregroundStyle(PanelStyle.secondary)
                    }
                    Spacer()
                    Button("Apply", action: apply)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!changed || !layout.validChange(from: manager.layout))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: 12, weight: .medium))
        .onChange(of: manager.layout) {
            if draft != nil {
                error = "Displays changed. Review the new layout."
                draft = nil
            }
            selectedID = nil
        }
    }

    private func apply() {
        do {
            try ArrangementService.apply(layout, from: manager.layout)
            draft = nil
            manager.refreshLayout()
            back()
        } catch {
            self.error = error.localizedDescription
            manager.refreshLayout()
        }
    }
}

private struct ScreenMap: View {
    let layout: DisplayLayout
    let selected: CGDirectDisplayID?
    let select: (CGDirectDisplayID) -> Void
    let update: (DisplayLayout) -> Void

    private struct Drag {
        let id: CGDirectDisplayID
        let translation: CGSize
    }

    @GestureState private var drag: Drag?

    var body: some View {
        GeometryReader { proxy in
            let scale = min((proxy.size.width - 72) / layout.extent.width,
                            (proxy.size.height - 58) / layout.extent.height)
            ZStack {
                Canvas { context, size in
                    var dots = Path()
                    for x in stride(from: CGFloat(8), to: size.width, by: 14) {
                        for y in stride(from: CGFloat(8), to: size.height, by: 14) {
                            dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                        }
                    }
                    context.fill(dots, with: .color(.white.opacity(0.12)))
                }
                .allowsHitTesting(false)
                ForEach(Array(layout.screens.enumerated()), id: \.element.id) { index, screen in
                    let active = (drag?.id ?? selected) == screen.id
                    let moving = drag?.id == screen.id
                    let rect = screen.bounds
                    monitor(index + 1, main: screen.main, active: active)
                        .frame(width: max(1, rect.width * scale - 3), height: max(1, rect.height * scale - 3))
                        .position(x: proxy.size.width / 2 + (rect.midX - layout.extent.midX) * scale,
                                  y: proxy.size.height / 2 + (rect.midY - layout.extent.midY) * scale)
                        .offset(moving ? drag?.translation ?? .zero : .zero)
                        .zIndex(moving ? 1 : 0)
                        .onTapGesture { select(screen.id) }
                        .gesture(move(screen, scale: scale))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Display \(index + 1), \(screen.name)")
                }
            }
            .coordinateSpace(name: "layout")
            .clipShape(.rect(cornerRadius: PanelStyle.cardRadius, style: .continuous))
        }
    }

    private func move(_ screen: ScreenPlacement, scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("layout"))
            .updating($drag) { value, state, _ in
                state = Drag(id: screen.id, translation: value.translation)
            }
            .onEnded { value in
                select(screen.id)
                let origin = CGPoint(x: screen.bounds.minX + value.translation.width / scale,
                                     y: screen.bounds.minY + value.translation.height / scale)
                var next = layout
                next.move(screen.id, to: origin, tolerance: 7 / scale)
                update(next)
            }
    }

    private func monitor(_ number: Int, main: Bool, active: Bool) -> some View {
        RoundedRectangle(cornerRadius: 7)
            .fill(active ? PanelStyle.accent.opacity(0.46) : Color.white.opacity(0.12))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(active ? PanelStyle.accent : .white.opacity(0.27), lineWidth: 1.5)
                Text("\(number)").font(.system(size: 20, weight: .semibold)).minimumScaleFactor(0.5)
            }
            .overlay(alignment: .top) {
                if main {
                    Capsule().fill(.white).frame(height: 4).padding(.horizontal, 8).padding(.top, 6)
                }
            }
            .contentShape(Rectangle())
    }
}
