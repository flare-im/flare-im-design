import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The semantic icon registry (one name set on every platform) and the header action aliases.
final class IconRegistryTests: XCTestCase {
    private let added = [
        "recall", "unpin", "merge-forward", "multi-select", "quote", "reaction", "translate", "mention",
        "read", "mark", "rich-text", "attachment", "mark-unread", "archive", "unarchive", "clear-history",
        "mic-off", "camera-off", "speaker", "speaker-off", "end-call", "switch-camera", "screen-share",
        "play", "pause", "expand", "collapse", "zoom-in", "zoom-out", "rotate", "group", "admin",
        "remove-member", "transfer-owner", "silence", "report", "chevron-up", "chevron-left", "keyboard",
        "mini-app",
    ]

    func testTheRegistryHas135NamesAndEveryNameResolves() {
        XCTAssertEqual(flareIconNames.count, 135)
        XCTAssertEqual(flareIconNames.dropLast(21).suffix(6), ["locate", "wallet", "scan", "flashlight", "chart", "gift"])
        let additions = [
            "images", "key", "sliders", "help", "tags", "compose", "cloud-off",
            "message-circle-plus", "globe", "flag", "user-round", "smile", "list-filter", "pencil-line",
            "layers", "list-tree", "calendar-check", "circle", "sun", "receipt", "waveform",
        ]
        XCTAssertEqual(Array(flareIconNames.suffix(additions.count)), additions)
        XCTAssertEqual(additions.compactMap { flareIconMap[$0] }, [
            "photo.on.rectangle", "key", "slider.horizontal.3", "questionmark.circle", "tag",
            "square.and.pencil", "icloud.slash", "plus.bubble", "globe", "flag", "person",
            "face.smiling", "line.3.horizontal.decrease", "pencil.line",
            "square.3.layers.3d", "list.bullet.indent", "calendar.badge.checkmark", "circle", "sun.max", "receipt", "waveform",
        ])
        XCTAssertEqual(flareIconMap["flag"], flareIconMap["report"])
        XCTAssertNotEqual(flareIconMap["mark"], flareIconMap["report"])
        XCTAssertNotEqual(flareIconMap["mark"], flareIconMap["pin-self"])
        XCTAssertEqual(flareIconMap["chart"], "chart.bar")
        XCTAssertEqual(flareIconMap["gift"], "gift")
        XCTAssertEqual(Set(flareIconNames).count, flareIconNames.count, "names are unique")
        XCTAssertEqual(Set(flareIconMap.keys), Set(flareIconNames), "every name has exactly one symbol")
        XCTAssertEqual(added.count, 40)
        for name in added { XCTAssertTrue(flareIconNames.contains(name), "\(name) is in the registry") }
        for name in ["heart-filled", "bookmark"] {
            XCTAssertFalse(flareIconNames.contains(name), "\(name) was removed")
            XCTAssertNil(flareIconMap[name])
        }
    }

    func testRemappedNamesDrawTheSharedConcept() {
        XCTAssertEqual(flareIconMap["error"], "exclamationmark.circle", "an x-circle reads as cancel")
        XCTAssertEqual(flareIconMap["location"], "mappin.and.ellipse", "a map pin, not the current-position arrow")
        XCTAssertEqual(flareIconMap["devices"], "laptopcomputer.and.iphone", "more than one device")
        XCTAssertEqual(flareIconMap["poll"], "chart.bar")
        XCTAssertEqual(flareIconMap["language"], "globe")
    }

    func testReportHistoryFollowsTheFlagActionAndDrawsAnOctagon() throws {
        let index = try XCTUnwrap(flareIconNames.firstIndex(of: "report"))
        XCTAssertEqual(flareIconNames.dropFirst(index).prefix(2), ["report", "reports"])
        XCTAssertEqual(try IconView("report").inspect().image().actualImage().name(), "flag")
        XCTAssertEqual(try IconView("reports").inspect().image().actualImage().name(), "exclamationmark.octagon")
    }

