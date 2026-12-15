struct Resolution: Hashable {
    let width: Int
    let height: Int

    var label: String { "\(width) × \(height)" }
}

struct DisplayMode: Equatable {
    let index: Int32
    let resolution: Resolution
    let hertz: Int
    let density: Float
    let flags: UInt32

    var isHiDPI: Bool { density == 2 }
    var isSelectable: Bool {
        // WindowServer includes stub/safe modes alongside real modes.
        flags & 0x4000_0000 == 0 && resolution.width > 0 && resolution.height > 0
            && density.isFinite && density > 0
    }

    static func rateLabel(_ hertz: Int) -> String {
        hertz == 0 ? "Variable" : "\(hertz) Hz"
    }
}

enum ModeChange {
    case hiDPI(Bool)
    case resolution(Resolution)
    case refreshRate(Int)
}

/// Build the menus and the switch targets from the same set of usable modes.
struct ModeCatalog {
    private struct Group: Hashable {
        let density: Float
        let resolution: Resolution
    }

    private var modes: [Group: [Int: DisplayMode]] = [:]
    private var resolutions: [Float: [Resolution]] = [:]
    private var rates: [Group: [Int]] = [:]

    init(_ entries: [DisplayMode]) {
        for mode in entries where mode.isSelectable {
            let group = Group(density: mode.density, resolution: mode.resolution)
            if modes[group] == nil {
                resolutions[mode.density, default: []].append(mode.resolution)
            }
            if modes[group]?[mode.hertz] == nil {
                modes[group, default: [:]][mode.hertz] = mode
            }
        }
        for (density, sizes) in resolutions {
            resolutions[density] = sizes.sorted {
                ($0.width * $0.height, $0.width) > ($1.width * $1.height, $1.width)
            }
        }
        rates = modes.mapValues { $0.keys.sorted(by: >) }
    }

    func resolutions(for mode: DisplayMode) -> [Resolution] {
        resolutions[mode.density] ?? []
    }

    func rates(for mode: DisplayMode) -> [Int] {
        rates[Group(density: mode.density, resolution: mode.resolution)] ?? []
    }

    func target(for change: ModeChange, from current: DisplayMode) -> DisplayMode? {
        var density = current.density
        var size = current.resolution
        switch change {
        case .hiDPI(let enabled): density = enabled ? 2 : 1
        case .resolution(let resolution): size = resolution
        case .refreshRate(let rate):
            return modes[Group(density: density, resolution: size)]?[rate]
        }
        let group = Group(density: density, resolution: size)
        // Preserve the rate, including variable refresh. Otherwise prefer the highest fixed rate.
        guard let choices = modes[group], let highest = rates[group]?.first else { return nil }
        return choices[current.hertz] ?? choices[highest]
    }
}
