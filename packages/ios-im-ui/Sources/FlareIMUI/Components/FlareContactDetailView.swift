import SwiftUI

/// Localizable copy for ``FlareContactDetail``. Defaults are Chinese (Feishu-style).
public struct FlareContactDetailLabels: Sendable {
    public var info: String?
    public var flareId: String?
    public var remark: String?
    public var description: String?
    public var star: String?
    public var notSet: String?
    public var message: String?
    public var voice: String?
    public var video: String?
    public var block: String?
    public var remove: String?
    public var more: String?

    public init(info: String? = nil, flareId: String? = nil, remark: String? = nil,
                description: String? = nil, star: String? = nil, notSet: String? = nil,
                message: String? = nil, voice: String? = nil, video: String? = nil,
                block: String? = nil, remove: String? = nil, more: String? = nil) {
        self.info = info; self.flareId = flareId; self.remark = remark; self.description = description
        self.star = star; self.notSet = notSet; self.message = message; self.voice = voice
        self.video = video; self.block = block; self.remove = remove; self.more = more
    }
}

public extension FlareContactDetailLabels {
    /// Every label filled in: an explicit label wins, otherwise the `flareStrings` provider.
    struct Resolved: Sendable {
        public let info: String
        public let flareId: String
        public let remark: String
        public let description: String
        public let star: String
        public let notSet: String
        public let message: String
        public let voice: String
        public let video: String
        public let block: String
        public let remove: String
        public let more: String
    }
    func resolve(_ strings: FlareStrings) -> Resolved {
        Resolved(
            info: info ?? strings.contactDetailInfo,
            flareId: flareId ?? strings.contactDetailFlareId,
            remark: remark ?? strings.contactDetailRemark,
            description: description ?? strings.contactDetailDescription,
            star: star ?? strings.contactDetailStar,
            notSet: notSet ?? strings.contactDetailNotSet,
            message: message ?? strings.sendMessage,
            voice: voice ?? strings.contactDetailVoice,
            video: video ?? strings.contactDetailVideo,
            block: block ?? strings.contactDetailBlock,
            remove: remove ?? strings.contactDetailRemove,
            more: more ?? strings.more
        )
    }
}

/// A friend's profile puts Message, the remark editor, the star toggle and the host's
/// non-destructive navigation links in the main area. More holds the description editor,
/// extra actions, block and remove. Both links and extras report their id to `onExtraAction`.
/// The host owns confirmations, editing and persistence. A stranger's `primaryActionLabel`
/// with `onPrimaryAction` leads the action row and keeps the host's supplementary actions
/// visible while the request is being sent.
public struct FlareContactDetail: View {
    private let contact: Contact
    /// Host-provided status and attribution, separate from the person's own signature.
    private let contextLines: [String]
    @ScaledMetric(relativeTo: .subheadline) private var contextSize = FlareSizes.fontSizeSm
    private let starred: Bool
    private let description: String
    private let labels: FlareContactDetailLabels
    private let onMessage: (() -> Void)?
    private let onCall: (() -> Void)?
    private let onVideo: (() -> Void)?
    private let onEditRemark: (() -> Void)?
    private let onEditDescription: (() -> Void)?
    private let onToggleStar: ((Bool) -> Void)?
    private let onBlock: (() -> Void)?
    private let onRemove: (() -> Void)?
    private let profileLinks: [FlareSettingsItem]
    private let extraActions: [FlareDetailExtraAction]
    private let onExtraAction: ((String) -> Void)?
    /// The page's primary action for someone who is not a contact yet, drawn first in the action row.
    private let primaryActionLabel: String?
    private let onPrimaryAction: (() -> Void)?
    /// The host is carrying out the primary action: that key spins and takes no taps; the others stay usable.
    private let primaryActionBusy: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    public init(contact: Contact, contextLines: [String] = [], starred: Bool = false, description: String = "",
                labels: FlareContactDetailLabels = FlareContactDetailLabels(),
                onMessage: (() -> Void)? = nil, onCall: (() -> Void)? = nil, onVideo: (() -> Void)? = nil,
                onEditRemark: (() -> Void)? = nil, onEditDescription: (() -> Void)? = nil,
                onToggleStar: ((Bool) -> Void)? = nil, onBlock: (() -> Void)? = nil, onRemove: (() -> Void)? = nil,
                profileLinks: [FlareSettingsItem] = [],
                extraActions: [FlareDetailExtraAction] = [], onExtraAction: ((String) -> Void)? = nil,
                primaryActionLabel: String? = nil, onPrimaryAction: (() -> Void)? = nil,
                primaryActionBusy: Bool = false) {
        self.contact = contact; self.starred = starred; self.description = description; self.labels = labels
        self.contextLines = contextLines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self.onMessage = onMessage; self.onCall = onCall; self.onVideo = onVideo
        self.onEditRemark = onEditRemark; self.onEditDescription = onEditDescription
        self.onToggleStar = onToggleStar; self.onBlock = onBlock; self.onRemove = onRemove
        self.profileLinks = onExtraAction == nil ? [] : profileLinks.filter { $0.kind == .navigation && !$0.danger }
        self.extraActions = extraActions
        self.onExtraAction = onExtraAction
        self.primaryActionLabel = primaryActionLabel; self.onPrimaryAction = onPrimaryAction
        self.primaryActionBusy = primaryActionBusy
    }

