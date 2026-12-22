import AppKit
import Testing
@testable import Bonsplit

/// Middle-clicking a tab closes it. On macOS 26 a window starts a gesture
/// sequence on the press and ends it only on the matching release. When the tab
/// monitor let the press through but swallowed the release, then closed the tab,
/// the window stayed latched on recognizers whose view was gone, and every
/// SwiftUI tap in that window (every pane's tab strip, in every workspace) stopped
/// firing until relaunch. Seen live in cmux 2.3.0: the main window's gesture
/// environment held two `SwiftUI.AppKitGestureRecognizer`s with `view = nil`,
/// latched by an `OtherMouseDown buttonNumber=2` in a tab strip.
@Suite("Tab middle click sequence")
struct TabMiddleClickSequenceTests {
    private static let middleButton = 2

    private struct Press {
        let down: TabMiddleClickSequence.Outcome
        let up: TabMiddleClickSequence.Outcome
    }

    private func press(downOverTab: Bool, upOverTab: Bool, buttonNumber: Int = middleButton) -> Press {
        var sequence = TabMiddleClickSequence()
        let down = sequence.handle(.otherMouseDown, buttonNumber: buttonNumber, isOverTab: downOverTab)
        let up = sequence.handle(.otherMouseUp, buttonNumber: buttonNumber, isOverTab: upOverTab)
        return Press(down: down, up: up)
    }

    @Test(arguments: [(true, true), (true, false), (false, true), (false, false)])
    func theWindowSeesBothHalvesOfAMiddlePressOrNeither(downOverTab: Bool, upOverTab: Bool) {
        // Arrange / Act
        let result = press(downOverTab: downOverTab, upOverTab: upOverTab)

        // Assert
        #expect(
            result.down.deliversEvent == result.up.deliversEvent,
            "press delivered=\(result.down.deliversEvent) but release delivered=\(result.up.deliversEvent); a window that sees only one half of a press keeps its gesture sequence open"
        )
    }

    @Test func pressAndReleaseOverATabAreBothClaimedAndCloseItOnce() {
        // Arrange / Act
        let result = press(downOverTab: true, upOverTab: true)

        // Assert
        #expect(result.down == .init(deliversEvent: false, closesTab: false))
        #expect(result.up == .init(deliversEvent: false, closesTab: true))
    }

    @Test func pressOverATabReleasedElsewhereIsClaimedAndClosesNothing() {
        // Arrange / Act
        let result = press(downOverTab: true, upOverTab: false)

        // Assert
        #expect(result.down == .init(deliversEvent: false, closesTab: false))
        #expect(result.up == .init(deliversEvent: false, closesTab: false))
    }

    @Test func pressElsewhereReleasedOverATabReachesTheWindowAndClosesNothing() {
        // Arrange / Act
        let result = press(downOverTab: false, upOverTab: true)

        // Assert
        #expect(result.down == .init(deliversEvent: true, closesTab: false))
        #expect(result.up == .init(deliversEvent: true, closesTab: false))
    }

    @Test func releaseWithoutASeenPressReachesTheWindowAndClosesNothing() {
        // Arrange: the press happened before this tab's monitor existed.
        var sequence = TabMiddleClickSequence()

        // Act
        let up = sequence.handle(.otherMouseUp, buttonNumber: Self.middleButton, isOverTab: true)

        // Assert
        #expect(up == .init(deliversEvent: true, closesTab: false))
    }

    @Test func aClaimedPressDoesNotCarryOverToTheNextOne() {
        // Arrange
        var sequence = TabMiddleClickSequence()
        _ = sequence.handle(.otherMouseDown, buttonNumber: Self.middleButton, isOverTab: true)
        _ = sequence.handle(.otherMouseUp, buttonNumber: Self.middleButton, isOverTab: true)

        // Act: the next press starts elsewhere and is released over the tab.
        let down = sequence.handle(.otherMouseDown, buttonNumber: Self.middleButton, isOverTab: false)
        let up = sequence.handle(.otherMouseUp, buttonNumber: Self.middleButton, isOverTab: true)

        // Assert
        #expect(down == .init(deliversEvent: true, closesTab: false))
        #expect(up == .init(deliversEvent: true, closesTab: false))
    }

    @Test(arguments: [3, 4, 5])
    func otherButtonsPassThroughUntouched(buttonNumber: Int) {
        // Arrange / Act
        let result = press(downOverTab: true, upOverTab: true, buttonNumber: buttonNumber)

        // Assert
        #expect(result.down == .init(deliversEvent: true, closesTab: false))
        #expect(result.up == .init(deliversEvent: true, closesTab: false))
    }
}
