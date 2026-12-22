import Foundation
import Security

enum PasswordMode: String, CaseIterable, Identifiable {
    case passphrase = "Passphrase"
    case password = "Password"
    case token = "Hex Token"

    var id: String { rawValue }
}

struct ForgedSecret {
    var value: String
    var strength: Double
    var label: String
}

enum PasswordForge {
    private static let words = [
        "amber", "anchor", "apple", "atlas", "bamboo", "beacon", "birch", "breeze", "canyon", "cedar",
        "cinder", "clover", "copper", "coral", "cotton", "crane", "dawn", "delta", "ember", "falcon",
        "fern", "fjord", "flint", "forest", "frost", "garden", "glacier", "harbor", "hazel", "horizon",
        "ivory", "jasper", "juniper", "lagoon", "lantern", "linen", "maple", "marble", "meadow", "mist",
        "moss", "nectar", "nickel", "nova", "oak", "olive", "onyx", "orbit", "otter", "pebble",
        "pepper", "pine", "plaza", "quartz", "raven", "reef", "ridge", "river", "sable", "sage",
        "shadow", "silver", "solar", "sparrow", "spruce", "stone", "storm", "summit", "thunder", "timber",
        "topaz", "trail", "valley", "velvet", "violet", "willow", "winter", "zephyr"
    ]

    static func generate(mode: PasswordMode, length: Int, symbols: Bool) -> ForgedSecret {
        switch mode {
        case .passphrase:
            return passphrase()
        case .password:
            return password(length: length, symbols: symbols)
        case .token:
            return token(bytes: max(8, min(32, length)))
        }
    }

    static func passphrase() -> ForgedSecret {
        let a = pick(words)
        let b = pick(words)
        let c = pick(words)
        let n = 10 + Int(randomByte() % 90)
        let value = "\(a)-\(b)-\(n)-\(c)"
        return ForgedSecret(value: value, strength: 0.82, label: "Strong passphrase")
    }

    static func password(length: Int, symbols: Bool) -> ForgedSecret {
        let len = max(12, min(32, length))
        let letters = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ")
        let digits = Array("23456789")
        let symbolChars = Array("!@#$%^&*-_=+?")
        var alphabet = letters + digits
        if symbols { alphabet += symbolChars }
        var chars: [Character] = [
            pick(letters.filter { $0.isLowercase }),
            pick(letters.filter { $0.isUppercase }),
            pick(digits)
        ]
        if symbols { chars.append(pick(symbolChars)) }
        while chars.count < len { chars.append(pick(alphabet)) }
        var rng = SecureRandom()
        chars.shuffle(using: &rng)
        let value = String(chars)
        var score = Double(len) / 32.0
        if symbols { score += 0.12 }
        score = min(1, max(0.35, score))
        let label = score > 0.8 ? "Very strong" : (score > 0.6 ? "Strong" : "Good")
        return ForgedSecret(value: value, strength: score, label: label)
    }

    static func token(bytes: Int) -> ForgedSecret {
        var data = [UInt8](repeating: 0, count: bytes)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes, &data)
        let value = data.map { String(format: "%02x", $0) }.joined()
        let score = min(1, Double(bytes) / 24.0)
        return ForgedSecret(value: value, strength: score, label: "\(bytes * 8)-bit token")
    }

    private static func pick<T>(_ items: [T]) -> T {
        items[Int(randomIndex(upper: items.count))]
    }

    private static func randomByte() -> UInt8 {
        var b: UInt8 = 0
        _ = SecRandomCopyBytes(kSecRandomDefault, 1, &b)
        return b
    }

    private static func randomIndex(upper: Int) -> UInt32 {
        guard upper > 0 else { return 0 }
        var value: UInt32 = 0
        _ = SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt32>.size, &value)
        return value % UInt32(upper)
    }
}

private struct SecureRandom: RandomNumberGenerator {
    mutating func next() -> UInt64 {
        var value: UInt64 = 0
        _ = SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt64>.size, &value)
        return value
    }
}
