import Foundation

/// A directory contact.
public struct Contact: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: String?
    public let avatarLocalPath: String?
    public let signature: String?
    public let presence: FlarePresence?
    /// Explicit A-Z index letter; derived from name when nil.
    public let indexKey: String?
    /// The person's public Flare ID (the handle they chose), shown by ContactDetail and ProfileCard only when
    /// set. Never pass the internal account id (`id`) here: it is not shown.
    public let flareId: String?
    /// Optional profile detail — surfaced by ContactDetail / ProfileCard.
    public let remark: String?
    public let region: String?
    public let phone: String?
    public let tags: [String]

    public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, signature: String? = nil,
                presence: FlarePresence? = nil, indexKey: String? = nil, flareId: String? = nil,
                remark: String? = nil, region: String? = nil, phone: String? = nil, tags: [String] = []) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.signature = signature
        self.presence = presence; self.indexKey = indexKey; self.flareId = flareId
        self.remark = remark; self.region = region; self.phone = phone; self.tags = tags
    }
}

/// One participant in a group (multi-party) call.
public struct CallParticipant: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: String?
    public let muted: Bool
    public let cameraOff: Bool
    public let speaking: Bool
    public let isSelf: Bool
    /// Invited and not yet answered: the tile shows the avatar at half strength and `callCalling`.
    public let calling: Bool
    public init(id: String, name: String, avatarURL: String? = nil, muted: Bool = false,
                cameraOff: Bool = false, speaking: Bool = false, isSelf: Bool = false, calling: Bool = false) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.muted = muted
        self.cameraOff = cameraOff; self.speaking = speaking; self.isSelf = isSelf; self.calling = calling
    }
}

/// Whether a friend request came to the user or was sent by the user.
public enum FriendRequestDirection: String, Sendable {
    case incoming, outgoing
}

/// Only pending requests offer an answer or withdrawal.
public enum FlareFriendRequestStatus: Sendable, Equatable {
    case pending, accepted, rejected, cancelled, expired, unknown
}

public struct FriendRequest: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: String?
    public let avatarLocalPath: String?
    public let message: String?
    /// Incoming requests are accepted or declined; outgoing ones wait (and can be withdrawn).
    public let direction: FriendRequestDirection
    public let status: FlareFriendRequestStatus
    /// Where the request came from, worded by the host ("Added from a contact card, shared by X"): its own line under
    /// the message, never on the message's line.
    public let source: String?
    /// The other person (the applicant of an incoming request, the target of an outgoing one), so a host can open
    /// their profile from the row; nil when the host does not know it.
    public let userId: String?
    public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, message: String? = nil,
                direction: FriendRequestDirection = .incoming, source: String? = nil, userId: String? = nil,
                status: FlareFriendRequestStatus = .pending) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.message = message
        self.direction = direction; self.source = source; self.userId = userId
        self.status = status
    }
}

public struct GroupSummary: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: String?
    public let avatarLocalPath: String?
    public let memberCount: Int
    public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, memberCount: Int = 0) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.memberCount = memberCount
    }
}

public struct UserProfile: Sendable {
    public let id: String
    public let name: String
    public let avatarURL: String?
    public let avatarLocalPath: String?
    public let signature: String?
    public let flareId: String?
    public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, signature: String? = nil, flareId: String? = nil) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.signature = signature; self.flareId = flareId
    }
}

/// What a settings row *is*, which decides what it announces and whether it can be operated
/// (FR-084, the Vue contract `FlareSettingKind`):
/// - `navigation`: opens a page or a picker — a button with a chevron;
/// - `toggle`: a switch;
/// - `select`: a one-of-many choice with a check when selected;
/// - `action`: runs in place (clear history, mark unread, sign out) — a button, no chevron, `danger`
///   for a destructive one;
/// - `value`: read-only information — not a control at all: no button, no chevron, taps do nothing,
///   and assistive technology reads "label, detail" as one element.
public enum FlareSettingKind: Sendable { case navigation, toggle, action, select, value }

public struct FlareSettingsItem: Identifiable, Sendable {
    public var id: String { key }
    public let key: String
    public let label: String
    /// Semantic kit icon name (``flareIconNames``), drawn through ``flareIconNameOrFallback(_:)``: an unknown
    /// name draws the `plugin` glyph, an empty one no icon.
    public let icon: String?
    /// Optional second line below the label. The trailing detail remains separate.
    public let sub: String?
    public let tile: FlareTileTone?
    public let kind: FlareSettingKind
    public var value: Bool
    public let detail: String?
    public let disabled: Bool
    public let danger: Bool
    /// A red dot before the chevron: something here is new (an update waiting in About). A toggle row draws none.
    public let badge: Bool
    /// A count takes the dot's place when positive or when the server reports more.
    /// Toggle rows reserve their trailing space for the switch.
    public let badgeCount: Int?
    public let badgeMore: Bool
    /// A short warning tag before the chevron (「需更新」 on a plugin entry this build cannot open yet). It is words,
    /// read with the row; a toggle row draws none.
    public let tag: String?
    /// The row is the one shown or in use now (Vue `current`): the selected ground, its label in the primary colour
    /// and semibold, read as selected. A host marks it; the row's taps are unchanged.
    public var current: Bool
    public init(key: String, label: String, icon: String? = nil,
                kind: FlareSettingKind = .navigation, value: Bool = false, detail: String? = nil,
                disabled: Bool = false, danger: Bool = false, badge: Bool = false, badgeCount: Int? = nil,
                badgeMore: Bool = false, tag: String? = nil, current: Bool = false,
                sub: String? = nil, tile: FlareTileTone? = nil) {
        self.sub = sub; self.tile = tile
        self.key = key; self.label = label; self.icon = icon
        self.kind = kind; self.value = value; self.detail = detail
        self.disabled = disabled; self.danger = danger; self.badge = badge
        self.badgeCount = badgeCount; self.badgeMore = badgeMore; self.tag = tag
        self.current = current
    }
}

