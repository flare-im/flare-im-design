import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// SearchBar entry mode (FR-027): read-only is a single button with `onActivate`, display-only
/// without it, and never a text field.
final class SearchBarEntryTests: XCTestCase {
    /// A tall proposal reproduces a search bar above a flexible list or empty state.
    /// On iOS committed input uses the actual UITextField bridge.
    @MainActor
    func testSearchBarsHugTheirContentAcrossTallPageProposals() {
        for appearance in [FlareSearchBarAppearance.filled, .quiet, .compact, .palette] {
            for readOnly in [false, true] {
                let bar = SearchBarView(text: .constant(""), readOnly: readOnly, appearance: appearance,
                                        committedOnly: true, keyboard: .init(autofocus: true), onActivate: {})
                    .environment(\.dynamicTypeSize, .large)
                #if os(iOS)
                let host = UIHostingController(rootView: bar)
                #else
                let host = NSHostingController(rootView: bar)
                #endif
                for height in [CGFloat(180), 844] {
                    let size = host.sizeThatFits(in: CGSize(width: 360, height: height))
                    XCTAssertEqual(size.height, appearance.height(readOnly: readOnly), accuracy: 1,
                                   "\(appearance) readOnly=\(readOnly) at \(height)")
                    XCTAssertEqual(size.width, 360, accuracy: 1)
                }
            }
        }
    }

    func testEntryEditorEmojiAndPaletteDimensions() {
        XCTAssertEqual(FlareSearchBarAppearance.filled.height(readOnly: true), 40)
        XCTAssertEqual(FlareSearchBarAppearance.filled.height(readOnly: false), 44)
        XCTAssertEqual(FlareSearchBarAppearance.filled.fontSize, 15)
        XCTAssertEqual(FlareSearchBarAppearance.compact.height(readOnly: false), 34)
        XCTAssertEqual(FlareSearchBarAppearance.palette.fontSize, 17)
    }

    @MainActor
    func testPaletteEscapeClosesWithoutSubmitting() throws {
        var closed = false
        let field = SearchBarView(text: .constant("abc"), appearance: .palette,
                                  keyboard: .init(onEscape: { closed = true }), onSubmit: { XCTFail() })
        try field.inspect().find(button: "Esc").tap()
        XCTAssertTrue(closed)
    }

    func testRoleFollowsReadOnlyAndHandler() {
        XCTAssertEqual(SearchBarView.role(readOnly: false, onActivate: nil), .field)
        XCTAssertEqual(SearchBarView.role(readOnly: false, onActivate: {}), .field)
        XCTAssertEqual(SearchBarView.role(readOnly: true, onActivate: {}), .entry)
        XCTAssertEqual(SearchBarView.role(readOnly: true, onActivate: nil), .display)
    }

    @MainActor
    func testReadOnlyEntryIsOneButtonLabelledByThePlaceholder() throws {
        var activations = 0
        let entry = SearchBarView(text: .constant(""), placeholder: "Search chats", readOnly: true,
                                  onActivate: { activations += 1 })
        let buttons = try entry.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, 1)
        XCTAssertTrue(try entry.inspect().findAll(ViewType.TextField.self).isEmpty)
        XCTAssertEqual(try buttons[0].accessibilityLabel().string(), "Search chats")
        try buttons[0].tap()
        XCTAssertEqual(activations, 1)
    }

    @MainActor
    func testEntryWithoutPlaceholderIsLabelledSearch() throws {
        let entry = SearchBarView(text: .constant(""), readOnly: true, onActivate: {})
        XCTAssertEqual(try entry.inspect().find(ViewType.Button.self).accessibilityLabel().string(), FlareStrings().search)
    }

    @MainActor
    func testReadOnlyWithoutHandlerIsDisplayOnly() throws {
        let display = SearchBarView(text: .constant("design"), readOnly: true)
        XCTAssertTrue(try display.inspect().findAll(ViewType.Button.self).isEmpty)
        XCTAssertTrue(try display.inspect().findAll(ViewType.TextField.self).isEmpty)
        XCTAssertEqual(try display.inspect().find(text: "design").string(), "design")
    }

    @MainActor
    func testOnlyTheEditableBarOffersClear() throws {
        let field = SearchBarView(text: .constant("abc"))
        XCTAssertEqual(try field.inspect().findAll(ViewType.TextField.self).count, 1)
        XCTAssertEqual(try field.inspect().findAll(ViewType.Button.self).count, 1, "the clear button")
        let entry = SearchBarView(text: .constant("abc"), readOnly: true, onActivate: {})
        XCTAssertEqual(try entry.inspect().findAll(ViewType.Button.self).count, 1, "the entry itself, no clear button")
    }
}
