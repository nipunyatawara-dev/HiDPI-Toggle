import ColorSync
import CoreGraphics
import Foundation

struct DisplayIdentity: Hashable {
    let vendor: UInt32
    let model: UInt32
    let serial: UInt32
    let uuid: String?

    static func read(_ id: CGDirectDisplayID) -> Self {
        let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
        return Self(
            vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
            serial: CGDisplaySerialNumber(id),
            uuid: uuid.map { CFUUIDCreateString(nil, $0) as String }
        )
    }

    // Keep existing serial-based keys for known monitors. Never share a zero-serial key.
    func preferenceKey(among connected: [Self]) -> String? {
        let matches = connected.filter {
            $0.vendor == vendor && $0.model == model && $0.serial == serial
        }
        let base = "\(vendor).\(model).\(serial)"
        if serial != 0 && matches.count == 1 { return base }
        guard let uuid, matches.filter({ $0.uuid == uuid }).count == 1 else { return nil }
        return "\(base).\(uuid)"
    }
}

struct DisplayPreferences {
    let key: String?
    var defaults: UserDefaults = .standard

    static let minimumDimming = 0.1

    var softwareValue: Double {
        guard let key, let value = defaults.object(forKey: "softwareBrightness.\(key)") as? Double,
              value.isFinite else { return 1 }
        return min(1, max(Self.minimumDimming, value))
    }

    func saveSoftwareValue(_ value: Double) {
        guard let key else { return }
        defaults.set(min(1, max(Self.minimumDimming, value)), forKey: "softwareBrightness.\(key)")
    }
}
