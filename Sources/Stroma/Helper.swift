// What every long-running helper needs: a log line format, a small JSON settings-and-state file, terse durations, and
// a run loop that can show windows without a Dock icon.
import AppKit

public enum Log {
    private static let stamp: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.timeZone = .current; return f }()
    /// One line to stdout, timestamped (a LaunchAgent sends stdout to its log file).
    public static func line(_ message: String) {
        print("\(stamp.string(from: Date())) \(message)")
        fflush(stdout)
    }
}

/// A JSON object kept in one file, read once at start and written whole (atomically) on save.
public final class StateFile {
    public let url: URL
    public var values: [String: Any]

    /// `name` becomes ~/.config/<name>.json.
    public init(name: String) {
        url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/\(name).json")
        values = (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any] ?? [:]
    }
    public subscript(key: String) -> Any? {
        get { values[key] }
        set { values[key] = newValue }
    }
    public func double(_ key: String, default d: Double) -> Double { (values[key] as? NSNumber)?.doubleValue ?? d }
    /// Takes `keys` from the file on disk into `values` (a person may have edited them while the helper ran); keys the
    /// file does not hold are left as they are.
    public func adopt(_ keys: [String]) {
        guard let disk = (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any] else { return }
        for k in keys { if let v = disk[k] { values[k] = v } }
    }
    public func save() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // JSONSerialization raises (it does not throw) on NaN or infinity: leave such values out.
        let clean = values.filter { !(($0.value as? Double).map { !$0.isFinite } ?? false) }
        if let data = try? JSONSerialization.data(withJSONObject: clean, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

public enum Terse {
    /// A duration in the largest unit that fits, rounded: "45s", "38m", "1h 5m", "2h". Under half a second: "<1s".
    public static func duration(_ seconds: Double) -> String {
        let s = Int(abs(seconds).rounded())
        if s < 1 { return "<1s" }
        if s < 60 { return "\(s)s" }
        let m = Int((abs(seconds) / 60).rounded())
        if m < 60 { return "\(m)m" }
        return m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m"
    }
    /// A countdown as m:ss ("4:12", "0:05").
    public static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }
}

public enum Helper {
    /// Runs the main loop as a background app: no Dock icon, no menu, windows allowed.
    public static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.run()
        exit(0)
    }
}
