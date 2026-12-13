import Foundation

enum AppPolicy {
    static let key = "blockedPaths"

    static func group(for executable: String) -> String {
        guard let end = executable.range(of: ".app/") else { return executable }
        return String(executable[..<end.upperBound].dropLast())
    }

    static func blocks(_ paths: [String], executable: String?) -> Bool {
        guard let executable, !paths.isEmpty else { return false }
        return paths.contains(group(for: executable))
    }
}
