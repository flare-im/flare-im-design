import Foundation

/// One permitted message action. Its stable id determines its position on
/// both input surfaces via ``flareLayoutMessageMenu(_:)``.
public struct FlareMessageMenuEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    /// Semantic kit icon name (``flareIconNames``).
    public let icon: String
    public let enabled: Bool

    public init(id: String, label: String, icon: String, enabled: Bool = true) {
        self.id = id
        self.label = label
        self.icon = icon
        self.enabled = enabled
    }
}

/// What can be done with one message right now: the `can*` flags of the core's action
/// availability (`domain::message_actions`), under the core's names. The host asks the core
/// and hands the answer to `MessageActionSheetView`, which turns it into the standard actions.
public struct FlareMessageActionAvailability: Equatable, Sendable {
    public var canReply: Bool
    public var canForward: Bool
    public var canCopy: Bool
    public var canEdit: Bool
    public var canDelete: Bool
    public var canRecall: Bool
    public var canPin: Bool
    public var canUnpin: Bool
    public var canReact: Bool
    public var canMultiSelect: Bool
    public var canSave: Bool
    public var canResend: Bool

    public init(canReply: Bool = false, canForward: Bool = false, canCopy: Bool = false,
                canEdit: Bool = false, canDelete: Bool = false, canRecall: Bool = false,
                canPin: Bool = false, canUnpin: Bool = false, canReact: Bool = false,
                canMultiSelect: Bool = false, canSave: Bool = false, canResend: Bool = false) {
        self.canReply = canReply; self.canForward = canForward; self.canCopy = canCopy
        self.canEdit = canEdit; self.canDelete = canDelete; self.canRecall = canRecall
        self.canPin = canPin; self.canUnpin = canUnpin; self.canReact = canReact
        self.canMultiSelect = canMultiSelect; self.canSave = canSave; self.canResend = canResend
    }

    /// The core's answer as the SDK returns it (camelCase JSON); a flag that is not `true` is off.
    public init(json: [String: Any]) {
        func flag(_ key: String) -> Bool { json[key] as? Bool == true }
        self.init(canReply: flag("canReply"), canForward: flag("canForward"), canCopy: flag("canCopy"),
                  canEdit: flag("canEdit"), canDelete: flag("canDelete"), canRecall: flag("canRecall"),
                  canPin: flag("canPin"), canUnpin: flag("canUnpin"), canReact: flag("canReact"),
                  canMultiSelect: flag("canMultiSelect"), canSave: flag("canSave"), canResend: flag("canResend"))
    }
}

/// Quick reactions the sheet offers when the host passes none; the same set on every platform.
public let flareQuickReactions = ["👍", "❤️", "😂", "😮", "😢", "🎉"]

/// The text a message body can put on the clipboard: a text body's own text, or the core's plain text of a
/// rich-text body; nil when there is none.
///
/// Copy requires both this text and `canCopy`: a placeholder in the core preview
/// can otherwise make a media message appear to have copyable text.
public func flareCopyableText(_ content: FlareMessageContent?) -> String? {
    let text: String
    switch content {
    case let body as FlareTextContent: text = body.text
    case let rich as FlareRichTextContent: text = rich.plainText
    case let card as FlareCardContent where !card.titleIsFallback &&
        card.title.trimmingCharacters(in: .whitespacesAndNewlines) != card.userId:
        text = card.title
    case let card as FlareLinkCardContent where card.title.trimmingCharacters(in: .whitespacesAndNewlines) != card.url:
        text = card.title
    case let announcement as FlareAnnouncementContent: text = announcement.title
    default: return nil
    }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : text
}

/// The standard actions allowed by the core and supported by the host.
/// A local copy changes save to locate. An absent body cannot be copied.
public func messageMenuActions(_ availability: FlareMessageActionAvailability, strings: FlareStrings,
                               hidden: Set<String> = [],
                               content: FlareMessageContent? = nil,
                               mediaSaved: Bool = false) -> [FlareMessageMenuEntry] {
    let a = availability
    let copyable = flareCopyableText(content) != nil
    let copyTitle = content is FlareCardContent || content is FlareLinkCardContent || content is FlareAnnouncementContent
    let canEdit = a.canEdit && ((content as? FlareRichTextContent)?.hasEditableSource ?? true)
    let candidates: [(Bool, String, String, String)] = [
        (a.canReply, "reply", strings.messageActionReply, "reply"),
        (a.canForward, "forward", strings.messageActionForward, "forward"),
        (a.canRecall, "recall", strings.messageActionRecall, "recall"),
        (a.canResend, "resend", strings.messageActionResend, "refresh"),
        (a.canMultiSelect, "multiSelect", strings.messageActionMultiSelect, "multi-select"),
        (a.canDelete, "mark", strings.messageActionMark, "mark"),
        (a.canPin, "pin", strings.messageActionPin, "pin"),
        (a.canPin, "pinSelf", strings.messageActionPinSelf, "pin-self"),
        (a.canUnpin, "unpin", strings.messageActionUnpin, "unpin"),
        (a.canCopy && copyable, "copy", copyTitle ? strings.messageActionCopyTitle : strings.messageActionCopy, "copy"),
        (a.canMultiSelect, "preview", strings.messageActionPreview, "eye"),
        mediaSaved ? (a.canSave, "locate", strings.messageActionLocate, "folder")
            : (a.canSave, "save", strings.messageActionSave, "download"),
        (canEdit, "edit", strings.messageActionEdit, "edit"),
        (a.canDelete, "deleteSelf", strings.messageActionDeleteSelf, "delete"),
    ]
    return candidates.compactMap { allowed, id, label, icon in
        allowed && !hidden.contains(id)
            ? FlareMessageMenuEntry(id: id, label: label, icon: icon)
            : nil
    }
}

/// The host adds entries such as report or a plugin action. The sheet and
/// pointer menu both lay out the result with ``flareLayoutMessageMenu(_:)``.
public func messageMenuEntries(_ availability: FlareMessageActionAvailability, strings: FlareStrings,
                               hidden: Set<String> = [], extra: [FlareMessageMenuEntry] = [],
                               content: FlareMessageContent? = nil, mediaSaved: Bool = false) -> [FlareMessageMenuEntry] {
    messageMenuActions(availability, strings: strings, hidden: hidden, content: content, mediaSaved: mediaSaved) + extra
}
