import XCTest
@testable import OldSchoolPlayer

@MainActor
final class EncodingFixTests: XCTestCase {

    // MARK: - Windows-1251 Cyrillic misread as Latin-1

    func testFixCyrillicMisdecodedAsLatin1() {
        // "Витя АК" in CP1251 bytes, misread as Latin-1 → "Âèòÿ ÀÊ"
        let mojibake = "\u{00C2}\u{00E8}\u{00F2}\u{00FF} \u{00C0}\u{00CA}" // "Âèòÿ ÀÊ"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "Витя АК")
    }

    func testFixCyrillicAlbumName() {
        // "МегаPolice" in CP1251 bytes, misread as Latin-1 → "ÌåãàPolice"
        let mojibake = "\u{00CC}\u{00E5}\u{00E3}\u{00E0}Police"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "МегаPolice")
    }

    func testFixCyrillicTitle() {
        // "Кругом Тонирован" in CP1251 bytes, misread as Latin-1
        let mojibake = "\u{00CA}\u{00F0}\u{00F3}\u{00E3}\u{00EE}\u{00EC} \u{00D2}\u{00EE}\u{00ED}\u{00E8}\u{00F0}\u{00EE}\u{00E2}\u{00E0}\u{00ED}"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "Кругом Тонирован")
    }

    func testFixMixedCyrillicAndLatin() {
        // "Freestyle Про Монтано" - mixed ASCII and Cyrillic
        // CP1251 bytes misread as Latin-1: "Freestyle Ïðî Ìîíòàíî"
        let mojibake = "Freestyle \u{00CF}\u{00F0}\u{00EE} \u{00CC}\u{00EE}\u{00ED}\u{00F2}\u{00E0}\u{00ED}\u{00EE}"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "Freestyle Про Монтано")
    }

    // MARK: - Already correct strings (should not be modified)

    func testAlreadyUTF8CyrillicUnchanged() {
        let correct = "Витя АК-47"
        let result = LibraryService.fixEncodingIfNeeded(correct)
        XCTAssertEqual(result, "Витя АК-47")
    }

    func testPureASCIIUnchanged() {
        let ascii = "Berezovskiy"
        let result = LibraryService.fixEncodingIfNeeded(ascii)
        XCTAssertEqual(result, "Berezovskiy")
    }

    func testEmptyStringUnchanged() {
        let result = LibraryService.fixEncodingIfNeeded("")
        XCTAssertEqual(result, "")
    }

    func testLatinAccentedTextNotMistaken() {
        // French/Spanish accented text should NOT be re-decoded as Cyrillic.
        // "Café résumé" has only a few high bytes and they don't form valid Cyrillic words.
        let french = "Café"
        let result = LibraryService.fixEncodingIfNeeded(french)
        // "Café" has only 1 high byte out of 4 chars (25%) — below threshold,
        // and even if threshold were met, re-decoded result wouldn't look Cyrillic
        XCTAssertEqual(result, "Café")
    }

    // MARK: - Edge cases

    func testCyrillicMixedWithLongLatinSuffix() {
        // "Дисс РЕ (Feat. Bugz)" in CP1251 bytes misread as Latin-1
        // Only 6 of 20 characters are high-byte (ratio = 0.30)
        // This tests the boundary where the old > 0.3 threshold would miss it
        let mojibake = "\u{00C4}\u{00E8}\u{00F1}\u{00F1} \u{00D0}\u{00C5} (Feat. Bugz)"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "Дисс РЕ (Feat. Bugz)")
    }

    func testShortCyrillicString() {
        // "АК" in CP1251 misread as Latin-1 → "\u{00C0}\u{00CA}"
        let mojibake = "\u{00C0}\u{00CA}"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "АК")
    }

    func testCyrillicWithNumbers() {
        // "АК-47 (Интро)" in CP1251 bytes misread as Latin-1
        let mojibake = "\u{00C0}\u{00CA}-47 (\u{00C8}\u{00ED}\u{00F2}\u{00F0}\u{00EE})"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "АК-47 (Интро)")
    }

    func testCyrillicYo() {
        // "Чёрно-Белая" has ё (CP1251 byte 0xB8), misread as Latin-1: ¸
        let mojibake = "\u{00D7}\u{00B8}\u{00F0}\u{00ED}\u{00EE}-\u{00C1}\u{00E5}\u{00EB}\u{00E0}\u{00FF}"
        let fixed = LibraryService.fixEncodingIfNeeded(mojibake)
        XCTAssertEqual(fixed, "Чёрно-Белая")
    }
}
