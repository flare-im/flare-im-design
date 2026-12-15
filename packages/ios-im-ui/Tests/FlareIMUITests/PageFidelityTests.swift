import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class PageFidelityTests: XCTestCase {
    @MainActor
    private func size(_ view: some View, mode: FlareApplicationResponsiveMode) -> CGSize {
        let root = view.environment(\.flareShellResponsiveMode, mode).dynamicTypeSize(.large)
        let proposed = CGSize(width: mode == .mobile ? 390 : 320, height: 1_000)
        #if canImport(AppKit)
        return NSHostingController(rootView: root).sizeThatFits(in: proposed)
        #else
        return UIHostingController(rootView: root).sizeThatFits(in: proposed)
        #endif
    }

    @MainActor
    func testPinBarAndPaneHairlinesUseThePrimaryBorder() throws {
        let pin = PinnedMessageBarView(items: [.init(id: "p", summary: "Pinned")])
        let line = try pin.inspect().find(FlareHairline.self)
        XCTAssertEqual(try line.actualView().axis, .horizontal)
        XCTAssertEqual(try line.color().fixedHeight(), 1)
        XCTAssertEqual(try line.color().value(), FlareColors.of(.light).borderPrimary)
        let vertical = try FlareHairline(.vertical).inspect().color()
        XCTAssertEqual(try vertical.fixedWidth(), 1)
        XCTAssertEqual(try vertical.value(), FlareColors.of(.light).borderPrimary)
        XCTAssertThrowsError(try PinnedMessageBarView(items: []).inspect().find(FlareHairline.self))
    }

    @MainActor
    func testSyncStatusHasTheFourteenPointRingAndText() throws {
        let label = FlareAppStrings.zhCN.shellSyncing
        let status = try ConversationSyncStatus(label).inspect()
        let ring = try status.find(FlareSyncRing.self).actualView()
        XCTAssertEqual(ring.size, 14)
        XCTAssertEqual(try status.find(text: label).attributes().foregroundColor(), FlareColors.of(.light).textSecondary)
    }

    @MainActor
    func testHeaderTargetsAndReconnectStripFollowShellWidth() {
        for mode in [FlareApplicationResponsiveMode.mobile, .desktop] {
            let phone = mode == .mobile
            let expected = phone ? CGSize(width: 48, height: 48) : CGSize(width: 38, height: 36)
            let add = IconButtonView(icon: "person-add", accessibilityLabel: "添加好友") {}
            XCTAssertEqual(size(add.environment(\.flareHeaderIcons, true), mode: mode), expected)
            XCTAssertEqual(size(FlareHeaderIconLabel("more"), mode: mode), expected)
            let filter = ConversationScopeButton(selection: .all, onSelect: { _ in })
            XCTAssertEqual(size(filter.environment(\.flareHeaderIcons, true), mode: mode), expected)
            XCTAssertEqual(size(filter, mode: mode), phone ? CGSize(width: 44, height: 44) : expected)
            XCTAssertEqual(size(FlareNewActionIcon(), mode: mode).height, phone ? 48 : 44)
            XCTAssertEqual(size(ScreenHeaderView(title: "通讯录", actions: { add }), mode: mode).height, phone ? 56 : 60)
            let strip = StatusBannerView(text: "离线中", tone: .neutral, actionText: "重连", onAction: {}, strip: true)
            XCTAssertEqual(size(strip, mode: mode).height, phone ? 62 : 54)
            let post = ButtonView(label: "发表", icon: "compose", appearance: .text) {}
            let postSize = size(post.environment(\.flareHeaderIcons, true), mode: mode)
            XCTAssertEqual(postSize.width, phone ? 76 : 50, accuracy: 1)
            XCTAssertEqual(postSize.height, expected.height)
        }
    }

    @MainActor
    func testEmptyActionsHaveTheirOwnMinimumWidthAndNavigationKeepsItsHeight() throws {
        for label in ["添加好友", "重试"] {
            let placeholder = EmptyStateView(title: "消息", actionText: label, tone: .brand, onAction: {})
            let button = try placeholder.inspect().find(ButtonView.self).actualView()
            XCTAssertEqual(size(button, mode: .mobile), CGSize(width: 120, height: 44))
            XCTAssertEqual(try button.inspect().find(text: label).attributes().font().size(), 16)
        }
        XCTAssertLessThan(size(ButtonView(label: "短", size: .lg) {}, mode: .mobile).width, 120)
        let nav = AdaptiveNavigationView(groups: [.init(id: "main", items: [
            .init(id: "chats", label: "消息", icon: "chats"), .init(id: "me", label: "我", icon: "person")
        ])], activeID: "me", responsiveMode: .mobile, onNavigate: { _ in })
        XCTAssertEqual(size(nav, mode: .mobile).height, 59.8, accuracy: 0.5)
    }

    func testControlSizesAndComposerTokens() {
        XCTAssertEqual(FlareControlSize.lg.height, 44)
        XCTAssertEqual(FlareControlSize.md.height, 36)
        XCTAssertEqual(FlareSizes.radiusSheet, 22)
        XCTAssertEqual(FlareSizes.componentEmojiPanelHeight, 372)
        XCTAssertEqual(FlareOpacity.sendDisabled, 0.38)
    }

    func testIconTilesUseTheSharedPalettesAndSizes() {
        XCTAssertEqual([FlareTileSize.row.side, FlareTileSize.quick.side, FlareTileSize.action.side], [35, 46, 44])
        for (icon, expected) in [("wallet", FlareTileTone.green), ("person-add", .blue), ("tags", .amber),
                                 ("check", .blue), ("task", .blue), ("list-checks", .blue),
                                 ("calendar-check", .orange), ("gift", .red), ("plugin", .violet)] {
            XCTAssertEqual(FlareTileTone.forIcon(icon), expected)
        }
        for scheme in [ColorScheme.light, .dark] {
            let colors = FlareColors.of(scheme, brand: .violet)
            let palette = FlareTileTone.blue.palette(colors)
            XCTAssertEqual(palette.background, colors.tileBlueBackground)
            XCTAssertEqual(palette.foreground, colors.tileBlueForeground)
        }
    }

    @MainActor
    func testSettingsBandsHintsAndTileAreIndependent() throws {
        let view = SettingsListView(sections: [
            .init(items: [.init(key: "s", label: "Service", icon: "wallet", detail: "Info", sub: "Hint", tile: .green)]),
            .init(title: "Preferences", items: [.init(key: "p", label: "Privacy", icon: "lock")], separated: false),
            .init(items: [.init(key: "exit", label: "Logout", kind: .action, danger: true)])
        ])
        let tree = try view.inspect()
        XCTAssertEqual(tree.findAll(FlareSectionBand.self).count, 1)
        XCTAssertEqual(tree.findAll(FlareIconTile.self).count, 1)
        XCTAssertNoThrow(try tree.find(text: "Hint"))
        XCTAssertNoThrow(try tree.find(text: "Info"))
        XCTAssertEqual(try tree.find(text: "Service").attributes().font().size(), 16)
        XCTAssertEqual(try tree.find(text: "Preferences").attributes().font().size(), 13)
        XCTAssertTrue(tree.findAll(ViewType.Divider.self).isEmpty)
    }

    @MainActor
    func testProfileOverviewShowsPublicHandleAndOpensTheSameEditor() throws {
        var edits = 0
        let profile = ProfileOverviewView(user: .init(id: "private", name: "Ada", signature: "Hello", flareId: "ada")) {
            edits += 1
        }
        let tree = try profile.inspect()
        XCTAssertNoThrow(try tree.find(text: "Flare ID · ada"))
        XCTAssertNoThrow(try tree.find(text: "Hello"))
        XCTAssertThrowsError(try tree.find(text: "private"))
        let avatar = try tree.find(AvatarView.self).actualView()
        XCTAssertEqual(try avatar.inspect().zStack().fixedFrame().width, 112)
        try tree.find(button: FlareAppStrings.zhCN.meEditProfile).tap()
        try tree.find(button: FlareAppStrings.zhCN.profileBio).tap()
        XCTAssertEqual(edits, 2)
    }

    @MainActor
    func testContactHintsAvoidRepeatedRemarksAndGroupsOpenWithoutFriendMatches() throws {
        XCTAssertEqual(ContactItemView.hint(.init(id: "1", name: "Ada", remark: " Ada ", tags: ["Work"])), "Work")
        XCTAssertEqual(ContactItemView.hint(.init(id: "1", name: "Ada", remark: "Lin", tags: ["Work"])), "Work")
        XCTAssertNil(ContactItemView.hint(.init(id: "1", name: "Ada", signature: "Hello")))
        var selected: String?
        let list = ContactListView(items: [], matchingGroups: [.init(id: "g", name: "Project")],
                                   onSelectGroup: { selected = $0.id })
        try list.inspect().find(button: "Project").tap()
        XCTAssertEqual(selected, "g")
    }

    @MainActor
    func testChatDetailsKeepHistoryAfterAnnouncementAndExposeSettingsWithoutCards() throws {
        let group = FlareGroupDetailModel(groupId: "g", name: "Project", memberCount: 0, members: [], ownerId: "u")
        var searched = false
        let detail = FlareGroupDetail(model: group, onSearch: { searched = true })
        XCTAssertNil(detail.infoSection(group).title)
        XCTAssertEqual(detail.infoSection(group).items.map(\.key), ["announcement", "search"])
        XCTAssertEqual(detail.settingsSections(group)[0].items.map(\.icon), ["edit", "mute", "pin"])
        try detail.inspect().find(button: FlareAppStrings.zhCN.chatSearchHistory).tap()
        XCTAssertTrue(searched)
        let directory = FlareGroupDetail(model: group)
        XCTAssertEqual(directory.infoSection(group).items.map(\.key), ["announcement"])
    }
}
