import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The message surface, meta placement, receipt and grouping rules against the tables the four kits run
/// (`spec/message-surface-vectors.json`, `message-meta-placement-vectors.json`, `message-receipt-vectors.json`,
/// `message-grouping-vectors.json`), and the drawn rows that follow from them.
final class MessageSurfaceVectorsTests: XCTestCase {
    private let zh = FlareStrings()
    private let en = FlareStrings.english

    private func table(_ name: String) throws -> PluginJSONValue {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("spec/\(name)"))
        return try JSONDecoder().decode(PluginJSONValue.self, from: data)
    }

    private func string(_ value: PluginJSONValue?) -> String? { value?.stringValue }
    private func bool(_ value: PluginJSONValue?) -> Bool { value?.boolValue ?? false }
    private func int(_ value: PluginJSONValue?) -> Int? { value?.numberValue.map { Int($0) } }

    // MARK: Surface (C1)

    func testSurfaceFollowsTheSharedTable() throws {
        let table = try table("message-surface-vectors.json")
        XCTAssertEqual((table["surfaces"]?.arrayValue ?? []).compactMap(\.stringValue),
                       FlareMessageSurface.allCases.map(\.rawValue))
        let cases = table["cases"]?.arrayValue ?? []
        XCTAssertGreaterThanOrEqual(cases.count, 43, "the shared table lost cases")
        for vector in cases {
            let id = string(vector["id"]) ?? "?"
            let input = vector["input"] ?? .null
            let registered = try string(input["registered"]).map {
                try XCTUnwrap(FlareMessageRegisteredSurface(rawValue: $0), id)
            }
            let facts = FlareMessageSurfaceInput(
                contentType: string(input["contentType"]) ?? "", subtype: string(input["subtype"]),
                hasQuote: bool(input["hasQuote"]), hasCaption: bool(input["hasCaption"]),
                loneEmoji: bool(input["loneEmoji"]), recalled: bool(input["recalled"]), deleted: bool(input["deleted"]),
                registered: registered)
            XCTAssertEqual(flareMessageSurface(facts).rawValue, string(vector["surface"]), id)
        }
        // The defaults table and the kit's own content all land where the table puts them.
        for (surface, types) in table["defaults"]?.objectValue ?? [:] {
            for type in (types.arrayValue ?? []).compactMap(\.stringValue) {
                XCTAssertEqual(flareMessageSurface(FlareMessageSurfaceInput(contentType: type)).rawValue, surface, type)
            }
        }
    }

    func testTheKitsContentTypesAndWireSpellingsMapOntoTheTable() {
        func surface(_ content: FlareMessageContent, quote: Bool = false, lifecycle: FlareMessageLifecycle? = nil,
                     registry: [String: FlareMessageRegisteredSurface] = [:]) -> FlareMessageSurface {
            FlareMessageData(id: "m", senderId: "u", senderName: "U", content: content, lifecycle: lifecycle,
                             replyTo: quote ? FlareReplyTarget(senderName: "A", summary: "x", messageId: "q") : nil)
                .surface(registry: registry)
        }
        XCTAssertEqual(surface(FlareTextContent("hi")), .bubble)
        XCTAssertEqual(surface(FlareTextContent("👍")), .bareMedia, "a lone emoji is bare")
        XCTAssertEqual(surface(FlareTextContent("👍 ok")), .bubble)
        XCTAssertEqual(surface(FlareTextContent("👍"), quote: true), .bubble)
        XCTAssertEqual(surface(FlareTextContent("1")), .bubble, "a digit is text, not an emoji")
        XCTAssertEqual(surface(FlareImageContent(url: "u")), .bareMedia)
        XCTAssertEqual(surface(FlareVideoContent(url: "u")), .bareMedia)
        XCTAssertEqual(surface(FlareImageGroupContent(images: [])), .bubble)
        XCTAssertEqual(surface(FlareLocationContent(name: "西湖")), .card)
        XCTAssertEqual(surface(FlareCardContent(title: "Ann")), .card)
        XCTAssertEqual(surface(FlareLinkCardContent(url: "https://a.b", title: "t")), .card)
        XCTAssertEqual(surface(FlarePollContent(id: "p", title: "t")), .card)
        XCTAssertEqual(surface(FlareTaskContent(id: "t", title: "t")), .card)
        XCTAssertEqual(surface(FlareCalendarContent(id: "c", title: "t")), .card)
        XCTAssertEqual(surface(FlareMiniAppContent(appId: "a", title: "t")), .card)
        XCTAssertEqual(surface(FlareAnnouncementContent(id: "a", title: "t")), .card)
        XCTAssertEqual(surface(FlareGenericContent(contentType: "merged_forward", label: "l")), .card)
        XCTAssertEqual(surface(FlareGenericContent(contentType: "rich_text", label: "l")), .bubble)
        XCTAssertEqual(surface(FlareGenericContent(contentType: "custom", label: "l", subtype: "flare.plugin.message.v1")),
                       .card, "every plugin card is a card without registering")
        XCTAssertEqual(surface(FlareNotificationContent("x")), .centered)
        XCTAssertEqual(surface(FlareTextContent("x"), lifecycle: FlareMessageLifecycle(mutation: .deleted)), .centered)
        XCTAssertEqual(surface(FlareTextContent("x"), lifecycle: FlareMessageLifecycle(mutation: .recalled)), .centered)
        // A registration under type:subtype wins over one under the type.
        let gif = FlareGenericContent(contentType: "custom", label: "l", subtype: "acme.gif")
        XCTAssertEqual(surface(gif, registry: ["custom:acme.gif": .bareMedia, "custom": .card]), .bareMedia)
        XCTAssertEqual(surface(gif, quote: true, registry: ["custom:acme.gif": .bareMedia]), .bubble)
        XCTAssertEqual(surface(FlareGenericContent(contentType: "hologram", label: "l")), .bubble)
        XCTAssertEqual(surface(FlareGenericContent(contentType: "hologram", label: "l"), registry: ["hologram": .card]), .card)
    }

    // MARK: Meta placement (C2)

    func testMetaPlacementToneAndRetryFollowTheSharedTable() throws {
        let table = try table("message-meta-placement-vectors.json")
        XCTAssertEqual((table["placements"]?.arrayValue ?? []).compactMap(\.stringValue),
                       FlareMessageMetaPlacement.allCases.map(\.rawValue))
        let cases = table["cases"]?.arrayValue ?? []
        XCTAssertGreaterThanOrEqual(cases.count, 17)
        for vector in cases {
            let id = string(vector["id"]) ?? "?"
            let surface = try XCTUnwrap(FlareMessageSurface(rawValue: string(vector["surface"]) ?? ""), id)
            let status = try XCTUnwrap(FlareMessageDeliveryStatus(rawValue: string(vector["status"]) ?? ""), id)
            let isSelf = bool(vector["self"])
            let placement = flareMessageMetaPlacement(surface: surface, contentType: string(vector["contentType"]) ?? "")
            let expect = vector["expect"] ?? .null
            XCTAssertEqual(placement.rawValue, string(expect["placement"]), "\(id) placement")
            XCTAssertEqual(flareMessageMetaTone(placement: placement, isSelf: isSelf, status: status).rawValue,
                           string(expect["tone"]), "\(id) tone")
            // P5 draws the single failure badge outside every surface, including cards.
            let receipt = flareMessageReceiptPresentation(conversationKind: .single, isSelf: isSelf,
                                                          status: status, readSummary: nil)
            XCTAssertEqual(placement != .none && receipt.mark == .failed, expect["failedBadge"] == .bool(true),
                           "\(id) failed badge")
        }
        XCTAssertEqual(zh.messageSendFailedRetry, "发送失败，重试")
    }

    // MARK: Bubble palette

    func testTheBubblePaletteFollowsTheSharedTable() throws {
        let palette = try XCTUnwrap(try table("message-surface-vectors.json")["palette"])
        let tones = palette["tones"] ?? .null
        let cases = palette["cases"]?.arrayValue ?? []
        XCTAssertGreaterThanOrEqual(cases.count, 8)
        for vector in cases {
            let id = string(vector["id"]) ?? "?"
            let status = try XCTUnwrap(FlareMessageDeliveryStatus(rawValue: string(vector["status"]) ?? ""), id)
            XCTAssertEqual(flareMessageBubbleTone(isSelf: bool(vector["self"]), status: status).rawValue,
                           string(vector["tone"]), id)
        }
        func token(_ path: String?, _ colors: FlareColors) -> Color? {
            switch path {
            case nil: return nil
            case "message.incoming.background": return colors.messageIncomingBackground
            case "message.incoming.foreground": return colors.messageIncomingForeground
            case "message.outgoing.background": return colors.messageOutgoingBackground
            case "message.outgoing.foreground": return colors.messageOutgoingForeground
            case "message.failed.background": return colors.messageFailedBackground
            case "message.failed.foreground": return colors.messageFailedForeground
            case "message.failed.border": return colors.messageFailedBorder
            default: XCTFail("unknown token \(path ?? "")"); return nil
            }
        }
        for scheme in [ColorScheme.light, .dark] {
            let colors = FlareColors.of(scheme)
            for tone in FlareMessageBubbleTone.allCases {
                let expected = tones[tone.rawValue] ?? .null
                let got = flareMessageBubblePalette(tone, colors: colors)
                XCTAssertEqual(got.background, token(string(expected["background"]), colors), "\(tone) background")
                XCTAssertEqual(got.foreground, token(string(expected["foreground"]), colors), "\(tone) foreground")
                XCTAssertEqual(got.edge, token(string(expected["edge"]), colors), "\(tone) edge")
            }
        }
    }

    /// The chat canvas (`palette.canvas`): the incoming bubble stands off message.canvas, the surface the timeline lays
    /// down, in every brand and both modes.
    func testTheIncomingBubbleStandsOffTheChatCanvas() throws {
        let canvas = try XCTUnwrap(try table("message-surface-vectors.json")["palette"]?["canvas"])
        XCTAssertEqual(string(canvas["background"]), "message.canvas")
        let minimum = try XCTUnwrap(canvas["minIncomingContrast"]?.numberValue)
        func luminance(_ color: Color) throws -> Double {
            let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let resolved = color.resolve(in: EnvironmentValues()).cgColor
            let parts = try XCTUnwrap(resolved.converted(to: srgb, intent: .defaultIntent, options: nil)?.components)
            func linear(_ c: CGFloat) -> Double {
                let v = Double(c)
                return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(parts[0]) + 0.7152 * linear(parts[1]) + 0.0722 * linear(parts[2])
        }
        for brand in FlareBrandTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let colors = FlareColors.of(scheme, brand: brand)
                let (a, b) = (try luminance(colors.messageIncomingBackground), try luminance(colors.messageCanvas))
                let ratio = (max(a, b) + 0.05) / (min(a, b) + 0.05)
                XCTAssertGreaterThanOrEqual(ratio, minimum, "\(brand) \(scheme)")
            }
        }
    }

    // MARK: Receipt (C3)

    func testReceiptFollowsTheSharedTable() throws {
        let table = try table("message-receipt-vectors.json")
        XCTAssertEqual((table["statuses"]?.arrayValue ?? []).compactMap(\.stringValue),
                       FlareMessageDeliveryStatus.allCases.map(\.rawValue), "five states, no delivered")
        let rules = try XCTUnwrap(table["markRules"]?.objectValue)
        for key in ["mark", "ring", "ringLabel", "labels"] {
            XCTAssertFalse(try XCTUnwrap(rules[key]?.stringValue).isEmpty, key)
        }
        let marks = try XCTUnwrap(table["marks"]?.arrayValue)
        XCTAssertEqual(marks.count, 20)
        for vector in marks {
            let id = try XCTUnwrap(string(vector["id"]))
            let receipt = flareMessageReceiptPresentation(
                conversationKind: try XCTUnwrap(FlareConversationKind(rawValue: string(vector["conversationKind"]) ?? ""), id),
                isSelf: try XCTUnwrap(vector["self"]?.boolValue, id),
                status: try XCTUnwrap(FlareMessageDeliveryStatus(rawValue: string(vector["status"]) ?? ""), id),
                readSummary: readSummary(vector["readSummary"]))
            let expect = try XCTUnwrap(vector["expect"], id)
            XCTAssertEqual(receipt.mark?.rawValue, string(try XCTUnwrap(expect["mark"])), "\(id) mark")
            let ring = try XCTUnwrap(expect["ring"], id)
            if ring.isNull {
                XCTAssertNil(receipt.ring, id)
            } else {
                let got = try XCTUnwrap(receipt.ring, id)
                XCTAssertEqual(got.state.rawValue, string(ring["state"]), id)
                XCTAssertEqual(got.fraction, try XCTUnwrap(ring["fraction"]?.numberValue), accuracy: 0.000001, id)
                for (language, strings) in [("zh", zh), ("en", en)] {
                    let locale = Locale(identifier: language)
                    XCTAssertEqual(got.label(strings), string(ring["label"]?[language]), "\(id) \(language)")
                    XCTAssertEqual(got.buttonLabel(strings, locale: locale), string(ring["button"]?[language]), id)
                }
            }
        }
    }

    private func readSummary(_ value: PluginJSONValue?) -> FlareMessageReadSummary? {
        guard let value, let read = value["readCount"]?.numberValue.flatMap(Int.init(exactly:)),
              let unread = value["unreadCount"]?.numberValue.flatMap(Int.init(exactly:)),
              let total = value["total"]?.numberValue.flatMap(Int.init(exactly:)) else { return nil }
        return FlareMessageReadSummary(readCount: read, unreadCount: unread, total: total)
    }

    func testTheRowsReadingUnitFollowsTheSharedTable() throws {
        let cases = try XCTUnwrap(try table("message-receipt-vectors.json")["labels"]?.arrayValue)
        XCTAssertEqual(cases.count, 12)
        for vector in cases {
            let id = string(vector["id"]) ?? "?"
            let locale = string(vector["locale"]) ?? "zh-CN"
            let strings = locale.hasPrefix("zh") ? zh : en
            let label = flareMessageAccessibilityLabel(
                sender: string(vector["sender"]) ?? "", preview: string(vector["preview"]) ?? "",
                time: string(vector["time"]) ?? "", isSelf: bool(vector["self"]),
                status: try XCTUnwrap(FlareMessageDeliveryStatus(rawValue: string(vector["status"]) ?? ""), id),
                conversationKind: FlareConversationKind(rawValue: string(vector["conversationKind"]) ?? "") ?? .single,
                readSummary: readSummary(vector["readSummary"]), strings: strings,
                locale: Locale(identifier: locale))
            XCTAssertEqual(label, string(vector["expect"]), id)
        }
        // The bubble builds its label from its message: sender, the preview, the time, the status.
        let message = FlareMessageData(id: "m", senderId: "me", senderName: "我", content: FlareTextContent("好的"),
                                       timeLabel: "09:06", status: .read)
        XCTAssertEqual(MessageBubbleView.accessibilityLabel(message, isSelf: true, conversationKind: .single, strings: zh,
                                                            locale: Locale(identifier: "zh_CN")), "我，好的，09:06，对方已读")
    }

    func testTheRowsActionsAreReplyTheMenuAndRetryWhileFailed() {
        var log: [String] = []
        let failed = FlareMessageData(id: "m", senderId: "me", senderName: "我", content: FlareTextContent("x"), status: .failed)
        let actions = MessageListView.accessibilityActions(
            failed, currentUserId: "me", strings: zh, reply: { _ in log.append("reply") }, menu: { _ in log.append("menu") },
            resend: { _ in log.append("retry") })
        XCTAssertEqual(actions.map(\.kind), [.reply, .menu, .retry])
        XCTAssertEqual(actions.map(\.name), [zh.messageActionReply, zh.more, zh.messageSendFailedRetry])
        actions.forEach { $0.perform() }
        XCTAssertEqual(log, ["reply", "menu", "retry"])
        let sent = FlareMessageData(id: "n", senderId: "me", senderName: "我", content: FlareTextContent("x"))
        XCTAssertEqual(MessageListView.accessibilityActions(sent, currentUserId: "me", strings: zh, reply: nil,
                                                            menu: { _ in }, resend: { _ in }).map(\.kind), [.menu])
        let outgoing = FlareMessageData(id: "g", senderId: "me", senderName: "Me", content: FlareTextContent("x"),
                                        status: .sent, readSummary: .init(readCount: 0, unreadCount: 4, total: 4))
        func receipts(_ message: FlareMessageData, viewer: String, kind: FlareConversationKind) -> [MessageListView.RowAction] {
            MessageListView.accessibilityActions(message, currentUserId: viewer, strings: zh, reply: nil, menu: nil,
                                                 resend: nil, conversationKind: kind, readReceipt: { log.append($0.id) })
        }
        XCTAssertTrue(receipts(sent, viewer: "me", kind: .group).isEmpty)
        XCTAssertTrue(receipts(outgoing, viewer: "other", kind: .group).isEmpty)
        XCTAssertTrue(receipts(outgoing, viewer: "me", kind: .single).isEmpty)
        let ring = receipts(outgoing, viewer: "me", kind: .group)
        XCTAssertEqual(ring.map(\.kind), [.readReceipt])
        XCTAssertEqual(ring.map(\.name), [zh.messageReadRingOpen])
        ring.first?.perform()
        XCTAssertEqual(log.last, outgoing.id)
    }

    // MARK: Grouping (C4)

    func testGroupingAndDatePillsFollowTheSharedTable() throws {
        let table = try table("message-grouping-vectors.json")
        let now = Int64(table["nowMs"]?.numberValue ?? 0)
        let offset = int(table["utcOffsetMinutes"])
        let cases = table["cases"]?.arrayValue ?? []
        XCTAssertEqual(cases.count, 13)
        for vector in cases {
            let name = string(vector["name"]) ?? "?"
            let items = try (vector["messages"]?.arrayValue ?? []).map { message in
                FlareMessageGroupingItem(
                    id: string(message["id"]) ?? "", senderId: string(message["senderId"]) ?? "",
                    atMs: Int64(message["atMs"]?.numberValue ?? 0),
                    surface: try XCTUnwrap(FlareMessageSurface(rawValue: string(message["surface"]) ?? ""), name))
            }
            let options = vector["options"]
            let rows = flareTimelineRows(
                items, currentUserId: string(vector["currentUserId"]) ?? "",
                conversationKind: FlareConversationKind(rawValue: string(vector["conversationKind"]) ?? "") ?? .single,
                unreadFromId: string(vector["unreadFromId"]),
                options: FlareMessageGroupingOptions(showIncomingAvatar: options?["showIncomingAvatar"]?.boolValue ?? true,
                                                     showSelfAvatar: options?["showSelfAvatar"]?.boolValue ?? true),
                nowMs: now, utcOffsetMinutes: offset)
            let expected = vector["rows"]?.arrayValue ?? []
            XCTAssertEqual(rows.count, expected.count, "\(name) row count")
            for (row, want) in zip(rows, expected) {
                switch row {
                case .date(_, let label):
                    XCTAssertEqual("date", string(want["kind"]), name)
                    XCTAssertEqual(label.rawValue, string(want["label"]), "\(name) date label")
                case .unread:
                    XCTAssertEqual("unread", string(want["kind"]), name)
                    XCTAssertNil(want["count"], name)
                case .message(let index, let presentation):
                    let id = items[index].id
                    XCTAssertEqual("message", string(want["kind"]), name)
                    XCTAssertEqual(id, string(want["id"]), name)
                    XCTAssertEqual(presentation.showAvatar, bool(want["showAvatar"]), "\(name) \(id) avatar")
                    XCTAssertEqual(presentation.showSenderName, bool(want["showSenderName"]), "\(name) \(id) name")
                    XCTAssertEqual(presentation.reserveAvatarSpace, bool(want["reserveAvatarSpace"]), "\(name) \(id) gutter")
                    XCTAssertEqual(presentation.avatarPlacement.rawValue, string(want["avatarPlacement"]), "\(name) \(id) side")
                    XCTAssertEqual(presentation.tail, bool(want["tail"]), "\(name) \(id) tail")
                }
            }
        }
    }

    func testTheListRepeatsNamesAndAvatarsAcrossSurfaces() {
        let messages = [
            FlareMessageData(id: "a", senderId: "u1", senderName: "U", content: FlareTextContent("hi"), sentAtMs: 1_000),
            FlareMessageData(id: "b", senderId: "u1", senderName: "U", content: FlareGenericContent(contentType: "custom", label: "c"),
                             sentAtMs: 2_000),
            FlareMessageData(id: "c", senderId: "u1", senderName: "U", content: FlareGenericContent(contentType: "custom", label: "c"),
                             sentAtMs: 3_000),
        ]
        let layouts = MessageListView.rowLayouts(messages, currentUserId: "me", conversationKind: .group, unreadFromId: nil,
                                                 options: FlareMessageGroupingOptions(), surfaces: [:],
                                                 timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(layouts.map(\.surface), [.bubble, .card, .card])
        XCTAssertTrue(layouts.allSatisfy { $0.presentation.showAvatar && $0.presentation.showSenderName })
        XCTAssertEqual(layouts.map(\.presentation.tail), [true, false, false], "cards never draw a tail")
        XCTAssertEqual(layouts.map { $0.date != nil }, [true, false, false])
    }

    // MARK: Drawn rows

    private func message(_ content: FlareMessageContent, self own: Bool = true, status: FlareMessageDeliveryStatus = .sent,
                         lifecycle: FlareMessageLifecycle? = nil, readSummary: FlareMessageReadSummary? = nil) -> FlareMessageData {
        FlareMessageData(id: "m1", senderId: own ? "me" : "u2", senderName: own ? "我" : "Ivy", content: content,
                         timeLabel: "09:05", status: status, readSummary: readSummary, lifecycle: lifecycle)
    }

    @MainActor
    func testMediaCaptionsAppearUnderTheThumbnail() throws {
        let image = MessageBubbleView(message: message(FlareImageContent(url: "", alt: "  海边\n"), self: false),
                                      currentUserId: "me", onMediaAction: { _, _ in })
        XCTAssertEqual(image.surface, .bareMedia)
        let picture = try image.inspect().find(MessageContentView.self)
        XCTAssertNoThrow(try picture.find(ImageMessageView.self))
        XCTAssertNoThrow(try picture.find(text: "海边"))
        XCTAssertEqual(try picture.find(ViewType.Button.self).accessibilityLabel().string(), "海边")

        let video = MessageBubbleView(message: message(FlareVideoContent(url: "", description: "  日落\n")),
                                      currentUserId: "me", onMediaAction: { _, _ in })
        XCTAssertEqual(video.surface, .bubble)
        let clip = try video.inspect().find(MessageContentView.self)
        XCTAssertNoThrow(try clip.find(VideoMessageView.self))
        XCTAssertNoThrow(try clip.find(text: "日落"))
        XCTAssertEqual(try clip.find(ViewType.Button.self).accessibilityLabel().string(), "日落")
    }

    @MainActor
    func testBlankMediaCaptionsLeaveTheThumbnailBare() throws {
        let image = FlareImageContent(url: "", alt: " \n")
        let video = FlareVideoContent(url: "", description: " \n")
        for media in [image, video] as [FlareMessageContent] {
            let bubble = MessageBubbleView(message: message(media), currentUserId: "me", onMediaAction: { _, _ in })
            XCTAssertEqual(bubble.surface, .bareMedia)
            let body = try bubble.inspect().find(MessageContentView.self)
            XCTAssertTrue(body.findAll(ViewType.Text.self).isEmpty)
        }
        XCTAssertEqual(flareMessagePreviewText(image, strings: zh), zh.previewImage)
        XCTAssertEqual(flareMessagePreviewText(video, strings: zh), zh.previewVideo)
    }

    @MainActor
    func testACardDrawsItsMetaBelowAndAFailedCardOffersTheRetryKey() throws {
        var resent = 0
        let bubble = MessageBubbleView(message: message(FlareLocationContent(name: "西湖"), status: .failed),
                                       currentUserId: "me", onResend: { _ in resent += 1 })
        XCTAssertEqual(bubble.surface, .card)
        XCTAssertEqual(bubble.metaPlacement, .below)
        let tree = try bubble.inspect()
        XCTAssertEqual(try tree.find(MessageMetaView.self).actualView().placement, .below)
        XCTAssertThrowsError(try tree.find(text: zh.messageSendFailedRetry))
        XCTAssertThrowsError(try tree.find(MessageMetaView.self).find(MessageStatusView.self))
        try tree.find(MessageStatusView.self).find(ViewType.Button.self).tap()
        XCTAssertEqual(resent, 1)
        // A text bubble keeps its meta inside, at the end of the last line.
        let text = MessageBubbleView(message: message(FlareTextContent("hello")), currentUserId: "me")
        XCTAssertEqual(text.metaPlacement, .inline)
        XCTAssertEqual(try text.inspect().find(MessageMetaView.self).actualView().placement, .inline)
        XCTAssertNoThrow(try text.inspect().find(text: "hello"), "the reservation is a run of its own, the text stays")
        let file = MessageBubbleView(message: message(FlareFileContent(name: "a.pdf", url: "u")), currentUserId: "me")
        XCTAssertEqual(file.surface, .card)
        XCTAssertEqual(file.metaPlacement, .below)
    }

    @MainActor
    func testTheGroupReceiptCheckOpensTheReceiptList() throws {
        var opened: [String] = []
        let summary = FlareMessageReadSummary(readCount: 2, unreadCount: 3, total: 5)
        let group = MessageBubbleView(message: message(FlareTextContent("开会了"), readSummary: summary),
                                      currentUserId: "me", conversationKind: .group,
                                      onReadReceiptOpen: { opened.append($0.id) })
        let tree = try group.inspect()
        let control = try tree.find(MessageMetaView.self).find(ViewType.Button.self)
        // Inspection evaluates an unhosted view with SwiftUI's default environment.
        // Its locale can differ from the process locale. Both locales' exact
        // separators are independently asserted against the shared marks above.
        XCTAssertEqual(try control.accessibilityLabel().string(),
                       try XCTUnwrap(FlareMessageReadRing(summary)).buttonLabel(zh, locale: EnvironmentValues().locale))
        try control.tap()
        XCTAssertEqual(opened, ["m1"])
        XCTAssertEqual(try control.labelView().find(MessageReadRingView.self).actualView().ring.state, .partial)
        XCTAssertThrowsError(try tree.find(text: "2 人已读，3 人未读"))
        let single = try MessageBubbleView(message: message(FlareTextContent("x"), readSummary: summary),
                                           currentUserId: "me").inspect()
        XCTAssertThrowsError(try single.find(MessageReadRingView.self))
        let plain = try MessageBubbleView(message: message(FlareTextContent("x"), readSummary: summary), currentUserId: "me",
                                          conversationKind: .group).inspect()
        XCTAssertNoThrow(try plain.find(MessageReadRingView.self))
        XCTAssertThrowsError(try plain.find(text: "2 人已读，3 人未读"))
        XCTAssertThrowsError(try plain.find(ViewType.Button.self))
    }

    @MainActor
    func testADeletedMessageIsTheCentredNotice() throws {
        let tree = try MessageBubbleView(message: message(FlareTextContent("secret"),
                                                          lifecycle: FlareMessageLifecycle(mutation: .deleted)),
                                         currentUserId: "me").inspect()
        XCTAssertNoThrow(try tree.find(text: zh.messageDeleted))
        XCTAssertThrowsError(try tree.find(text: "secret"))
        XCTAssertEqual(zh.messageDeleted, "消息已删除")
    }

    func testAFailedPictureRetriesInsteadOfOpening() {
        var log: [String] = []
        ImageMessageView.tap(failed: true, retry: { log.append("retry") }, onTap: { log.append("open") })?()
        ImageMessageView.tap(failed: false, retry: { log.append("retry") }, onTap: { log.append("open") })?()
        XCTAssertEqual(log, ["retry", "open"])
        XCTAssertNotNil(ImageMessageView.tap(failed: true, retry: {}, onTap: nil), "a failed picture retries even without a tap")
    }

    @MainActor
    func testMultiSelectMakesTheContentInert() throws {
        var voted = 0
        let body = MessageContentView(content: FlarePollContent(id: "p", title: "去哪", options: ["A", "B"]),
                                      onVote: { _ in voted += 1 }, selectionMode: true)
        XCTAssertThrowsError(try body.inspect().find(button: "A"), "no option is a control in multi-select")
        let live = MessageContentView(content: FlarePollContent(id: "p", title: "去哪", options: ["A", "B"]),
                                      onVote: { _ in voted += 1 })
        try live.inspect().find(button: "A").tap()
        XCTAssertEqual(voted, 1)
        var opened = 0
        let card = MessageContentView(content: FlareCardContent(title: "Ann", userId: "u9"),
                                      onCardOpen: { _ in opened += 1 }, selectionMode: true)
        XCTAssertThrowsError(try card.inspect().find(ViewType.Button.self), "a contact card is not a control either")
        XCTAssertEqual(opened, 0)
    }

    @MainActor
    func testACustomRendererHearsTheSelectionModeAndTheSurface() {
        final class Seen { var contexts: [FlareContentContext] = [] }
        let seen = Seen()
        let body: FlareContentBuilder = { _, ctx in seen.contexts.append(ctx); return AnyView(Text("Card")) }
        let rows = VStack {
            MessageBubbleView(message: FlareMessageData(id: "a", senderId: "u1", senderName: "Ann",
                                                        content: FlareGenericContent(contentType: "custom", label: "P")),
                              currentUserId: "me", multiSelectMode: true)
        }
        .flareContentRenderers(["custom": body])
        _ = ImageRenderer(content: rows.frame(width: 390)).cgImage
        XCTAssertEqual(seen.contexts.map(\.selectionMode), [true])
        XCTAssertEqual(seen.contexts.map(\.surface), [.card])
    }

    /// A custom renderer knows who sent the message: the sender's id, and the host's display name trimmed — nil when
    /// blank, never the id in its place.
    @MainActor
    func testACustomRendererHearsTheSender() {
        final class Seen { var contexts: [FlareContentContext] = [] }
        let seen = Seen()
        let body: FlareContentBuilder = { _, ctx in seen.contexts.append(ctx); return AnyView(Text("Card")) }
        let rows = VStack {
            MessageBubbleView(message: FlareMessageData(id: "a", senderId: "u1", senderName: "  Ann ",
                                                        content: FlareGenericContent(contentType: "custom", label: "P")),
                              currentUserId: "me")
            MessageBubbleView(message: FlareMessageData(id: "b", senderId: "u2", senderName: "   ",
                                                        content: FlareGenericContent(contentType: "custom", label: "P")),
                              currentUserId: "me")
        }
        .flareContentRenderers(["custom": body])
        _ = ImageRenderer(content: rows.frame(width: 390)).cgImage
        XCTAssertEqual(seen.contexts.map(\.senderId), ["u1", "u2"])
        XCTAssertEqual(seen.contexts.map(\.senderName), ["Ann", nil])
        XCTAssertNil(FlareContentContext(isSelf: false, senderName: "").senderName)
        XCTAssertNil(FlareContentContext(isSelf: false).senderId, "outside a message row there is no sender")
    }

    /// The badge remains legible on the chat canvas and the message on its failure surface.
    func testTheFailedGlyphKeepsItsContrastOnTheFailureSurface() {
        for brand in FlareBrandTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let colors = FlareColors.of(scheme, brand: brand)
                XCTAssertGreaterThanOrEqual(RedPacketPalette.contrast(colors.messageStatusFailed, colors.bgPrimary),
                                            3, "\(brand) \(scheme) canvas")
                XCTAssertGreaterThanOrEqual(RedPacketPalette.contrast(colors.messageStatusFailed, colors.messageFailedBackground),
                                            3, "\(brand) \(scheme)")
                XCTAssertGreaterThanOrEqual(RedPacketPalette.contrast(colors.messageFailedForeground, colors.messageFailedBackground),
                                            4.5, "\(brand) \(scheme) text")
            }
        }
    }

    #if os(macOS)
    // MARK: Hosted

    /// Hosts `view` in a borderless window and clicks at `point` (top-left origin).
    @MainActor
    private func click<V: View>(_ view: V, size: CGSize, at point: CGPoint) {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let location = NSPoint(x: point.x, y: size.height - point.y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                                                 timestamp: ProcessInfo.processInfo.systemUptime,
                                                 windowNumber: window.windowNumber, context: nil,
                                                 eventNumber: 0, clickCount: 1, pressure: 1) else { return }
            window.sendEvent(event)
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }

    /// The failed glyph draws at 12pt; its retry target is the 44pt square around it.
    @MainActor
    func testTheRetryGlyphTakesTapsAcrossTheTouchTarget() {
        final class Count { var value = 0 }
        let size = CGSize(width: 200, height: 120)
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = FlareSizes.touchTargetMin / 2 - 2
        for offset in [CGPoint.zero, CGPoint(x: reach, y: 0), CGPoint(x: 0, y: reach), CGPoint(x: -reach, y: -reach)] {
            let count = Count()
            click(MessageStatusView(status: .failed, variant: .compact, onResend: { count.value += 1 }), size: size,
                  at: CGPoint(x: centre.x + offset.x, y: centre.y + offset.y))
            XCTAssertEqual(count.value, 1, "offset \(offset)")
        }
        let outside = Count()
        click(MessageStatusView(status: .failed, variant: .compact, onResend: { outside.value += 1 }), size: size,
              at: CGPoint(x: centre.x + FlareSizes.touchTargetMin, y: centre.y))
        XCTAssertEqual(outside.value, 0, "beyond the target nothing retries")
    }

    /// The standalone failure badge and read ring both take taps across their targets.
    @MainActor
    func testTheMetaKeysTakeTapsAcrossTheTouchTarget() {
        final class Count { var value = 0 }
        let size = CGSize(width: 260, height: 120)
        for dy: CGFloat in [-18, 0, 18] {
            let resent = Count(), opened = Count()
            click(MessageMetaView(timestamp: "09:05", status: .failed, placement: .below,
                                  onResend: { resent.value += 1 }), size: size,
                  at: CGPoint(x: size.width / 2 - 20, y: size.height / 2 + dy))
            XCTAssertEqual(resent.value, 1, "retry dy \(dy)")
            click(MessageMetaView(timestamp: "09:05", status: .sent, placement: .below,
                                  readSummary: FlareMessageReadSummary(readCount: 1, unreadCount: 4, total: 5),
                                  conversationKind: .group, onReadReceiptOpen: { opened.value += 1 }), size: size,
                  at: CGPoint(x: size.width / 2 + 24, y: size.height / 2 + dy))
            XCTAssertEqual(opened.value, 1, "read summary dy \(dy)")
        }
    }

    /// In multi-select a click on a task's box selects the row; the task is not toggled.
    @MainActor
    func testAClickOnACardInMultiSelectSelectsTheRow() {
        final class Log { var toggled: [String] = []; var tasks = 0 }
        let log = Log()
        let size = CGSize(width: 390, height: 140)
        let row = MessageBubbleView(message: FlareMessageData(id: "t1", senderId: "u2", senderName: "Ivy",
                                                              content: FlareTaskContent(id: "t", title: "写周报")),
                                    currentUserId: "me", multiSelectMode: true,
                                    onToggleSelect: { log.toggled.append($0) },
                                    onTaskToggle: { _, _ in log.tasks += 1 })
        click(row, size: size, at: CGPoint(x: 120, y: size.height / 2))
        XCTAssertEqual(log.toggled, ["t1"])
        XCTAssertEqual(log.tasks, 0)
    }

    /// A custom card's own keys (a plugin card's) are inert in multi-select: the click selects the row.
    @MainActor
    func testACustomCardsKeysAreInertInMultiSelect() {
        final class Log { var toggled: [String] = []; var pressed = 0 }
        let size = CGSize(width: 390, height: 160)
        for selecting in [true, false] {
            let log = Log()
            let body: FlareContentBuilder = { _, _ in
                AnyView(Button { log.pressed += 1 } label: { Color.blue.frame(width: 200, height: 100) }.buttonStyle(.plain))
            }
            let row = MessageBubbleView(message: FlareMessageData(id: "c1", senderId: "u2", senderName: "Ivy",
                                                                  content: FlareGenericContent(contentType: "custom", label: "P")),
                                        currentUserId: "me", multiSelectMode: selecting,
                                        onToggleSelect: { log.toggled.append($0) })
                .flareContentRenderers(["custom": body])
            click(row, size: size, at: CGPoint(x: 160, y: size.height / 2))
            XCTAssertEqual(log.pressed, selecting ? 0 : 1, "selecting \(selecting)")
            XCTAssertEqual(log.toggled, selecting ? ["c1"] : [], "selecting \(selecting)")
        }
    }

    @MainActor
    func testStandaloneBubblesIncludeTheAvatarOnBothSides() throws {
        for own in [false, true] {
            let row = MessageBubbleView(message: message(FlareTextContent("hello"), self: own), currentUserId: "me")
            XCTAssertEqual(try row.inspect().findAll(AvatarView.self).count, 1)
        }
    }

    /// A card is one surface: no bubble fill is drawn around an outgoing card, while an outgoing text sits on it.
    @MainActor
    func testAnOutgoingCardHasNoBubbleAroundIt() throws {
        let colors = FlareColors.of(.light, brand: .violet)
        func countsOutgoingFill<V: View>(_ view: V) throws -> Int {
            let renderer = ImageRenderer(content: view.frame(width: 390).environment(\.colorScheme, .light))
            renderer.scale = 1
            let image = try XCTUnwrap(renderer.cgImage)
            let fill = RedPacketPalette.rgb(colors.messageOutgoingBackground)
            let data = try XCTUnwrap(image.dataProvider?.data) as Data
            let bytesPerPixel = image.bitsPerPixel / 8
            var hits = 0
            for y in 0..<image.height {
                for x in 0..<image.width {
                    let i = y * image.bytesPerRow + x * bytesPerPixel
                    let (r, g, b) = (Double(data[i]) / 255, Double(data[i + 1]) / 255, Double(data[i + 2]) / 255)
                    if abs(r - fill.r) < 0.02, abs(g - fill.g) < 0.02, abs(b - fill.b) < 0.02 { hits += 1 }
                }
            }
            return hits
        }
        let plugin: FlareContentBuilder = { _, _ in
            AnyView(PluginView(view: PluginViewModel(available: true, title: "周五团建去哪儿？",
                                                     blocks: [.note(PluginNoteBlock(text: "n"))])))
        }
        // Isolate the surface: the outgoing avatar's initials may use the same violet as the bubble.
        func isolated(_ content: FlareMessageContent) -> MessageBubbleView {
            let row = message(content)
            let presentation = messageRowPresentation(message: row, currentUserId: "me", groupConversation: false,
                                                       showSelfAvatar: false)
            return MessageBubbleView(message: row, currentUserId: "me", rowPresentation: presentation)
        }
        let card = isolated(FlareGenericContent(contentType: "custom", label: "P"))
            .flareContentRenderers(["custom": plugin])
        let text = isolated(FlareTextContent("hello there"))
        XCTAssertEqual(try countsOutgoingFill(card), 0, "no coloured bubble around the plugin card")
        XCTAssertGreaterThan(try countsOutgoingFill(text), 100, "control: a text bubble is filled")
    }
    #endif
}
