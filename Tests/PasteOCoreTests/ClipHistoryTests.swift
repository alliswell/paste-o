import XCTest
@testable import PasteOCore

final class ClipHistoryTests: XCTestCase {
    func testNewestFirst() {
        var history = ClipHistory()
        history.add("one"); history.add("two")
        XCTAssertEqual(history.clips.map(\.text), ["two", "one"])
    }

    func testRepeatMovesToTop() {
        var history = ClipHistory()
        history.add("one"); history.add("two"); history.add("one")
        XCTAssertEqual(history.clips.map(\.text), ["one", "two"])
    }

    func testBlankIsIgnored() {
        var history = ClipHistory()
        history.add(""); history.add(" \n\t")
        XCTAssertTrue(history.clips.isEmpty)
    }

    func testLimitDropsOldest() {
        var history = ClipHistory()
        for i in 0..<(ClipHistory.limit + 3) { history.add("\(i)") }
        XCTAssertEqual(history.clips.count, ClipHistory.limit)
        XCTAssertEqual(history.clips.last?.text, "3")
    }

    func testTextIsKeptExactlyAndPreviewIsOneLine() {
        let clip = Clip(text: "  a\n\n\tb  c ", copiedAt: Date())
        XCTAssertEqual(clip.text, "  a\n\n\tb  c ")
        XCTAssertEqual(clip.preview, "a b c")
    }

    func testPinsSitAboveRecentAndKeepTheirOrder() {
        var history = ClipHistory()
        for text in ["a", "b", "c"] { history.add(text) }
        history.togglePin("a"); history.togglePin("c")
        XCTAssertEqual(history.all.map(\.text), ["a", "c", "b"])
        history.add("d")
        XCTAssertEqual(history.all.map(\.text), ["a", "c", "d", "b"])
    }

    func testCopyingPinnedTextDoesNotRepeatIt() {
        var history = ClipHistory(pins: ["a"])
        history.add("a")
        XCTAssertEqual(history.all.map(\.text), ["a"])
    }

    func testUnpinReturnsToTopOfRecent() {
        var history = ClipHistory(pins: ["a"])
        history.add("b")
        history.togglePin("a")
        XCTAssertTrue(history.pins.isEmpty)
        XCTAssertEqual(history.clips.map(\.text), ["a", "b"])
    }

    func testClearAndLimitLeavePinsAlone() {
        var history = ClipHistory(pins: ["keep"])
        for i in 0..<(ClipHistory.limit + 3) { history.add("\(i)") }
        XCTAssertEqual(history.all.count, ClipHistory.limit + 1)
        history.clear()
        XCTAssertEqual(history.all.map(\.text), ["keep"])
    }

    func testSelectionStopsAtEnds() {
        var selection = PickerSelection(count: 2)
        selection.move(by: -1)
        XCTAssertEqual(selection.index, 0)
        selection.move(by: 5)
        XCTAssertEqual(selection.index, 1)
    }

    func testPaging() {
        var selection = PickerSelection(count: 11)
        XCTAssertEqual(selection.pageRange, 0..<9)
        selection.movePage(by: 1)
        XCTAssertEqual(selection.pageRange, 9..<11)
        XCTAssertTrue(selection.select(row: 1))
        XCTAssertEqual(selection.index, 10)
        XCTAssertFalse(selection.select(row: 2))
        selection.movePage(by: 1)
        XCTAssertEqual(selection.page, 1)
    }

    func testEmptySelection() {
        var selection = PickerSelection(count: 0)
        selection.move(by: 1)
        XCTAssertFalse(selection.select(row: 0))
        XCTAssertTrue(selection.pageRange.isEmpty)
    }

    func testPasswordsAreNotRecorded() {
        XCTAssertTrue(PasteboardPolicy.shouldRecord(types: ["public.utf8-plain-text"]))
        XCTAssertFalse(PasteboardPolicy.shouldRecord(
            types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
    }

    func testAgeLabels() {
        let now = Date()
        XCTAssertEqual(ageLabel(from: now, to: now), "NOW")
        XCTAssertEqual(ageLabel(from: now.addingTimeInterval(-125), to: now), "2M")
        XCTAssertEqual(ageLabel(from: now.addingTimeInterval(-7_300), to: now), "2H")
        XCTAssertEqual(ageLabel(from: now.addingTimeInterval(-200_000), to: now), "2D")
    }
}