public struct FlareSettingsSection: Identifiable {
    public let id = UUID()
    public let title: String?
    public let items: [FlareSettingsItem]
    /// Draw an eight-point band before this group when it follows another section.
    public let separated: Bool
    /// A note under the group.
    public let footer: String?
    public init(title: String? = nil, items: [FlareSettingsItem], footer: String? = nil, separated: Bool = true) {
        self.separated = separated
        self.title = title; self.items = items; self.footer = footer
    }
}

public struct ReactionGroup: Identifiable, Sendable { public var id: String { emoji }; public let emoji: String; public let count: Int; public let reactedBySelf: Bool; public let users: [String]; public init(emoji: String, count: Int, reactedBySelf: Bool = false, users: [String] = []) { self.emoji = emoji; self.count = count; self.reactedBySelf = reactedBySelf; self.users = users } }
public struct MentionCandidate: Identifiable, Equatable, Sendable { public let id: String; public let name: String; public let avatarURL: String?; public let avatarLocalPath: String?; public let detail: String?; public let isEveryone: Bool; public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, detail: String? = nil, isEveryone: Bool = false) { self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.detail = detail; self.isEveryone = isEveryone } }
public struct QuickPhrase: Identifiable, Sendable { public let id: String; public let text: String; public init(id: String, text: String) { self.id = id; self.text = text } }
public struct QuickPhraseGroup: Identifiable, Sendable { public var id: String { key }; public let key: String; public let title: String; public let phrases: [QuickPhrase]; public init(key: String, title: String, phrases: [QuickPhrase] = []) { self.key = key; self.title = title; self.phrases = phrases } }
public enum SearchResultKind: String, Sendable { case contact, group, message, service }
public struct SearchResultItem: Identifiable, Sendable {
    public let id: String
    public let kind: SearchResultKind
    public let title: String
    public let subtitle: String?
    public let avatarURL: String?
    public let avatarLocalPath: String?
    public let meta: String?
    public let icon: String?

    public init(id: String, kind: SearchResultKind, title: String, subtitle: String? = nil,
                avatarURL: String? = nil, avatarLocalPath: String? = nil, meta: String? = nil, icon: String? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.avatarURL = avatarURL
        self.avatarLocalPath = avatarLocalPath
        self.meta = meta
        self.icon = icon
    }
}
/// `total` is the match count when the list is truncated and the host knows it; `hasMore` says the list is
/// truncated when it does not (a search that takes a limit and returns no count). `total` wins.
public struct SearchResultGroup: Identifiable, Sendable { public var id: String { kind.rawValue }; public let kind: SearchResultKind; public let label: String; public let items: [SearchResultItem]; public let total: Int?; public let hasMore: Bool; public init(kind: SearchResultKind, label: String, items: [SearchResultItem] = [], total: Int? = nil, hasMore: Bool = false) { self.kind = kind; self.label = label; self.items = items; self.total = total; self.hasMore = hasMore }
    /// The truncated group's last row, or nil when the list is whole: the counted "查看全部 N" when the total is known, "查看更多" otherwise.
    func moreText(_ strings: FlareStrings) -> String? {
        if let total, total > items.count { return strings.viewAll(total) }
        return hasMore ? strings.searchViewMore : nil
    }
}

public struct ForwardTarget: Identifiable, Sendable { public let id: String; public let name: String; public let avatarURL: String?; public let avatarLocalPath: String?; public let subtitle: String?; public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, subtitle: String? = nil) { self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.subtitle = subtitle } }

public struct SlashCommand: Identifiable, Sendable { public var id: String { command }; public let command: String; public let description: String?; public let hint: String?; public init(command: String, description: String? = nil, hint: String? = nil) { self.command = command; self.description = description; self.hint = hint } }

public struct GridImage: Identifiable, Sendable { public let id = UUID(); public let url: String?; public let alt: String?; public init(url: String? = nil, alt: String? = nil) { self.url = url; self.alt = alt } }
public struct WallpaperOption: Identifiable, Sendable { public let id: String; public let color: String?; public let imageURL: String?; public let label: String?; public init(id: String, color: String? = nil, imageURL: String? = nil, label: String? = nil) { self.id = id; self.color = color; self.imageURL = imageURL; self.label = label } }

