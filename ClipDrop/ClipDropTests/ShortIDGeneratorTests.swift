import XCTest
@testable import ClipDrop

final class ShortIDGeneratorTests: XCTestCase {

    func testDefaultLengthIsEight() {
        let id = ShortIDGenerator.generate()
        XCTAssertEqual(id.count, 8)
    }

    func testCustomLength() {
        let id = ShortIDGenerator.generate(length: 12)
        XCTAssertEqual(id.count, 12)
    }

    func testContainsOnlyURLSafeCharacters() {
        let allowedCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        for _ in 0..<100 {
            let id = ShortIDGenerator.generate()
            for char in id.unicodeScalars {
                XCTAssertTrue(allowedCharacters.contains(char), "Character '\(char)' is not URL-safe")
            }
        }
    }

    func testUniqueness() {
        let count = 1000
        var ids = Set<String>()
        for _ in 0..<count {
            ids.insert(ShortIDGenerator.generate())
        }
        XCTAssertEqual(ids.count, count, "Generated IDs should be unique")
    }

    func testEmptyLengthReturnsEmpty() {
        let id = ShortIDGenerator.generate(length: 0)
        XCTAssertEqual(id.count, 0)
    }
}
