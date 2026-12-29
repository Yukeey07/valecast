import CryptoKit
import Foundation

/// A PIN, kept as a salted hash rather than the digits themselves. The salt is per-PIN, so two people
/// — or the same person twice — never produce the same record for the same code.
enum FolderPINHash {
    /// Deliberately slow, but not so slow that unlocking feels broken on an older Mac.
    static let rounds = 100_000

    struct Record: Codable, Equatable, Sendable {
        let salt: Data
        let hash: Data
        let rounds: Int
    }

    static func make(_ pin: String, salt: Data = randomSalt()) -> Record {
        Record(salt: salt, hash: digest(pin, salt: salt, rounds: rounds), rounds: rounds)
    }

    static func matches(_ pin: String, record: Record) -> Bool {
        // Constant time is not the point of a length-4 code, but the comparison is cheap either way.
        digest(pin, salt: record.salt, rounds: record.rounds) == record.hash
    }

    static func randomSalt() -> Data {
        Data((0..<16).map { _ in UInt8.random(in: 0...255) })
    }

    static func digest(_ pin: String, salt: Data, rounds: Int) -> Data {
        var bytes = salt
        bytes.append(contentsOf: pin.utf8)
        var current = SHA256.hash(data: bytes)
        for _ in 1..<max(1, rounds) {
            current = SHA256.hash(data: Data(current))
        }
        return Data(current)
    }
}
