import CoreGraphics

struct ScreenPlacement: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let name: String
    let main: Bool
    let mirrored: Bool
    var bounds: CGRect
}

/// Coordinates are logical points, with positive Y going down from the main display.
struct DisplayLayout: Equatable {
    private(set) var screens: [ScreenPlacement]

    var extent: CGRect {
        screens.reduce(CGRect.null) { $0.union($1.bounds) }
    }

    var restriction: String? {
        if screens.contains(where: \.mirrored) {
            return "Turn off display mirroring in System Settings to arrange screens."
        }
        if screens.count < 2 {
            return "Connect a second display to arrange your desktop."
        }
        if screens.filter(\.main).count != 1 || screens.contains(where: { $0.bounds.isEmpty }) {
            return "Waiting for macOS to finish configuring the displays."
        }
        return nil
    }

    private func touches(_ a: CGRect, _ b: CGRect) -> Bool {
        let x = min(a.maxX, b.maxX) - max(a.minX, b.minX)
        let y = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        return (x == 0 && y > 0) || (y == 0 && x > 0)
    }

    /// Every screen must have a continuous path back to the main display.
    var connected: Bool {
        guard let main = screens.first(where: \.main) else { return false }
        var visited = Set([main.id])
        var queue = [main]
        while let screen = queue.popLast() {
            for other in screens where !visited.contains(other.id) && touches(screen.bounds, other.bounds) {
                visited.insert(other.id)
                queue.append(other)
            }
        }
        return visited.count == screens.count
    }

    func validChange(from original: DisplayLayout) -> Bool {
        guard original.restriction == nil, restriction == nil, connected,
              screens.count == original.screens.count else { return false }
        for (index, screen) in screens.enumerated() {
            let old = original.screens[index]
            let rect = screen.bounds
            guard old.id == screen.id, old.main == screen.main, old.bounds.size == rect.size,
                  !screen.main || rect.origin == .zero,
                  Int32(exactly: rect.minX) != nil, Int32(exactly: rect.minY) != nil,
                  !screens.prefix(index).contains(where: { !$0.bounds.intersection(rect).isEmpty })
            else { return false }
        }
        return true
    }

    /// Project the drop onto each available edge. Align nearby ends and centers,
    /// while still allowing arbitrary offsets along the shared edge.
    func snapped(_ id: CGDirectDisplayID, to point: CGPoint, tolerance: CGFloat) -> CGRect? {
        guard let item = screens.first(where: { $0.id == id }) else { return nil }
        let others = screens.filter { $0.id != id }.map(\.bounds)
        let size = item.bounds.size
        func aligned(_ position: CGFloat, length: CGFloat, low: CGFloat, high: CGFloat) -> CGFloat {
            let stops = [low, (low + high - length) / 2, high - length]
            let nearest = stops.min { abs($0 - position) < abs($1 - position) } ?? position
            if abs(nearest - position) <= tolerance { return nearest.rounded() }
            let contact = min(32, length, high - low)
            return max(low - length + contact, min(position.rounded(), high - contact))
        }
        var best: CGRect?
        var distance = CGFloat.infinity
        for target in others {
            let x = aligned(point.x, length: size.width, low: target.minX, high: target.maxX)
            let y = aligned(point.y, length: size.height, low: target.minY, high: target.maxY)
            let candidates = [
                CGPoint(x: target.minX - size.width, y: y),
                CGPoint(x: target.maxX, y: y),
                CGPoint(x: x, y: target.minY - size.height),
                CGPoint(x: x, y: target.maxY)
            ]
            for origin in candidates {
                let rect = CGRect(origin: origin, size: size)
                let delta = hypot(point.x - origin.x, point.y - origin.y)
                if delta < distance && !others.contains(where: { !$0.intersection(rect).isEmpty }) {
                    best = rect
                    distance = delta
                }
            }
        }
        return best
    }

    mutating func move(_ id: CGDirectDisplayID, to point: CGPoint, tolerance: CGFloat) {
        guard let index = screens.firstIndex(where: { $0.id == id }),
              let rect = snapped(id, to: point, tolerance: tolerance) else { return }
        screens[index].bounds = rect
        // Dragging the main screen shifts all other origins without changing which screen is primary.
        if screens[index].main {
            for i in screens.indices {
                screens[i].bounds = screens[i].bounds.offsetBy(dx: -rect.minX, dy: -rect.minY)
            }
        }
    }
}
