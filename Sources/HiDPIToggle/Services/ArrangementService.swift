import AppKit

@MainActor
enum ArrangementService {
    static func read() -> DisplayLayout {
        let screens = NSScreen.screens.compactMap { screen -> ScreenPlacement? in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let id = (screen.deviceDescription[key] as? NSNumber)?.uint32Value,
                  CGDisplayIsActive(id) != 0 else { return nil }
            return ScreenPlacement(
                id: id, name: screen.localizedName, main: id == CGMainDisplayID(),
                mirrored: CGDisplayIsInMirrorSet(id) != 0, bounds: CGDisplayBounds(id)
            )
        }.sorted { $0.main != $1.main ? $0.main : $0.id < $1.id }
        return DisplayLayout(screens: screens)
    }

    enum Failure: LocalizedError {
        case changed, invalid, system(CGError)

        var errorDescription: String? {
            switch self {
            case .changed: "The display layout changed. Review the updated positions."
            case .invalid: "Place each display against another screen without overlapping."
            case .system(let error): "macOS couldn’t apply this arrangement (\(error.rawValue))."
            }
        }
    }

    static func apply(_ layout: DisplayLayout, from original: DisplayLayout) throws {
        guard read() == original else { throw Failure.changed }
        guard layout.validChange(from: original) else { throw Failure.invalid }
        var config: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&config)
        guard begin == .success, let config else { throw Failure.system(begin) }
        for screen in layout.screens {
            let result = CGConfigureDisplayOrigin(
                config, screen.id, Int32(screen.bounds.minX), Int32(screen.bounds.minY)
            )
            guard result == .success else {
                CGCancelDisplayConfiguration(config)
                throw Failure.system(result)
            }
        }
        let result = CGCompleteDisplayConfiguration(config, .forSession)
        guard result == .success else { throw Failure.system(result) }
    }
}