    private var copy: FlareContactDetailLabels.Resolved { labels.resolve(strings) }
    private var addingContact: Bool {
        Self.hasPrimaryAction(label: primaryActionLabel, handled: onPrimaryAction != nil)
    }

    /// An action the row offers: the host's primary action, message, voice or video.
    enum Intent: String, CaseIterable {
        case primary, message, call, video
    }

    /// The actions the row draws, in order: only those with a handler (the primary one also needs its label).
    static func intents(primary: Bool = false, message: Bool, call: Bool, video: Bool) -> [Intent] {
        Intent.allCases.filter { intent in
            switch intent {
            case .primary: return primary
            case .message: return message
            case .call: return call
            case .video: return video
            }
        }
    }

    /// The host's primary action is drawn: a label and a handler.
    static func hasPrimaryAction(label: String?, handled: Bool) -> Bool {
        handled && !(label ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The key the row draws in the primary style: the host's primary action when there is one, else Message.
    static func primaryIntent(in intents: [Intent]) -> Intent? {
        intents.contains(.primary) ? .primary : intents.contains(.message) ? .message : nil
    }

    /// The 资料 card's rows: the public Flare ID only when the contact has one (the account id is internal and
    /// never shown). The editable description lives in More. A read-only one appears here when set.
    static func infoItems(contact: Contact, description: String, starred: Bool, copy: FlareContactDetailLabels.Resolved,
                          editsRemark: Bool, editsDescription: Bool, togglesStar: Bool) -> [FlareSettingsItem] {
        var items: [FlareSettingsItem] = []
        if let flareId = contact.flareId, !flareId.isEmpty {
            items.append(FlareSettingsItem(key: "flareId", label: copy.flareId, icon: "id", kind: .value, detail: flareId))
        }
        let remark = contact.remark ?? ""
        if editsRemark || !remark.isEmpty {
            items.append(FlareSettingsItem(key: "remark", label: copy.remark, icon: "edit",
                                           kind: editsRemark ? .navigation : .value,
                                           detail: remark.isEmpty ? copy.notSet : remark))
        }
        if !editsDescription && !description.isEmpty {
            items.append(FlareSettingsItem(key: "description", label: copy.description, icon: "comment",
                                           kind: .value, detail: description))
        }
        if togglesStar {
            items.append(FlareSettingsItem(key: "star", label: copy.star, icon: "star", kind: .toggle, value: starred))
        }
        return items
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let intents = Self.intents(primary: addingContact, message: onMessage != nil, call: onCall != nil, video: onVideo != nil)
        let pinned = blocksLead && onEditRemark == nil && onToggleStar == nil && profileLinks.isEmpty
        ScrollView {
            VStack(spacing: FlareSizes.spacingSm) {
                hero(colors)
                if !pinned && !intents.isEmpty { actions(intents) }
                infoCard(colors, items: Self.infoItems(contact: contact, description: description, starred: starred, copy: copy,
                                                       editsRemark: onEditRemark != nil,
                                                       editsDescription: onEditDescription != nil,
                                                       togglesStar: onToggleStar != nil))
                if addingContact {
                    ForEach(extraActions) { action in
                        ButtonView(label: action.label, variant: action.danger ? .danger : .secondary,
                                   size: blocksLead ? .lg : .sm, disabled: onExtraAction == nil,
                                   block: true, maintainTouchTarget: true) {
                            onExtraAction?(action.id)
                        }
                        .padding(.horizontal, FlareSizes.spacingLg)
                    }
                }
            }
            .padding(.bottom, FlareSizes.spacingLg)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if pinned && !intents.isEmpty {
                actions(intents)
                    .padding(.vertical, FlareSizes.spacingSm)
                    .background(colors.bgPrimary)
            }
        }
        .background(colors.bgSecondary.ignoresSafeArea())
    }

    /// Vue `__hero`: the avatar, then name, presence and signature at its side, all from the leading edge.
    private func hero(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacing2md) {
            AvatarView(userId: contact.id, displayName: contact.name, avatarURL: contact.avatarURL,
                       size: FlareSizes.componentMeIdentityAvatarSize, presence: contact.presence)
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                HStack(spacing: FlareSizes.spacingSm) {
                    Text(contact.name)
                        .font(.system(size: FlareSizes.fontSizeXl, weight: .bold)).foregroundColor(colors.textPrimary)
                    if starred {
                        // A 16pt kit star after the name (Vue `__star`), read as 星标好友.
                        Image(systemName: flareIconSymbol("star"))
                            .font(.system(size: FlareSizes.fontSize2xl, weight: .semibold))
                            .foregroundColor(colors.primaryText)
                            .accessibilityLabel(copy.star)
                    }
                }
                ForEach(contextLines.indices, id: \.self) { index in
                    Text(contextLines[index])
                        .font(.system(size: contextSize)).foregroundColor(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let presence = contact.presence {
                    // The presence in words beside its dot (Vue `__presence`), only when it is known.
                    HStack(spacing: FlareSizes.spacing2xs) {
                        Circle().fill(AvatarView.presenceColor(colors, presence))
                            .frame(width: FlareSizes.spacingSm, height: FlareSizes.spacingSm)
                            .accessibilityHidden(true)
                        Text(Self.presenceText(presence, strings))
                            .font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textSecondary)
                    }
                }
                if let s = contact.signature, !s.isEmpty {
                    Text(s).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            let items = moreItems
            if !items.isEmpty {
                ActionMenuView(items: items, accessibilityLabel: copy.more, onSelect: selectMore) {
                    MoreLabel(title: copy.more, color: colors.primaryText)
                }
            }
        }
        .padding(.horizontal, FlareSizes.spacingMd)
        .padding(.top, FlareSizes.spacingLg)
        .padding(.bottom, FlareSizes.spacingSm)
    }

    /// The lead action fills its row on the phone (Vue `block` outside the detail layout).
    private var blocksLead: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    static func presenceText(_ presence: FlarePresence, _ strings: FlareStrings) -> String {
        switch presence {
        case .online: return strings.presenceOnline
        case .offline: return strings.presenceOffline
        case .busy: return strings.presenceBusy
        case .away: return strings.presenceAway
        }
    }

    private func actions(_ intents: [Intent]) -> some View {
        let lead = Self.primaryIntent(in: intents)
        return FlareFlowLayout(spacing: FlareSizes.spacing2sm, lineSpacing: FlareSizes.spacing2sm,
                               alignment: .leading, constrainSubviews: true) {
            ForEach(intents, id: \.self) { intent in
                switch intent {
                case .primary:
                    actionButton(primaryActionLabel ?? "", "person-add", onPrimaryAction,
                                 primary: true, busy: primaryActionBusy)
                case .message: actionButton(copy.message, nil, onMessage, primary: lead == .message)
                case .call: actionButton(copy.voice, "phone", onCall)
                case .video: actionButton(copy.video, "video", onVideo)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, FlareSizes.spacingMd)
    }

    private func actionButton(_ label: String, _ icon: String?, _ action: (() -> Void)?,
                              primary: Bool = false, busy: Bool = false) -> some View {
        ButtonView(label: label, variant: primary ? .primary : .secondary, size: blocksLead ? .lg : .sm, loading: busy,
                   block: primary && blocksLead, icon: icon, maintainTouchTarget: true, action: action)
    }

    /// The 资料 card; nothing at all when it has no rows.
    @ViewBuilder
    private func infoCard(_ colors: FlareColors, items: [FlareSettingsItem]) -> some View {
        if !items.isEmpty || !profileLinks.isEmpty {
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                Text(copy.info).font(.system(size: FlareSizes.fontSizeSm, weight: .medium))
                    .foregroundColor(colors.textSecondary).padding(.horizontal, FlareSizes.spacingLg)
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                        if i > 0 { Divider().overlay(colors.borderSecondary) }
                        // A value row is not a control: it gets no select handler.
                        FlareSettingsRow(item: item, onToggle: { it, on in if it.key == "star" { onToggleStar?(on) } },
                                         onSelect: item.kind == .navigation ? { it in
                            if it.key == "remark" { onEditRemark?() }
                        } : nil)
                        .padding(.horizontal, FlareSizes.spacingLg)
                        .frame(minHeight: FlareSizes.touchTarget)
                    }
                    ForEach(Array(profileLinks.enumerated()), id: \.element.id) { i, link in
                        if !items.isEmpty || i > 0 { Divider().overlay(colors.borderSecondary) }
                        FlareSettingsRow(item: link, onSelect: { onExtraAction?($0.key) })
                            .padding(.horizontal, FlareSizes.spacingLg)
                            .frame(minHeight: FlareSizes.touchTarget)
                    }
                }
                .flareGroupedCard(colors, dark: scheme == .dark)
                .padding(.horizontal, FlareSizes.spacingMd)
            }
        }
    }

    struct MoreLabel: View {
        let title: String
        let color: Color

        var body: some View {
            Text(title)
                .font(.system(size: FlareSizes.fontSizeLg, weight: .medium))
                .foregroundColor(color)
                .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin)
                .contentShape(Rectangle())
        }
    }

    var moreItems: [FlareActionItem] {
        var items: [FlareActionItem] = []
        if onEditDescription != nil {
            items.append(.init(id: "description", label: copy.description, icon: "comment"))
        }
        if !addingContact && onExtraAction != nil {
            items += extraActions.map {
                FlareActionItem(id: "extra." + $0.id, label: $0.label, danger: $0.danger)
            }
        }
        if onBlock != nil {
            items.append(.init(id: "block", label: copy.block, icon: "block", group: "danger", danger: true))
        }
        if onRemove != nil {
            items.append(.init(id: "remove", label: copy.remove, icon: "delete", group: "danger", danger: true))
        }
        return items
    }

    private func selectMore(_ id: String) {
        switch id {
        case "description": onEditDescription?()
        case "block": onBlock?()
        case "remove": onRemove?()
        default:
            if let action = extraActions.first(where: { "extra." + $0.id == id }) {
                onExtraAction?(action.id)
            }
        }
    }
}
