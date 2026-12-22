import Foundation

/// Launch arguments used for screenshots and automated checks.
/// `-seedSamples`, `-tab N`, `-ask "question"`, `-scanFile /path/to/image.png`
enum Launch {
    static let seedSamples = ProcessInfo.processInfo.arguments.contains("-seedSamples")
    static var initialTab: Int { UserDefaults.standard.integer(forKey: "tab") }
    static var question: String? { UserDefaults.standard.string(forKey: "ask").flatMap { $0.isEmpty ? nil : $0 } }
    static var scanFile: String? { UserDefaults.standard.string(forKey: "scanFile") }
}
