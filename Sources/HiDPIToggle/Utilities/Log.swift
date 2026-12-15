import Foundation
import OSLog

enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.local.hidpitoggle"
    static let displays = Logger(subsystem: subsystem, category: "Displays")
    static let brightness = Logger(subsystem: subsystem, category: "Brightness")
}
