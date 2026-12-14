import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MePageVectorsTests: XCTestCase {
    private func table() throws -> PluginJSONValue { try SpecVectors.table("me-page-vectors.json") }

    private func map(_ json: PluginJSONValue?) -> [String: String] {
        (json?.objectValue ?? [:]).compactMapValues(\.stringValue)
    }

    private func row(_ item: FlareSettingsItem) -> PluginJSONValue {
        XCTAssertEqual(item.kind, .navigation, item.key)
        var fields: [String: PluginJSONValue] = ["key": .string(item.key), "label": .string(item.label)]
        fields["icon"] = item.icon.map(PluginJSONValue.string)
        fields["detail"] = item.detail.map(PluginJSONValue.string)
        fields["tag"] = item.tag.map(PluginJSONValue.string)
        return .object(fields)
    }

    func testEveryCaseMapsTheSdkMenuAsTheTableSays() throws {
        let cases = try XCTUnwrap(try table()["cases"]?.arrayValue)
        XCTAssertGreaterThanOrEqual(cases.count, 8, "the shared table lost cases")
        for vector in cases {
            let id = try XCTUnwrap(vector["id"]?.stringValue)
            let english = try XCTUnwrap(vector["locale"]?.stringValue, id) == "en"
            let data = try JSONEncoder().encode(XCTUnwrap(vector["menu"], id))
            let menu = try JSONDecoder().decode(FlareMeMenu.self, from: data)
            let page = flareMePage(menu, labels: map(vector["labels"]), summaries: map(vector["summaries"]),
                                   strings: english ? .english : FlareStrings(), appStrings: .forEnglish(english))
            let services: PluginJSONValue = page.services.map { section -> PluginJSONValue in
                ["heading": .bool(section.heading), "all": .bool(section.all), "items": .array(section.items.map(row))]
            } ?? .null
            let actual: PluginJSONValue = [
                "services": services,
                "records": .array(page.records.map(row)),
                "settings": page.settings.map(row) ?? .null
            ]
            XCTAssertEqual(actual, try XCTUnwrap(vector["expect"], id), id)
        }
    }

    func testTheKitCopyIsTheSharedCopy() throws {
        let copy = try XCTUnwrap(try table()["copy"])
        for language in ["zh", "en"] {
            let s = language == "en" ? FlareStrings.english : FlareStrings()
            let app = FlareAppStrings.forEnglish(language == "en")
            let facts = try XCTUnwrap(copy[language], language)
            XCTAssertEqual(app.meMyMoments, facts["moments"]?.stringValue, language)
            XCTAssertEqual(s.meMenuReports, facts["reports"]?.stringValue, language)
            XCTAssertEqual(s.meMenuInvite, facts["invite"]?.stringValue, language)
            XCTAssertEqual(s.meMenuSettings, facts["settings"]?.stringValue, language)
            XCTAssertEqual(s.meMenuPluginFallback, facts["pluginFallback"]?.stringValue, language)
            XCTAssertEqual(s.pluginUpgradeBadge, facts["upgrade"]?.stringValue, language)
            XCTAssertEqual(app.meServicesHeading, facts["servicesHeading"]?.stringValue, language)
            XCTAssertEqual(app.meAllServices, facts["allServices"]?.stringValue, language)
        }
    }

    func testTheDirectorySearchesAllServicesByNameInSdkOrder() {
        let page = flareMePage(FlareMeMenu(items: [
            .init(kind: .plugin, id: "pay", title: " Pay ", order: 80),
            .init(kind: .builtin, id: "moments"),
            .init(kind: .plugin, id: "a", title: "Schedule"),
            .init(kind: .plugin, id: "b", title: "Vote"),
            .init(kind: .plugin, id: "c", title: "Prepaid", upgrade: .init()),
            .init(kind: .plugin, id: "d", title: "Tasks")
        ]), summaries: ["c": "hidden"], strings: .english, appStrings: .enUS)
        XCTAssertEqual(page.services?.items.map(\.key), ["pay", "a", "b", "c"])
        XCTAssertEqual(page.allServices.map(\.key), ["pay", "a", "b", "c", "d"])
        XCTAssertEqual(page.services(matching: " \n").map(\.key), page.allServices.map(\.key))
        let matches = page.services(matching: " pA\n")
        XCTAssertEqual(matches.map(\.label), ["Pay", "Prepaid"])
        XCTAssertEqual(matches.last?.tag, FlareStrings.english.pluginUpgradeBadge)
        XCTAssertNil(matches.last?.detail)
        XCTAssertTrue(page.services(matching: "hidden").isEmpty)
        XCTAssertTrue(page.services(matching: "moments").isEmpty)
    }

    func testPinsUseHostOrderWhileOnlyVisibleRowsAreSearchable() throws {
        let menu = FlareMeMenu(items: [
            .init(kind: .plugin, id: "a", title: "Pay", upgrade: .init()),
            .init(kind: .plugin, id: "b", title: "Notes"),
            .init(kind: .plugin, id: "c", title: "Vote"),
            .init(kind: .plugin, id: "d", title: "Schedule"),
            .init(kind: .plugin, id: "new", title: "Music"),
            .init(kind: .plugin, id: "stale", title: "Book")
        ])
        let layout = FlareServiceLayout(pinnedIds: ["c", "gone", "b", "a", "c"],
                                        visibleIds: ["a", "new", "c", "gone"],
                                        groups: ["b": .collaboration, "c": .activity], hiddenIds: ["d", "b"])
        let page = flareMePage(menu, layout: layout)
        let services = try XCTUnwrap(page.services)
        XCTAssertEqual(services.items.map(\.key), ["c", "a"])
        XCTAssertEqual(services.items.last?.tag, FlareStrings().pluginUpgradeBadge)
        XCTAssertEqual(page.allServices.map(\.key), ["a", "new", "c"])
        XCTAssertEqual(services.hidden.map(\.key), ["d", "b"])
        XCTAssertEqual(services.group(for: services.hidden[1]), .collaboration)
        XCTAssertEqual(services.group(for: services.catalog[1]), .other)
        XCTAssertTrue(page.services(matching: "Notes").isEmpty)
        XCTAssertEqual(page.services(matching: "o").map(\.key), ["c"])
        XCTAssertTrue(services.heading)
        XCTAssertTrue(services.all)
    }

    func testNoPinsDoesNotRestoreDefaultsAndAllHiddenKeepsManagement() throws {
        let menu = FlareMeMenu(items: [.init(kind: .plugin, id: "a"), .init(kind: .plugin, id: "b")])
        func section(_ hidden: [String]) throws -> FlareMeServices {
            let layout = FlareServiceLayout(pinnedIds: [], visibleIds: hidden.isEmpty ? ["a", "b"] : [],
                                            groups: [:], hiddenIds: hidden)
            return try XCTUnwrap(flareMePage(menu, layout: layout).services)
        }
        let unpinned = try section([])
        XCTAssertTrue(unpinned.items.isEmpty)
        XCTAssertFalse(unpinned.heading)
        XCTAssertTrue(unpinned.all)
        let hidden = try section(["a", "b"])
        XCTAssertTrue(hidden.items.isEmpty)
        XCTAssertTrue(hidden.catalog.isEmpty)
        XCTAssertFalse(hidden.all)
        XCTAssertEqual(hidden.hidden.map(\.key), ["a", "b"])
    }

    func testHostLabelsRecordDetailsAndFirstOccurrenceWin() {
        let menu = FlareMeMenu(items: [
            .init(kind: .builtin, id: "settings", upgrade: .init()),
            .init(kind: .builtin, id: "invite", order: 30),
            .init(kind: .builtin, id: "unknown"),
            .init(kind: .builtin, id: "reports", order: 20),
            .init(kind: .builtin, id: "reports", icon: "report"),
            .init(kind: .plugin, id: "a", title: "  "),
            .init(kind: .plugin, id: "a", title: "Other")
        ])
        let page = flareMePage(menu, labels: ["invite": "Code", "settings": "More", "a": "Ignored"],
                               summaries: ["invite": " Team \n", "reports": "  ", "settings": "hidden"])
        XCTAssertEqual(page.records.map(\.key), ["invite", "reports"])
        XCTAssertEqual(page.records.first?.label, "Code")
        XCTAssertEqual(page.records.map(\.detail), ["Team", nil])
        XCTAssertEqual(page.records.last?.icon, "plugin")
        XCTAssertEqual(page.settings?.label, "More")
        XCTAssertNil(page.settings?.tag)
        XCTAssertNil(page.settings?.detail)
        XCTAssertEqual(page.allServices.map(\.label), [FlareStrings().meMenuPluginFallback])
        XCTAssertEqual(page.services?.heading, false)
    }

    func testIconNamesFromDataFallBackToThePluginGlyph() {
        XCTAssertEqual(flareIconNameOrFallback("wallet"), "wallet")
        XCTAssertEqual(flareIconNameOrFallback(" settings "), "settings")
        XCTAssertEqual(flareIconNameOrFallback("red-packet"), "red-packet")
        XCTAssertEqual(flareIconNameOrFallback("coins-stack"), "plugin")
        XCTAssertEqual(flareIconNameOrFallback("Wallet"), "plugin")
        XCTAssertNil(flareIconNameOrFallback(""))
        XCTAssertNil(flareIconNameOrFallback(nil))
        XCTAssertNil(flareIconNameOrFallback("   "))
    }

    /// The SDK JSON as it comes: extra fields are ignored, a kind from a newer SDK is dropped, `complete` is read.
    func testTheMenuDecodesTheSdkJson() throws {
        let json = #"{"items":[{"kind":"builtin","id":"moments","icon":"moments","order":10,"target":{"route":"moments"}},{"kind":"shortcut","id":"x","order":16},{"kind":"plugin","id":"plugin:a","title":"A","order":100,"summary":{"operation":"a","path":"/x"}}],"complete":false}"#
        let menu = try XCTUnwrap(FlareMeMenu.parse(json))
        XCTAssertEqual(menu.items.map(\.id), ["moments", "plugin:a"])
        XCTAssertEqual(menu.items.map(\.kind), [.builtin, .plugin])
        XCTAssertFalse(menu.complete)
        XCTAssertNil(FlareMeMenu.parse("[]"))
    }

    /// A settings row whose icon is not a registry name draws the plugin glyph: no question mark, no name as text.
    @MainActor
    func testARowDrawsThePluginGlyphForAnUnknownName() throws {
        let label = FlareStrings().meMenuPluginFallback
        let row = FlareSettingsRow(item: FlareSettingsItem(key: "k", label: label, icon: "coins-stack"))
        let drawn = try row.inspect().findAll(ViewType.Image.self).map { try $0.actualImage().name() }
        XCTAssertEqual(drawn.filter { $0 != "chevron.right" }, [flareIconMap["plugin"]].compactMap { $0 })
        XCTAssertThrowsError(try row.inspect().find(text: "coins-stack"))
        let blank = FlareSettingsRow(item: FlareSettingsItem(key: "k", label: label, icon: ""))
        let names = try blank.inspect().findAll(ViewType.Image.self).map { try $0.actualImage().name() }
        XCTAssertEqual(names, ["chevron.right"], "an empty name draws no icon, only the chevron")
    }
}
