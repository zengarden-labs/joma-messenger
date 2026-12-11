import CryptoKit
import Foundation
import JamiBridge

/// crates/copper-backup's file: `COPPER-BACKUP 1\n`, a JSON header line, then Jami's account
/// archive sealed with ChaCha20-Poly1305 (tag last, the header line as associated data)
/// under a key from the password by Argon2id.
enum Backup {
    enum Failure: Error, CustomStringConvertible {
        case notBackup, damaged, unknownFormat, wrongPassword, keyFailed(Int32)
        var description: String {
            switch self {
            case .notBackup: "not a Copper backup"
            case .damaged: "damaged backup"
            case .unknownFormat: "unknown backup format"
            case .wrongPassword: "wrong password (or a damaged backup)"
            case .keyFailed(let e): "could not derive the key (argon2 \(e))"
            }
        }
    }

    static let magic = Data("COPPER-BACKUP 1\n".utf8)
    /// Backups made before the rename to Copper (0.6).
    static let legacyMagic = Data("JOMA-BACKUP 1\n".utf8)

    /// Jami's account archive inside a backup. Slow on purpose (Argon2id, 64 MiB):
    /// call it off the main thread.
    static func open(_ data: Data, password: String) throws -> Data {
        guard let m = [magic, legacyMagic].first(where: { data.starts(with: $0) }) else { throw Failure.notBackup }
        let rest = data.dropFirst(m.count)
        guard let nl = rest.firstIndex(of: UInt8(ascii: "\n")) else { throw Failure.damaged }
        let line = Data(rest[rest.startIndex..<nl])
        let sealed = Data(rest[rest.index(after: nl)...])
        guard let h = try JSONSerialization.jsonObject(with: line) as? [String: Any] else { throw Failure.damaged }
        guard h["kdf"] as? String == "argon2id", h["cipher"] as? String == "chacha20-poly1305" else {
            throw Failure.unknownFormat
        }
        guard let salt = Data(base64Encoded: h["salt"] as? String ?? ""),
              let nonce = Data(base64Encoded: h["nonce"] as? String ?? ""), nonce.count == 12,
              let m = h["m_kib"] as? Int, let t = h["t"] as? Int, sealed.count >= 16
        else { throw Failure.damaged }
        let p = h["p"] as? Int ?? 1

        var key = [UInt8](repeating: 0, count: 32)
        let pw = Array(password.utf8)
        let rc = pw.withUnsafeBufferPointer { pwb in
            salt.withUnsafeBytes { sb in
                pwb.withMemoryRebound(to: CChar.self) { pwc in
                    copper_argon2id(pwc.baseAddress, pwc.count, sb.bindMemory(to: UInt8.self).baseAddress, sb.count,
                                  UInt32(t), UInt32(m), UInt32(p), &key, key.count)
                }
            }
        }
        guard rc == 0 else { throw Failure.keyFailed(rc) }
        do {
            let box = try ChaChaPoly.SealedBox(nonce: ChaChaPoly.Nonce(data: nonce),
                                               ciphertext: sealed.dropLast(16), tag: sealed.suffix(16))
            return try ChaChaPoly.open(box, using: SymmetricKey(data: key), authenticating: line)
        } catch {
            throw Failure.wrongPassword
        }
    }

    #if DEBUG
    /// crates/copper-backup/testdata/sample.copperbk (password `copper sample password`, archive
    /// `sample archive`): the decoder checks itself once in debug builds.
    static func selfCheck() -> String {
        guard let data = Data(base64Encoded: "Sk9NQS1CQUNLVVAgMQp7ImtkZiI6ImFyZ29uMmlkIiwibV9raWIiOjY1NTM2LCJ0IjozLCJwIjoxLCJzYWx0IjoiZ0NVVGh0T2c1YVk1WldYSUVkWFJGQT09Iiwibm9uY2UiOiJhS2NjSEszQWVsZGllZkR0IiwiY2lwaGVyIjoiY2hhY2hhMjAtcG9seTEzMDUiLCJhY2NvdW50IjoiMDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDEyMzQ1Njc4OSIsImxhYmVsIjoic2FtcGxlIiwiY3JlYXRlZCI6MTc5NTAwMDAwMH0KLPK5Ent7J2LM9rA2RjklAua/D7DDSmIT1nLMQWO5") else { return "sample: unreadable" }
        do {
            let archive = try open(data, password: "copper sample password")
            guard String(decoding: archive, as: UTF8.self) == "sample archive" else { return "sample: wrong archive" }
        } catch {
            return "sample: \(error)"
        }
        do {
            _ = try open(data, password: "wrong password!")
            return "sample: a wrong password opened it"
        } catch Failure.wrongPassword {
            return "backup decoder ok"
        } catch {
            return "sample: \(error)"
        }
    }
    #endif
}
