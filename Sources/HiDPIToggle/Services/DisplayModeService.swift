import CGSPrivate
import CoreGraphics
import Foundation

enum DisplayError: LocalizedError {
    case read, unavailable, configuration(CGError)

    var errorDescription: String? {
        switch self {
        case .read: "Couldn’t read display modes. Try refreshing."
        case .unavailable: "This mode is no longer available. Choose another mode."
        case .configuration(let error): "Couldn’t change display mode (\(error.rawValue))."
        }
    }
}

protocol ModeBackend {
    var count: Int32 { get }
    var currentIndex: Int32 { get }
    func mode(at index: Int32) -> DisplayMode
    func apply(_ index: Int32) throws(DisplayError)
}

struct WindowServer: ModeBackend {
    let id: CGDirectDisplayID

    var count: Int32 {
        var count: Int32 = 0
        CGSGetNumberOfDisplayModes(id, &count)
        return count
    }

    var currentIndex: Int32 {
        var index: Int32 = -1
        CGSGetCurrentDisplayMode(id, &index)
        return index
    }

    func mode(at index: Int32) -> DisplayMode {
        var info = CGSDisplayModeDescription()
        CGSGetDisplayModeDescriptionOfLength(
            id, index, &info, Int32(MemoryLayout<CGSDisplayModeDescription>.size)
        )
        return DisplayMode(
            index: index,
            resolution: Resolution(width: Int(info.width), height: Int(info.height)),
            hertz: Int(info.freq), density: info.density, flags: info.flags
        )
    }

    func apply(_ index: Int32) throws(DisplayError) {
        var config: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&config)
        guard begin == .success, let config else { throw DisplayError.configuration(begin) }
        let result = CGSConfigureDisplayMode(config, id, index)
        guard result == .success else {
            CGCancelDisplayConfiguration(config)
            throw DisplayError.configuration(result)
        }
        let completion = CGCompleteDisplayConfiguration(config, .forSession)
        guard completion == .success else { throw DisplayError.configuration(completion) }
    }
}

struct ModeOptions: Equatable {
    let current: DisplayMode
    let resolutions: [Resolution]
    let rates: [Int]
    let canToggle: Bool
}

final class DisplayModeService {
    private let backend: any ModeBackend
    private var catalog: ModeCatalog?
    private var modeCount: Int32 = 0
    private var lastMode: DisplayMode?

    init(_ backend: any ModeBackend) {
        self.backend = backend
    }

    func read(invalidate: Bool = false) throws(DisplayError) -> ModeOptions {
        if invalidate { catalog = nil }
        let count = backend.count
        let index = backend.currentIndex
        guard index >= 0, index < count else {
            catalog = nil
            throw DisplayError.read
        }
        let current = backend.mode(at: index)
        guard current.resolution.width > 0, current.resolution.height > 0,
              current.density.isFinite, current.density > 0 else {
            catalog = nil
            throw DisplayError.read
        }
        // A notification for our own switch only needs the current descriptor.
        if catalog == nil || count != modeCount || current != lastMode {
            catalog = ModeCatalog((0..<count).map { $0 == index ? current : backend.mode(at: $0) })
            modeCount = count
        }
        lastMode = current
        guard let catalog else { throw DisplayError.read }
        return options(current, catalog)
    }

    private func options(_ mode: DisplayMode, _ catalog: ModeCatalog) -> ModeOptions {
        ModeOptions(
            current: mode, resolutions: catalog.resolutions(for: mode), rates: catalog.rates(for: mode),
            canToggle: catalog.target(for: .hiDPI(!mode.isHiDPI), from: mode) != nil
        )
    }

    func change(_ request: ModeChange) throws(DisplayError) -> ModeOptions {
        let before = try read()
        guard let catalog, let target = catalog.target(for: request, from: before.current) else {
            throw DisplayError.unavailable
        }
        if target == before.current { return before }
        // Never send a cached index if a reconnect reordered the list.
        guard backend.mode(at: target.index) == target else {
            self.catalog = nil
            throw DisplayError.unavailable
        }
        try backend.apply(target.index)
        lastMode = target
        return options(target, catalog)
    }
}
