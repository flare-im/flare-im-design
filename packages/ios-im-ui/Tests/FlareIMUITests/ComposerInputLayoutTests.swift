import SwiftUI
import XCTest
@testable import FlareIMUI

final class ComposerInputLayoutTests: XCTestCase {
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

    func testPopupTouchesTheTriggerAndShrinksInsideThePane() {
        let size = CGSize(width: 960, height: 600)
        for panel in [ComposerPanel.emoji, .actions] {
            let width = panel == .emoji ? FlareSizes.componentEmojiPanelWidth : FlareSizes.componentComposerPanelWidth
            for x: CGFloat in [0, 480, 916] {
                let trigger = CGRect(x: x, y: 540, width: 44, height: 44)
                let frame = ComposerPanelPlacement.frame(for: panel, trigger: trigger, in: size)
                XCTAssertEqual(frame.width, width)
                XCTAssertEqual(frame.maxY, trigger.minY)
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame))
                XCTAssertTrue(frame.minX <= trigger.midX && frame.maxX >= trigger.midX)
            }
            let compact = ComposerPanelPlacement.frame(for: panel, trigger: CGRect(x: 280, y: 174, width: 44, height: 44),
                                                       in: CGSize(width: 360, height: 228))
            XCTAssertEqual(compact, CGRect(x: 0, y: 0, width: 360, height: 174))
        }
    }
}
