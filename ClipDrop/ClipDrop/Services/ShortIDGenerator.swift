import Foundation
import Security

// MARK: - Short ID Generator

/// Generates nanoid-style URL-safe short identifiers using cryptographically
/// secure random bytes.
enum ShortIDGenerator {

    // MARK: Character Set

    /// Full URL-safe alphabet: a-z, A-Z, 0-9, hyphen, underscore (64 characters).
    private static let alphabet: [UInt8] = Array(
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_".utf8
    )

    // MARK: - Public API

    /// Generates a random short ID of the specified length using cryptographically
    /// secure random bytes (SecRandomCopyBytes).
    ///
    /// - Parameter length: The number of characters in the generated ID. Defaults to 8.
    /// - Returns: A random URL-safe string.
    static func generate(length: Int = 8) -> String {
        precondition(length > 0, "ID length must be positive")

        let alphabetCount = alphabet.count
        // Use a bitmask for uniform distribution when alphabet size is a power of 2
        let mask = alphabetCount - 1  // 64 - 1 = 63 = 0b00111111

        // Request extra random bytes to handle masking rejections
        // Step size ensures we almost always get enough valid characters in one pass
        let step = Int(ceil(1.6 * Double(mask) * Double(length) / Double(alphabetCount)))
        var id = String()
        id.reserveCapacity(length)

        while id.count < length {
            var randomBytes = [UInt8](repeating: 0, count: step)
            let status = SecRandomCopyBytes(kSecRandomDefault, step, &randomBytes)
            guard status == errSecSuccess else {
                // Fallback: use arc4random if SecRandomCopyBytes fails
                for _ in id.count..<length {
                    let index = Int(arc4random_uniform(UInt32(alphabetCount)))
                    id.append(Character(UnicodeScalar(alphabet[index])))
                }
                return id
            }

            for byte in randomBytes where id.count < length {
                let index = Int(byte) & mask
                if index < alphabetCount {
                    id.append(Character(UnicodeScalar(alphabet[index])))
                }
            }
        }

        return id
    }
}
