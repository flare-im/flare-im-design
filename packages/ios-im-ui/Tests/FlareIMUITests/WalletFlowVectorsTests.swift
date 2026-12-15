import Foundation
import XCTest
@testable import FlareIMUI

/// The wallet pages as plain blocks (spec/wallet-flow-vectors.json, the resolved views the wallet contract draws): every
/// block of every sample reads, the balance hero can be hidden and the transaction list groups by day.
final class WalletFlowVectorsTests: XCTestCase {
    func testEveryWalletSampleReadsWhole() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("spec/wallet-flow-vectors.json"))
        let cases = try XCTUnwrap(try JSONDecoder().decode(PluginJSONValue.self, from: data)["cases"]?.arrayValue)
        XCTAssertFalse(cases.isEmpty)
        var disclosures = Set<String>()
        for sample in cases {
            let id = [sample["id"], sample["variant"], sample["locale"]].compactMap { $0?.stringValue }.joined(separator: "/")
            let raw = try XCTUnwrap(sample["view"])
            let view = try PluginVectors.decode(PluginViewModel.self, raw)
            XCTAssertEqual(view.blocks.count, raw["blocks"]?.arrayValue?.count ?? 0, id)
            if let reveal = view.actions.first(where: { $0.id == "revealBalance" }) {
                let page = try XCTUnwrap(sample["page"]?.stringValue)
                disclosures.insert(page)
                XCTAssertEqual(reveal.target?.kind, "operation", id)
                XCTAssertNil(reveal.confirm, id)
                XCTAssertTrue(reveal.form?.isEmpty ?? true, id)
                let document = flareAccountDocument(view)
                XCTAssertEqual(document.presentation?.renderer, "account", id)
                XCTAssertEqual(document.fields.first?.value, "••••", id)
                XCTAssertFalse(FlareAccountPresentation.actions(in: document).contains(reveal), id)
                let detail = page == "plugin.wallet.page.wallet"
                XCTAssertGreaterThanOrEqual(document.fields.count, detail ? 4 : 1, id)
                let entries = FlareAccountEntry.entries(document)
                XCTAssertFalse(entries.isEmpty, id)
                XCTAssertTrue(entries.allSatisfy { $0.row.cells.first?.text == "••••" && $0.row.cells.count >= (detail ? 5 : 1) }, id)
            }
            let blocks = view.blocks.flatMap { block -> [PluginBlock] in
                if case .section(let section) = block { return [block] + section.blocks }
                return [block]
            }
            for block in blocks {
                // The balance hides; an amount to pay stays in view.
                if case .hero(let hero) = block, sample["id"]?.stringValue != "checkout" { XCTAssertTrue(hero.maskable, "\(id): the balance hides") }
                if case .rows(let rows) = block, sample["page"]?.stringValue == "plugin.wallet.page.history" {
                    XCTAssertTrue(rows.groupByDay, "\(id): grouped by day")
                }
            }
        }
        XCTAssertEqual(disclosures, ["plugin.wallet.page.home", "plugin.wallet.page.wallet"])
    }
}
