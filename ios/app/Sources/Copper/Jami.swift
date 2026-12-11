import Foundation
import JamiBridge

/// An error libjami (or the shim) answered.
struct JamiError: Error, CustomStringConvertible {
    let description: String
    init(_ s: String) { description = s }
}

/// libjami through the desktop's shim (crates/copper-jami/shim): calls are JSON
/// `{"m": method, "a": args}`, signals arrive as `{"s": signal, "a": args}`.
enum Jami {
    // libjami::InitFlag
    static let consoleLog: UInt16 = 1 << 1
    static let syslog: UInt16 = 1 << 3
    static let noLocalAudio: UInt16 = 1 << 6
    static let noLocalVideo: UInt16 = 1 << 7

    /// Signals, delivered on the main actor as the raw JSON line.
    nonisolated(unsafe) static var onSignal: (@MainActor (String) -> Void)?

    /// libjami's data: Application Support/jami (accounts, conversations, profiles), kept
    /// and backed up with the app; its cache in Caches.
    static let files: URL = {
        let fm = FileManager.default
        return fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("jami")
    }()

    /// The folders and device name, init, the signal handlers and start. Blocks while the
    /// daemon starts: call it off the main thread.
    static func start(device: String) -> Bool {
        let fm = FileManager.default
        let config = files.appendingPathComponent("config")
        let cache = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("jami")
        for d in [files, config, cache] { try? fm.createDirectory(at: d, withIntermediateDirectories: true) }
        copper_ios_paths(files.path, config.path, cache.path, device)
        // libjami asks for the camera when a call sends video (Camera.swift).
        copper_ios_camera({ device, start, _ in
            guard let device else { return }
            Camera.shared.capture(String(cString: device), start)
        }, nil)
        // libjami's log into the system log, where `idevicesyslog` reads it over USB.
        // libjami plays and records calls itself (its CoreAudio layer, which sets up the
        // audio session); the camera is the app's (managed by the client on iOS).
        let flags = syslog
        guard copper_jami_init(flags, { json, _ in
            guard let json else { return }
            let line = String(cString: json)
            Task { @MainActor in Jami.onSignal?(line) }
        }, nil) else { return false }
        copper_ios_add_camera(Camera.device, Int32(Camera.width), Int32(Camera.height), Int32(Camera.rate))
        return true
    }

    /// One call; its result (`r`), or the daemon's error.
    @discardableResult
    static func call(_ method: String, _ args: [Any] = []) throws -> Any? {
        let request = try JSONSerialization.data(withJSONObject: ["m": method, "a": args])
        guard let out = copper_jami_call(String(decoding: request, as: UTF8.self)) else {
            throw JamiError("no answer from libjami")
        }
        defer { copper_jami_free(out) }
        let answer = try JSONSerialization.jsonObject(with: Data(String(cString: out).utf8)) as? [String: Any]
        if let e = answer?["e"] as? String { throw JamiError(e) }
        let r = answer?["r"]
        return r is NSNull ? nil : r
    }

    static func strings(_ method: String, _ args: [Any] = []) -> [String] {
        ((try? call(method, args)) as? [String]) ?? []
    }

    static func details(_ method: String, _ args: [Any] = []) -> [String: String] {
        ((try? call(method, args)) as? [String: String]) ?? [:]
    }

    static func detailsList(_ method: String, _ args: [Any] = []) -> [[String: String]] {
        ((try? call(method, args)) as? [[String: String]]) ?? []
    }
}

/// A signal: its name and arguments.
struct Signal {
    let name: String
    let args: [Any]

    init?(_ line: String) {
        guard let o = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              let s = o["s"] as? String else { return nil }
        name = s
        args = o["a"] as? [Any] ?? []
    }

    func s(_ i: Int) -> String { i < args.count ? (args[i] as? String ?? "") : "" }
    func n(_ i: Int) -> Int { i < args.count ? (args[i] as? NSNumber)?.intValue ?? 0 : 0 }
    func object(_ i: Int) -> [String: Any] { i < args.count ? (args[i] as? [String: Any] ?? [:]) : [:] }
    func stringMap(_ i: Int) -> [String: String] { i < args.count ? (args[i] as? [String: String] ?? [:]) : [:] }
    func list(_ i: Int) -> [[String: Any]] { i < args.count ? (args[i] as? [[String: Any]] ?? []) : [] }
}

/// A contact's id without `ring:`/`jami:` and without `@host`.
func bareURI(_ uri: String) -> String {
    var u = Substring(uri)
    for p in ["ring:", "jami:"] where u.hasPrefix(p) { u = u.dropFirst(p.count) }
    return String(u.split(separator: "@").first ?? u)
}