    @MainActor
    func testShareDrawsThreeOutlinedNodesAndTwoLinks() throws {
        XCTAssertTrue(flareKitGlyphNames.contains("share"))
        let icon = try IconView("share", size: 24).inspect().find(FlareIconImage.self).shape()
        let path = try icon.path(in: CGRect(x: 0, y: 0, width: 24, height: 24))
        for center in [CGPoint(x: 6, y: 12), CGPoint(x: 18, y: 5), CGPoint(x: 18, y: 19)] {
            XCTAssertFalse(path.contains(center))
            XCTAssertTrue(path.contains(CGPoint(x: center.x + 2, y: center.y)))
        }
        XCTAssertTrue(path.contains(CGPoint(x: 12, y: 8.5)))
        XCTAssertTrue(path.contains(CGPoint(x: 12, y: 15.5)))
        XCTAssertFalse(path.contains(CGPoint(x: 18, y: 12)))
    }

    @MainActor
    func testSendPlanePointsHorizontallyAlongTheReadingDirection() throws {
        let composer = try FlareComposerSendButton(active: true).inspect().find(FlareIconImage.self).actualView()
        let recording = try VoiceRecordingBarView(durationLabel: "1").inspect().find(FlareIconImage.self).actualView()
        XCTAssertEqual([composer.name, recording.name], ["send", "send"])
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let plane = IconView("send", size: 60).frame(width: 120, height: 120)
                .environment(\.layoutDirection, direction)
            let image = try XCTUnwrap(ImageRenderer(content: plane).cgImage)
            let mask = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
                                               bitsPerComponent: 8, bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
                                               bitmapInfo: CGImageAlphaInfo.none.rawValue))
            mask.setFillColor(gray: 1, alpha: 1)
            mask.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
            mask.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let bytes = try XCTUnwrap(mask.data).assumingMemoryBound(to: UInt8.self)
            let ink = (0..<image.width).map { x in
                (0..<image.height).filter { bytes[$0 * image.width + x] < 200 }
            }.filter { !$0.isEmpty }
            let tip = try XCTUnwrap(direction == .leftToRight ? ink.last : ink.first)
            let tail = direction == .leftToRight ? ink.prefix(6) : ink.suffix(6)
            let tailRows = tail.flatMap { $0 }
            let center = try XCTUnwrap(tip.first) + XCTUnwrap(tip.last)
            XCTAssertEqual(center / 2, image.height / 2, accuracy: 4)
            XCTAssertGreaterThan(try XCTUnwrap(tailRows.max()) - XCTUnwrap(tailRows.min()), 40)
        }
    }

    /// The glyphs chosen for concepts SF Symbols has no symbol for at the iOS 16 floor.
    func testSubstitutedConceptsUseSymbolsAvailableAtTheFloor() {
        XCTAssertEqual(flareIconMap["translate"], "character.bubble", "`translate` needs iOS 17.4")
        XCTAssertEqual(flareIconMap["read"], "envelope.open", "no double check in SF Symbols")
        XCTAssertEqual(flareIconMap["silence"], "waveform.slash", "no slashed speech bubble in SF Symbols")
        XCTAssertNotEqual(flareIconMap["silence"], flareIconMap["speaker-off"])
        XCTAssertNotEqual(flareIconMap["silence"], flareIconMap["mic-off"])
        XCTAssertEqual(flareIconMap["screen-share"], "rectangle.on.rectangle")
        XCTAssertNotEqual(flareIconMap["end-call"], flareIconMap["phone"], "hang up is its own glyph")
        XCTAssertNotEqual(flareIconMap["unpin"], flareIconMap["pin"])
        XCTAssertNotEqual(flareIconMap["remove-member"], flareIconMap["logout"])
        XCTAssertNotEqual(flareIconMap["transfer-owner"], flareIconMap["star"])
        XCTAssertNotEqual(flareIconMap["clear-history"], flareIconMap["delete"])
    }

    /// Concepts that were drawn under a name meaning something else, and now have their own.
    func testConceptsDrawnUnderAnotherNameGotTheirOwn() throws {
        let expected = ["pin-self": "bookmark", "diagnostics": "ladybug", "card": "person.crop.rectangle",
                        "id": "number", "join-request": "tray.and.arrow.down", "storage": "internaldrive"]
        let start = try XCTUnwrap(flareIconNames.firstIndex(of: "pin-self"))
        XCTAssertEqual(Array(flareIconNames.dropFirst(start).prefix(6)),
                       ["pin-self", "diagnostics", "card", "id", "join-request", "storage"])
        for (name, symbol) in expected { XCTAssertEqual(flareIconMap[name], symbol, name) }
        for (name, before) in [("pin-self", "pin"), ("card", "person"), ("id", "info"), ("id", "tag"),
                               ("join-request", "person-add"), ("join-request", "notification"),
                               ("storage", "folder"), ("diagnostics", "info")] {
            XCTAssertNotEqual(flareIconMap[name], flareIconMap[before], "\(name) no longer draws \(before)")
        }
    }

    /// Every name has a symbol at the deployment floor, including names with newer preferred symbols.
    func testEverySymbolIsInTheCatalogueAtTheDeploymentFloor() throws {
        let path = "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/name_availability.plist"
        try XCTSkipUnless(FileManager.default.fileExists(atPath: path), "no SF Symbols catalogue on this host")
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let symbols = try XCTUnwrap(plist["symbols"] as? [String: String])
        let releases = try XCTUnwrap(plist["year_to_release"] as? [String: [String: String]])
        func iOSVersion(_ year: String) -> [Int] { (releases[year]?["iOS"] ?? "99").split(separator: ".").compactMap { Int($0) } }
        let firstUse = ["calendar-check": [17, 0], "wallet": [18, 0], "receipt": [18, 2]]
        XCTAssertEqual(Set(flareIconFloorSymbols.keys), Set(firstUse.keys))
        for (name, symbol) in flareIconMap {
            let year = try XCTUnwrap(symbols[symbol], "\(name): \(symbol) is not an SF Symbol")
            if let floor = flareIconFloorSymbols[name] {
                // A newer symbol has a floor symbol that every supported system has.
                let floorYear = try XCTUnwrap(symbols[floor], "\(name): \(floor) is not an SF Symbol")
                XCTAssertTrue(iOSVersion(floorYear).lexicographicallyPrecedes([16, 1]), "\(name): \(floor) needs iOS \(iOSVersion(floorYear))")
                let version = try XCTUnwrap(firstUse[name])
                XCTAssertFalse(version.lexicographicallyPrecedes(iOSVersion(year)), "\(name): \(symbol) needs iOS \(iOSVersion(year))")
                continue
            }
            XCTAssertTrue(iOSVersion(year).lexicographicallyPrecedes([16, 1]), "\(name): \(symbol) needs iOS \(iOSVersion(year))")
        }
        XCTAssertEqual(Set(flareIconFloorSymbols.keys).subtracting(flareIconMap.keys), [], "a floor symbol for a registry name")
        XCTAssertEqual(flareIconMap["wallet"], "wallet.bifold")
    }

    func testNativeSymbolsUseTheFallbackUntilTheirFirstRelease() {
        if #available(iOS 17.0, macOS 14.0, *) {
            XCTAssertEqual(flareIconSymbol("calendar-check"), "calendar.badge.checkmark")
        } else {
            XCTAssertEqual(flareIconSymbol("calendar-check"), "calendar")
        }
        if #available(iOS 18.0, macOS 15.0, *) {
            XCTAssertEqual(flareIconSymbol("wallet"), "wallet.bifold")
        } else {
            XCTAssertEqual(flareIconSymbol("wallet"), "creditcard")
        }
        if #available(iOS 18.2, macOS 15.2, *) {
            XCTAssertEqual(flareIconSymbol("receipt"), "receipt")
        } else {
            XCTAssertEqual(flareIconSymbol("receipt"), "doc.text")
        }
    }

    func testIconViewDrawsTheRegistrySymbolAndHidesDecorativeIcons() throws {
        let image = try IconView("end-call").inspect().image()
        XCTAssertEqual(try image.actualImage().name(), "phone.down")
        XCTAssertTrue(try image.accessibilityHidden())
        XCTAssertEqual(try IconView("no-such-icon").inspect().image().actualImage().name(), flareIconMap["plugin"])
        XCTAssertThrowsError(try IconView("").inspect().image(), "an empty name draws nothing")
    }

    // MARK: Header action aliases

    func testAHeaderActionWithoutAnIconDrawsItsAliasNeverMore() {
        func iconName(_ id: String, icon: String? = nil) -> String {
            ConversationHeaderView.iconName(ConversationHeaderAction(id: id, label: id, icon: icon))
        }
        XCTAssertEqual(iconName("audioCall"), "phone")
        XCTAssertEqual(iconName("videoCall"), "video")
        XCTAssertEqual(iconName("addMember"), "person-add")
        XCTAssertEqual(iconName("details"), "info")
        XCTAssertEqual(iconName("search"), "search", "an id that is a kit name draws that name")
        XCTAssertEqual(iconName("videoCall", icon: "share"), "share", "an explicit icon wins")
        XCTAssertEqual(iconName("export"), "plugin", "an unknown id draws the plugin glyph")
        for id in ["audioCall", "videoCall", "addMember", "details", "export"] {
            XCTAssertNotEqual(iconName(id), "more", "\(id) never draws more")
        }
    }

    func testHeaderMenuItemsResolveTheSameAliases() {
        func item(_ id: String, icon: String? = nil) -> FlareActionItem {
            ConversationHeaderView.menuItem(ConversationHeaderAction(id: id, label: id, icon: icon, placement: .overflow),
                                            kind: .direct, strings: FlareStrings())
        }
        XCTAssertEqual(item("details").icon, "details")
        XCTAssertEqual(ActionMenuRules.icon(item("details")), "info")
        XCTAssertEqual(ActionMenuRules.icon(item("videoCall")), "video")
        XCTAssertNil(item("export").icon, "an id that names no icon leaves the row text-only")
        XCTAssertNil(ActionMenuRules.icon(item("export")))
        XCTAssertEqual(ActionMenuRules.icon(item("export", icon: "download")), "download")
    }

    @MainActor
    func testThePrimaryButtonOfAnIconlessCallActionDrawsThePhoneInA44ptTarget() throws {
        let header = ConversationHeaderView(
            identity: ConversationIdentity(id: "c1", title: "Ada"),
            configuration: ConversationHeaderConfiguration(replaceDefaults: true),
            actions: [ConversationHeaderAction(id: "audioCall", label: "Start audio call")],
            onAction: { _ in })
        // The kit's default English label is shown in the strings table's words.
        let button = try header.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == FlareStrings().conversationHeaderAudioCall
        })
        XCTAssertEqual(try button.labelView().find(StrokeGlyphView.self).actualView().path, StrokeGlyphs.paths["phone"])
        // The target is the label's own frame; a frame set on a borderless button from outside is not hit.
        XCTAssertGreaterThanOrEqual(try button.labelView().flexFrame().minWidth, FlareSizes.touchTargetMin)
        XCTAssertGreaterThanOrEqual(try button.labelView().flexFrame().minHeight, FlareSizes.touchTargetMin)
    }

    // MARK: Shared contract tables

    func testContractTablesUseRegistryNames() {
        XCTAssertEqual(FlareMemberRoleAction.allCases.map { MemberRoleSheetView.symbol(for: $0) },
                       FlareMemberRoleAction.allCases.map { action -> String? in
                           switch action {
                           case .promote, .demote: return flareIconMap["admin"]
                           case .mute, .unmute: return flareIconMap["silence"]
                           case .transferOwner: return flareIconMap["transfer-owner"]
                           case .remove: return flareIconMap["remove-member"]
                           }
                       }.compactMap { $0 })
        XCTAssertEqual(GroupPermissionMatrixView.symbol(for: .muteAll), flareIconMap["silence"])
        let actions = messageMenuActions(FlareMessageActionAvailability(canCopy: true, canDelete: true, canRecall: true,
                                                                        canUnpin: true, canMultiSelect: true, canSave: true),
                                         strings: FlareStrings())
        let symbols = Dictionary(uniqueKeysWithValues: actions.map { ($0.id, flareIconSymbol($0.icon)) })
        XCTAssertEqual(symbols["recall"], flareIconMap["recall"])
        XCTAssertEqual(symbols["unpin"], flareIconMap["unpin"])
        XCTAssertEqual(symbols["multiSelect"], flareIconMap["multi-select"])
        XCTAssertEqual(symbols["mark"], flareIconMap["mark"])
        XCTAssertEqual(symbols["save"], flareIconMap["download"])
    }

    /// `red-packet` follows the concept names and the kit draws it: SF Symbols has no red packet. A raw symbol of
    /// the name falls back to the envelope.
    @MainActor
    func testRedPacketIsTheKitsOwnGlyph() throws {
        let start = try XCTUnwrap(flareIconNames.firstIndex(of: "red-packet"))
        XCTAssertEqual(Array(flareIconNames.dropFirst(start).prefix(4)), ["red-packet", "plugin", "locate", "wallet"])
        XCTAssertEqual(flareIconMap["red-packet"], "envelope")
        XCTAssertTrue(flareKitGlyphNames.contains("red-packet"))
        XCTAssertNoThrow(try IconView("red-packet").inspect().find(FlareRedPacketIcon.self))
        XCTAssertThrowsError(try IconView("star").inspect().find(FlareRedPacketIcon.self))
        XCTAssertNoThrow(try ButtonView(label: "Packet", icon: "red-packet", action: {}).inspect().find(FlareRedPacketIcon.self))
        XCTAssertNoThrow(try IconButtonView(icon: "red-packet", accessibilityLabel: "Packet", action: {}).inspect()
            .find(FlareRedPacketIcon.self))
    }

    /// `mark` draws the bookmark with a plus, as Flutter's `bookmark_add` does; SF Symbols has no such symbol.
    @MainActor
    func testMarkIsTheKitsBookmarkWithAPlus() throws {
        XCTAssertTrue(flareKitGlyphNames.contains("mark"))
        XCTAssertNoThrow(try IconView("mark").inspect().find(FlareBookmarkAddIcon.self))
        XCTAssertThrowsError(try IconView("pin-self").inspect().find(FlareBookmarkAddIcon.self))
    }

    /// `plugin` is the generic plugin glyph, a single-colour puzzle piece, which a plugin's "+" tile draws when its
    /// icon is not a registry name.
    func testPluginIsAPuzzlePiece() throws {
        let start = try XCTUnwrap(flareIconNames.firstIndex(of: "plugin"))
        XCTAssertEqual(Array(flareIconNames.dropFirst(start).prefix(2)), ["plugin", "locate"])
        XCTAssertEqual(flareIconMap["plugin"], "puzzlepiece.extension")
        XCTAssertFalse(flareKitGlyphNames.contains("plugin"), "SF Symbols has the concept")
        XCTAssertEqual(try IconView("plugin").inspect().image().actualImage().name(), "puzzlepiece.extension")
    }

    /// `locate` is the location picker's "use current location" key, a crosshair unlike the `location` pin; only
    /// `wallet` follows it, before scanning controls.
    func testLocatePrecedesWalletAndUsesACrosshair() throws {
        let start = try XCTUnwrap(flareIconNames.firstIndex(of: "locate"))
        XCTAssertEqual(Array(flareIconNames.dropFirst(start).prefix(2)), ["locate", "wallet"])
        XCTAssertEqual(flareIconMap["locate"], "scope")
        XCTAssertNotEqual(flareIconMap["locate"], flareIconMap["location"])
        XCTAssertEqual(try IconView("locate").inspect().image().actualImage().name(), "scope")
    }
}
