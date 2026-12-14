import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// DoD 32 — the vector table of spec/security-boundary.json. Every hostile entry
/// is something an attacker can put in a message; the four platforms run the same
/// ids and tooling/check-security-boundary.mjs fails when one stops.
final class UrlSafetyTests: XCTestCase {
    private let hostile: [(String, String)] = [
        ("javascript.plain", "javascript:alert(1)"),
        ("javascript.uppercase", "JaVaScRiPt:alert(1)"),
        ("javascript.leadingSpace", "   javascript:alert(1)"),
        ("javascript.embeddedTab", "java\tscript:alert(1)"),
        ("javascript.embeddedNewline", "java\nscript:alert(1)"),
        ("data.html", "data:text/html,<script>alert(1)</script>"),
        ("data.base64", "data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg=="),
        ("vbscript", "vbscript:msgbox(1)"),
        ("file", "file:///etc/passwd"),
        ("blob", "blob:https://evil.example/9b2d"),
        ("about", "about:blank"),
        ("empty", ""),
        ("whitespace", "   "),
        ("notAUrl", "just some text"),
    ]

    private let allowed: [(String, String)] = [
        ("http", "http://example.com/path?q=1"),
        ("https", "https://example.com/path#anchor"),
        ("schemeless", "example.com/path"),
        ("schemelessWithPort", "example.com:8443/path"),
    ]

    func testRefusesEveryHostileVector() {
        for (id, input) in hostile {
            XCTAssertNil(safeExternalURL(input), id)
            XCTAssertFalse(isSafeExternalURL(input), id)
        }
    }

    func testAllowsPlainWebAddresses() {
        for (id, input) in allowed {
            XCTAssertTrue(isSafeExternalURL(input), id)
        }
    }

    func testReadsASchemeLessStringAsHttpsAndNeverRescuesOneThatHasAScheme() {
        XCTAssertEqual(safeExternalURL("example.com"), "https://example.com")
        XCTAssertNil(safeExternalURL("javascript:alert(1)"))
    }

    func testRefusesNilWithoutThrowing() {
        XCTAssertNil(safeExternalURL(nil))
        XCTAssertFalse(isSafeExternalURL(nil))
    }

    func testFileNamesDoNotClaimASiteUnlessExplicit() throws {
        let url = try XCTUnwrap(URL(string: "https://nodejs.org/en"))
        let extensions = "c cpp dart go h java js json jsx kt md mjs py rb rs sh swift ts tsx txt yaml yml"
        for ext in extensions.split(separator: " ") {
            let label = "Example.\(ext)"
            XCTAssertNil(FlareLinkMismatch.check(url, label: label))
            XCTAssertNil(FlareLinkMismatch.check(url, label: label.uppercased()))
            XCTAssertEqual(FlareLinkMismatch.check(url, label: "https://\(label)")?.source, label.lowercased())
        }
        XCTAssertNil(FlareLinkMismatch.check(url, label: "Node.js · README.md（pubspec.yaml）"))
        XCTAssertEqual(FlareLinkMismatch.check(url, label: "Node.js · paypal.com")?.source, "paypal.com")
    }

    func testCaptionUsesOnlyHostsAndNondefaultPorts() throws {
        let url = try XCTUnwrap(URL(string: "https://user:password@notes.example.com/path?secret=1"))
        for label in ["版本 v1.2 · HTTPS://NOTES.EXAMPLE.COM.:443/", "Ann <ann@mail.example.com>",
                      "example.com", "www.notes.example.com"] {
            XCTAssertNil(FlareLinkMismatch.check(url, label: label), label)
        }
        XCTAssertEqual(FlareLinkMismatch.check(url, label: "来源：（gifts.invalid）")?.source, "gifts.invalid")
        XCTAssertNotNil(FlareLinkMismatch.check(url, label: "notes.example.com.other.test"))
        XCTAssertEqual(FlareLinkMismatch.check(url, label: "Hiking · notes.example.com:9443/details"),
                       FlareLinkMismatch(source: "notes.example.com:9443", destination: "notes.example.com"))
    }

    func testRichLinkChecksJoinedVisibleRunsWithoutAffectingOtherLinksToSameTarget() throws {
        let href = "https://nodejs.org/en"
        let runs = [FlareRichRun("pay", link: href), FlareRichRun("pal.com", marks: [.bold], link: href),
                    FlareRichRun(" "), FlareRichRun("Node.js", link: href),
                    FlareRichRun(" gifts.invalid", marks: [.spoiler], link: href)]
        let covered = FlareRichLinkWarnings(runs, revealed: false)
        let local = try XCTUnwrap(covered.links[0])
        XCTAssertEqual(covered.links[1], local)
        XCTAssertEqual(covered.warnings[local]?.source, "paypal.com")
        XCTAssertNil(covered.links[3])
        let shown = FlareRichLinkWarnings(runs, revealed: true)
        XCTAssertEqual(shown.warnings[try XCTUnwrap(shown.links[3])]?.source, "gifts.invalid")
    }

    @MainActor
    func testLinkCardsCheckSiteOnlyBeforeBothHostCallbacks() throws {
        var opened = [String]()
        let url = "https://nodejs.org/en"
        for site in ["README.md", "Node.js", "nodejs.org"] {
            let card = FlareLinkCardContent(url: url, title: "example.org", siteName: site, description: "other.org")
            let view = MessageContentView(content: card, onOpenLink: { opened.append($0) })
            try view.inspect().find(ViewType.Button.self).tap()
        }
        XCTAssertEqual(opened, [url, url, url])
        let mismatch = FlareLinkCardContent(url: url, title: "News", siteName: "https://Node.js")
        let link = MessageContentView(content: mismatch, onOpenLink: { opened.append($0) })
        let media = MessageContentView(content: mismatch, onMediaAction: { _ in opened.append("media") })
        try link.inspect().find(ViewType.Button.self).tap()
        try media.inspect().find(ViewType.Button.self).tap()
        XCTAssertEqual(opened.count, 3)
    }
}