public struct EmojiCategory: Identifiable, Sendable { public var id: String { key }; public let key: String; public let label: String; public let symbol: String?; public let emojis: [String]; public init(key: String, label: String, symbol: String? = nil, emojis: [String] = []) { self.key = key; self.label = label; self.symbol = symbol; self.emojis = emojis } }
public struct StickerItem: Identifiable, Sendable { public let id: String; public let url: String?; public let placeholder: String?; public init(id: String, url: String? = nil, placeholder: String? = nil) { self.id = id; self.url = url; self.placeholder = placeholder } }
public struct StickerPack: Identifiable, Sendable { public var id: String { key }; public let key: String; public let label: String; public let coverURL: String?; public let coverEmoji: String?; public let stickers: [StickerItem]; public init(key: String, label: String, coverURL: String? = nil, coverEmoji: String? = nil, stickers: [StickerItem] = []) { self.key = key; self.label = label; self.coverURL = coverURL; self.coverEmoji = coverEmoji; self.stickers = stickers } }

// MARK: - Moments

public struct MomentAuthor: Identifiable, Sendable { public let id: String; public let name: String; public let avatarURL: String?; public let avatarLocalPath: String?; public init(id: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil) { self.id = id; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath } }
public struct MomentLike: Identifiable, Sendable { public let id: String; public let name: String; public init(id: String, name: String) { self.id = id; self.name = name } }
public struct MomentComment: Identifiable, Sendable { public let id: String; public let author: MomentAuthor; public let text: String; public let replyToName: String?; public let time: String?; public init(id: String, author: MomentAuthor, text: String, replyToName: String? = nil, time: String? = nil) { self.id = id; self.author = author; self.text = text; self.replyToName = replyToName; self.time = time } }
public struct Moment: Identifiable, Sendable { public let id: String; public let author: MomentAuthor; public let text: String?; public let images: [GridImage]; public let location: String?; public let time: String?; public let likes: [MomentLike]; public let comments: [MomentComment]; public let likedBySelf: Bool; public init(id: String, author: MomentAuthor, text: String? = nil, images: [GridImage] = [], location: String? = nil, time: String? = nil, likes: [MomentLike] = [], comments: [MomentComment] = [], likedBySelf: Bool = false) { self.id = id; self.author = author; self.text = text; self.images = images; self.location = location; self.time = time; self.likes = likes; self.comments = comments; self.likedBySelf = likedBySelf } }

// MARK: - Form / control models

/// 中性的低强度动作:配在主按钮旁边的那个「出口」。和 text 的唯一区别是不用品牌色 —— 两个都用紫色就分不出主次;和 ghost 的区别是没有那圈 40% 品牌色描边。内距走尺寸类而不是像 text 那样压成固定值,这样它和配对的主按钮同字数时同宽。
public enum FlareButtonVariant: Sendable { case primary, secondary, ghost, danger, text, quiet }
public enum FlareControlSize: Sendable { case sm, md, lg }
public struct FlareSelectOption: Identifiable, Sendable {
    public var id: String { value }
    public let value: String
    public let label: String
    public let disabled: Bool
    public let description: String?

    public init(value: String, label: String, disabled: Bool = false, description: String? = nil) {
        self.value = value
        self.label = label
        self.disabled = disabled
        self.description = description
    }
}

/// A minimal contact reference — enough to render a row (avatar + name).
///
/// Deliberately smaller than `Contact`: visibility lists and match results come
/// from endpoints that return identity only, not the full profile.
public struct ContactBrief: Identifiable, Sendable {
    public let userId: String
    public let displayName: String
    public let avatarURL: String?
    public let avatarLocalPath: String?

    public var id: String { userId }

    public init(userId: String, displayName: String, avatarURL: String? = nil, avatarLocalPath: String? = nil) {
        self.userId = userId; self.displayName = displayName; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath
    }
}

/// One hit from a contact-book match.
public struct MatchedContact: Identifiable, Sendable {
    public let userId: String
    public let displayName: String
    public let avatarURL: String?
    public let avatarLocalPath: String?
    /// The phone/email that matched. Echoed on the row because the display name
    /// is a nickname the user may not recognise from their address book.
    public let matchedBy: String
    /// Already a friend → offer 发消息 instead of 添加.
    public let alreadyFriend: Bool

    public var id: String { userId }

    public init(userId: String, displayName: String, avatarURL: String? = nil, avatarLocalPath: String? = nil,
                matchedBy: String, alreadyFriend: Bool = false) {
        self.userId = userId; self.displayName = displayName; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath
        self.matchedBy = matchedBy; self.alreadyFriend = alreadyFriend
    }
}

/// Which direction a Moments visibility rule points.
///
/// The two are opposites and setting the wrong one has privacy consequences,
/// so views must never share wording between them.
public enum MomentsVisibilityRuleKind: Sendable {
    /// Hide my moments from this person.
    case hideFrom
    /// Do not show me this person's moments.
    case mute
}
