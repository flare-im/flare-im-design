import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The composer's tool row and "+" panel as the composer menu drives them: the host picks the toolbar keys
/// (`availableToolIDs`), the built-in items come in one order with one set of icons and the kit's copy, the format
/// key is the kit's own "T", a tile with a name the registry does not know draws the plugin glyph, and the voice
/// tile points back to the mic.
final class ComposerToolsTests: XCTestCase {
    private let s = FlareStrings()
    private let tools = ["emoji", "mention", "voice", "image", "richText", "attachments"]

    private func keyLabel(_ tool: String) -> String {
        switch tool {
        case "emoji": return s.composerEmoji
        case "mention": return s.composerMention
        case "voice": return s.composerVoice
        case "image": return s.composerImage
        case "richText": return s.composerRichText
        default: return s.composerMore
        }
    }

    private func composer(tools: Set<String>?) -> ComposerView {
        ComposerView(onSend: { _ in }, onImage: {}, capabilities: FlareComposerCapabilities(availableToolIDs: tools),
                     onAction: { _ in }, enableVoice: true, onVoiceSend: { _, _ in true })
    }

    @MainActor
    private func keyNames(_ view: ComposerView) throws -> Set<String> {
        Set(try view.inspect().findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() })
    }

    // MARK: Toolbar keys

    func testComposerAndHeaderGlyphsFollowShellMode() {
        var environment = EnvironmentValues()
        for mode in [FlareApplicationResponsiveMode.mobile, .tablet, .desktop, .wideDesktop] {
            environment.flareShellResponsiveMode = mode
            let metrics = environment.flareControlMetrics
            let phone = mode == .mobile
            XCTAssertEqual(metrics.glyph, phone ? 24 : 20, "\(mode) composer and header")
            XCTAssertEqual(metrics.toolbarGlyph, phone ? 24 : 14, "\(mode) batch and format keys")
            XCTAssertEqual(metrics.headerKey, phone ? CGSize(width: 48, height: 48) : CGSize(width: 38, height: 36))
        }
    }

    @MainActor
    func testSixComposerKeysFitTheNarrowestPhone() throws {
        let row = composer(tools: Set(tools).subtracting(["mention"]))
        let keys = try row.inspect().findAll(FlareIconImage.self).filter { try $0.actualView().name != "expand" }
        XCTAssertEqual(try keys.map { try $0.actualView().name }, ["emoji", "mic", "image", "rich-text", "add", "send"])
        let width = 320 - 2 * FlareSizes.spacing2xs
        let toolbar = ComposerInputLayout.phoneFrames(width: width, fieldHeight: 44, expanded: false)[2]
        let sizes = try keys.map { key in
            let frame = try key.fixedFrame()
            return CGSize(width: frame.width, height: frame.height)
        }
        XCTAssertEqual(sizes, Array(repeating: CGSize(width: 44, height: 44), count: 6))
        XCTAssertLessThanOrEqual(sizes.reduce(0) { $0 + $1.width }, toolbar.width)
    }

    @MainActor
    func testDesktopPanelKeysUseMutedGlyphsOnSoftFillWithoutChangingPhoneOrMention() {
        for scheme in [ColorScheme.light, .dark] {
            let colors = FlareColors.of(scheme)
            for icon in ["emoji", "close", "rich-text"] {
                let open = ComposerView.toolColors(icon: icon, active: true, compact: false, colors: colors)
                XCTAssertEqual(open.glyph, colors.textSecondary, icon)
                XCTAssertEqual(open.fill, colors.bgHover, icon)
                let phone = ComposerView.toolColors(icon: icon, active: true, compact: true, colors: colors)
                XCTAssertEqual(phone.glyph, icon == "close" ? colors.textSecondary : colors.primaryText, icon)
                XCTAssertEqual(phone.fill, .clear, icon)
            }
            for icon in ["emoji", "add", "rich-text"] {
                let closed = ComposerView.toolColors(icon: icon, active: false, compact: false, colors: colors)
                XCTAssertEqual(closed.glyph, colors.textSecondary, icon)
                XCTAssertEqual(closed.fill, .clear, icon)
            }
            let mention = ComposerView.toolColors(icon: "mention", active: true, compact: false, colors: colors)
            XCTAssertEqual(mention.glyph, colors.primaryText)
            XCTAssertEqual(mention.fill, .clear)
        }
    }

    func testCapabilitiesOfferEveryToolUntilTheHostNamesTheirOwn() {
        let all = FlareComposerCapabilities()
        XCTAssertNil(all.availableToolIDs)
        for tool in tools { XCTAssertTrue(all.allowsTool(tool), tool) }
        let some = FlareComposerCapabilities(availableToolIDs: ["emoji", "attachments"])
        XCTAssertEqual(tools.filter(some.allowsTool), ["emoji", "attachments"])
        XCTAssertFalse(FlareComposerCapabilities(availableToolIDs: []).allowsTool("emoji"))
    }

    @MainActor
    func testEachToolCanBeHiddenOnItsOwn() throws {
        let everything = try keyNames(composer(tools: nil))
        for tool in tools { XCTAssertTrue(everything.contains(keyLabel(tool)), "\(tool) is offered by default") }
        for tool in tools {
            let names = try keyNames(composer(tools: Set(tools).subtracting([tool])))
            XCTAssertFalse(names.contains(keyLabel(tool)), "\(tool) is hidden")
            for other in tools where other != tool {
                XCTAssertTrue(names.contains(keyLabel(other)), "hiding \(tool) keeps \(other)")
            }
            XCTAssertTrue(names.contains(s.send), "the send key is not a tool")
        }
    }

    @MainActor
    func testAnEmptyToolSetLeavesOnlyTheInputKeys() throws {
        let names = try keyNames(composer(tools: []))
        for tool in tools { XCTAssertFalse(names.contains(keyLabel(tool)), tool) }
        XCTAssertTrue(names.contains(s.send))
        XCTAssertTrue(names.contains(s.composerExpandInput))
    }

    @MainActor
    func testARichComposerWithoutTheRichTextToolHasNoFormatStrip() throws {
        let names = try keyNames(ComposerView(rich: true, onSend: { _ in },
                                              capabilities: FlareComposerCapabilities(availableToolIDs: ["emoji"])))
        XCTAssertFalse(names.contains(s.composerFormatBold), "the format strip follows the rich-text tool")
        XCTAssertTrue(try keyNames(ComposerView(rich: true, onSend: { _ in })).contains(s.composerFormatBold))
    }

    // MARK: The format key

    @MainActor
    func testTheFormatKeyIsTheKitsTNotASystemSymbol() throws {
        let key = try composer(tools: nil).inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.s.composerRichText
        })
        let glyph = try key.labelView().find(StrokeGlyphView.self)
        XCTAssertEqual(try glyph.actualView().path, StrokeGlyphs.paths["rich-text"])
        XCTAssertThrowsError(try key.labelView().find(ViewType.Image.self), "no SF Symbol: textformat reads 格式 in Chinese")
        XCTAssertTrue(flareKitGlyphNames.contains("rich-text"))
        XCTAssertNotEqual(flareIconMap["rich-text"], "textformat")
        XCTAssertNoThrow(try IconView("rich-text").inspect().find(StrokeGlyphView.self))
    }

    /// Lucide `Type` on the 24 grid: the bar spans 4 to 20, the stem 4 to 20, the foot 9 to 15.
    func testTheTFollowsLucideTypeOnThe24Grid() throws {
        let path = try XCTUnwrap(StrokeGlyphs.paths["rich-text"])
        XCTAssertEqual(path.boundingRect, CGRect(x: 4, y: 4, width: 16, height: 16))
        // The stroked outline covers the bar's turned-down ends, the stem and the foot, and nothing beside them.
        let lines = path.strokedPath(StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
        XCTAssertTrue(lines.contains(CGPoint(x: 4, y: 6)), "the bar's left end turns down")
        XCTAssertTrue(lines.contains(CGPoint(x: 20, y: 6)), "the bar's right end turns down")
        XCTAssertTrue(lines.contains(CGPoint(x: 12, y: 12)), "the stem")
        XCTAssertTrue(lines.contains(CGPoint(x: 10, y: 20)), "the foot")
        XCTAssertFalse(lines.contains(CGPoint(x: 6, y: 12)), "the counter beside the stem is empty")
        XCTAssertFalse(lines.contains(CGPoint(x: 4, y: 12)), "the bar's ends stop at 7")
    }

    // MARK: The "+" panel

    func testTheBuiltInItemsComeInOneOrderWithOneSetOfIcons() {
        let defaults = FlareComposerActionPanel.defaultActions
        XCTAssertEqual(defaults.map(\.id), ["image", "camera", "video", "file", "voice", "location", "card"])
        XCTAssertFalse(defaults.map(\.id).contains("poll"), "polls come from a plugin")
        XCTAssertEqual(defaults.map(\.id), FlareComposerActionPanel.defaultActionIDs)
        XCTAssertEqual(defaults.map(\.icon), ["image", "camera", "video", "file", "mic", "location", "card"])
        XCTAssertTrue(defaults.allSatisfy { $0.kind == .feature })
        for icon in defaults.map(\.icon) { XCTAssertNotNil(flareIconMap[icon], "\(icon) is a registry name") }
        XCTAssertEqual(resolveComposerActions(defaults: defaults).map(\.id), defaults.map(\.id))
    }

    func testTheKitSuppliesTheBuiltInLabelsInBothLanguages() {
        let ids = FlareComposerActionPanel.defaultActionIDs
        func labels(_ strings: FlareStrings) -> [String] {
            ids.map { FlareComposerAction(id: $0, icon: "image", kind: .feature).resolvedLabel(strings) }
        }
        XCTAssertEqual(labels(FlareStrings()), ["图片", "拍摄", "视频", "文件", "语音", "位置", "名片"])
        XCTAssertEqual(labels(.english), ["Photo", "Camera", "Video", "File", "Voice", "Location", "Contact card"])
        XCTAssertEqual(FlareComposerActionPanel.actions(for: .english).map(\.label), labels(.english))
        XCTAssertEqual(FlareComposerAction(id: "image", label: "Album", icon: "image").resolvedLabel(s), "Album",
                       "the host's label wins")
        XCTAssertEqual(FlareComposerAction(id: "order", icon: "file").resolvedLabel(s), "order",
                       "an id the kit has no copy for shows itself, never a blank tile")
    }

    func testATileWithAnUnknownIconDrawsThePluginGlyph() {
        func plugin(_ icon: String) -> FlareComposerAction {
            FlareComposerAction(id: "plugin:acme.order", label: "Order", icon: icon, kind: .plugin)
        }
        XCTAssertEqual(plugin("red-packet").resolvedIcon, "red-packet", "a known name is kept")
        XCTAssertEqual(plugin("shopping-cart").resolvedIcon, "plugin")
        XCTAssertEqual(plugin("").resolvedIcon, "plugin", "an old manifest declares no icon")
        XCTAssertEqual(FlareComposerAction(id: "card", icon: "contact", kind: .feature).resolvedIcon, "plugin",
                       "a built-in item with a name the registry lacks falls back too, never to the question mark")
        XCTAssertEqual(FlareComposerAction(id: "x", label: "X", icon: "shopping-cart").resolvedIcon, "plugin")
        for action in FlareComposerActionPanel.defaultActions {
            XCTAssertEqual(action.resolvedIcon, action.icon, "\(action.id) keeps its registry name")
        }
        XCTAssertNotNil(flareIconMap["plugin"], "plugin is a registry name")
        XCTAssertNotEqual(flareIconSymbol("plugin"), "questionmark")
    }

    /// The voice tile is the composer's own: it shows the hint at the microphone, and the
    /// host gets the recording through `onVoiceSend`. Without a recorder, and for every other tile, the host decides.
    func testTheVoiceTilePointsBackToTheMicrophone() {
        let voice = FlareComposerAction(id: "voice", icon: "mic", kind: .feature)
        XCTAssertTrue(ComposerView.panelTileShowsVoiceHint(voice, offersVoice: true))
        XCTAssertFalse(
            ComposerView.panelTileShowsVoiceHint(voice, offersVoice: false), "no recorder: the host handles it")
        for id in ["image", "camera", "video", "file", "location", "card", "poll", "plugin:plugin.redpacket.send"] {
            XCTAssertFalse(
                ComposerView.panelTileShowsVoiceHint(FlareComposerAction(id: id, icon: "image"), offersVoice: true), id)
        }
    }

    @MainActor
    func testAStandalonePanelHandsEveryTileToTheHost() throws {
        var picked: [String] = []
        let panel = FlareComposerActionPanel(onAction: { picked.append($0.id) })
        try panel.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.composerVoice }).tap()
        XCTAssertEqual(picked, ["voice"], "outside the composer there is no recorder to open")
    }

    @MainActor
    func testThePanelDrawsResolvedLabelsAndIcons() throws {
        let panel = FlareComposerActionPanel(actions: [
            FlareComposerAction(id: "video", icon: "video", kind: .feature),
            FlareComposerAction(id: "plugin:acme.order", label: "Order", icon: "shopping-cart", kind: .plugin),
        ])
        let names = Set(try panel.inspect().findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() })
        XCTAssertEqual(names, [s.actionVideo, "Order"], "a built-in tile without a label takes the kit's copy")
        let symbols = try panel.inspect().findAll(ViewType.Image.self).compactMap { try? $0.actualImage().name() }
        XCTAssertTrue(symbols.contains(flareIconSymbol("plugin")), "the plugin tile draws the plugin glyph")
        XCTAssertFalse(symbols.contains("questionmark"))
    }
}
