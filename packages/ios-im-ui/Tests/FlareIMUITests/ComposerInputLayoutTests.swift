import SwiftUI
import XCTest
@testable import FlareIMUI

final class ComposerInputLayoutTests: XCTestCase {
    func testPhoneGivesTheEditorAllWidthBeforeExpandEvenWhenEmpty() {
        let frames = ComposerInputLayout.phoneFrames(width: 390, fieldHeight: 44, expanded: false)
        XCTAssertEqual(frames, [CGRect(x: 0, y: 0, width: 346, height: 44),
                                CGRect(x: 346, y: 0, width: 44, height: 44),
                                CGRect(x: 0, y: 44, width: 390, height: 44)])
        let expanded = ComposerInputLayout.phoneFrames(width: 308, fieldHeight: 164, expanded: true)
        XCTAssertEqual(expanded[1].maxX, 308)
        XCTAssertEqual(expanded[1].maxY, expanded[0].maxY)
        XCTAssertEqual(expanded[2].minY, expanded[0].maxY)
    }

    func testExactFitOverrunNewlineAndReturnToSingleRow() {
        func stacked(_ width: CGFloat, in container: CGFloat = 906,
                     buttons: CGFloat = 272, newline: Bool = false) -> Bool {
            composerNeedsSecondRow(singleLineWidth: width, containerWidth: container,
                                   buttonWidth: buttons, hasNewline: newline)
        }
        XCTAssertFalse(stacked(0))
        XCTAssertFalse(stacked(634))
        XCTAssertTrue(stacked(634.25))
        XCTAssertTrue(stacked(0, newline: true))
        XCTAssertTrue(stacked(634, buttons: 273))
        XCTAssertFalse(stacked(634.25, in: 907))
        XCTAssertFalse(stacked(634))
    }

    func testNativeWidthUsesFontAndRenderedAttachmentInsteadOfCharacterCount() {
        let latin = NSAttributedString(string: "iiii")
        XCTAssertLessThan(composerTextWidth(latin), composerTextWidth(NSAttributedString(string: "WWWW")))
        let attachment = NSTextAttachment()
        attachment.bounds = CGRect(origin: .zero, size: CGSize(width: 26, height: 26))
        let line = NSMutableAttributedString(attributedString: latin)
        line.append(NSAttributedString(attachment: attachment))
        line.append(NSAttributedString(attachment: attachment))
        XCTAssertEqual(composerTextWidth(line), composerTextWidth(latin) + 52, accuracy: 0.01)
        XCTAssertEqual(composerTextWidth(NSAttributedString(string: "")), 0)
    }

    func testPointerOnlyStrengthensTheEdgeAndTabUsesTheBrandRing() {
        for scheme in [ColorScheme.light, .dark] {
            let colors = FlareColors.of(scheme)
            XCTAssertEqual(ComposerFocus.idle.color(colors), colors.borderPrimary)
            XCTAssertEqual(ComposerFocus.pointer.color(colors), colors.borderHover)
            XCTAssertEqual(ComposerFocus.pointer.thickness, ComposerFocus.idle.thickness)
            XCTAssertEqual(ComposerFocus.keyboard.color(colors), colors.primary)
            XCTAssertEqual(ComposerFocus.keyboard.thickness, FlareSizes.componentFocusRingWidth)
        }
    }

    func testPopupClearsSingleAndMultiRowComposersAndShrinksInsideThePane() {
        let size = CGSize(width: 960, height: 600)
        for panel in [ComposerPanel.emoji, .actions] {
            for height: CGFloat in [61, 150] {
                let composer = CGRect(x: 0, y: 600 - height, width: 960, height: height)
                let frame = ComposerPanelPlacement.frame(for: panel, composer: composer, in: size,
                                                         direction: .leftToRight)
                XCTAssertEqual(frame.width, 400)
                XCTAssertEqual(frame.height, panel == .emoji ? 372 : 311)
                XCTAssertEqual(frame.maxX, panel == .emoji ? 912 : 950)
                XCTAssertEqual(frame.maxY, composer.minY - 6)
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame))
            }
            let compact = ComposerPanelPlacement.frame(for: panel,
                composer: CGRect(x: 0, y: 174, width: 360, height: 54), in: CGSize(width: 360, height: 228),
                direction: .leftToRight)
            XCTAssertEqual(compact, CGRect(x: 10, y: 0, width: 340, height: 168))
        }
    }

    func testActionsFollowTheComposerEndInsideAWiderPaneInEitherDirection() {
        let size = CGSize(width: 960, height: 600)
        for width: CGFloat in [780, 360] {
            let composer = CGRect(x: 42, y: 475, width: width, height: 125)
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let frame = ComposerPanelPlacement.frame(for: .actions, composer: composer, in: size,
                                                         direction: direction)
                XCTAssertEqual(direction == .rightToLeft ? frame.minX - composer.minX : composer.maxX - frame.maxX, 10)
                XCTAssertEqual(composer.minY - frame.maxY, 6)
                XCTAssertEqual(frame.width, width == 780 ? 400 : 340)
            }
        }
    }
}
