import Foundation
import os

enum LogLevel: String {
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"
    case debug = "DEBUG"
}

enum Logger {
    private static let osLog = os.Logger(subsystem: "com.oldschool.player", category: "general")

    static func log(_ message: String, level: LogLevel = .info) {
        #if DEBUG
        let timestamp = ISO8601DateFormatter().string(from: Date())
        print("[\(timestamp)] [\(level.rawValue)] \(message)")
        #endif

        switch level {
        case .debug:
            osLog.debug("\(message)")
        case .info:
            osLog.info("\(message)")
        case .warning:
            osLog.warning("\(message)")
        case .error:
            osLog.error("\(message)")
        }
    }
}
