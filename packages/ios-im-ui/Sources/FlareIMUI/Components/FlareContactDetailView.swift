import SwiftUI

/// Localizable copy for ``FlareContactDetail``. Defaults are Chinese (Feishu-style).
public struct FlareContactDetailLabels: Sendable {
    public var message: String?
    public var voice: String?
    public var video: String?
    public var block: String?
    public var remove: String?
    public var more: String?

    public init(message: String? = nil, voice: String? = nil, video: String? = nil,
                block: String? = nil, remove: String? = nil, more: String? = nil) {
        self.message = message; self.voice = voice
        self.video = video; self.block = block; self.remove = remove; self.more = more
    }
}

public extension FlareContactDetailLabels {
    /// Every label filled in: an explicit label wins, otherwise the `flareStrings` provider.
    struct Resolved: Sendable {
        public let message: String
        public let voice: String
        public let video: String
        public let block: String
        public let remove: String
        public let more: String
    }
    func resolve(_ strings: FlareStrings) -> Resolved {
        Resolved(
            message: message ?? strings.sendMessage,
            voice: voice ?? strings.contactDetailVoice,
            video: video ?? strings.contactDetailVideo,
            block: block ?? strings.contactDetailBlock,
            remove: remove ?? strings.contactDetailRemove,
            more: more ?? strings.more
        )
    }
}

/// Supply onRemarkAndTags to open the host's editor. A standalone friend's page
/// has onBack. Embedded profiles share the surrounding page's navigation.
public struct FlareContactDetail: View {
    private let contact: Contact
    /// Host-provided status and attribution, separate from the person's own signature.
    private let contextLines: [String]
    @ScaledMetric(relativeTo: .subheadline) private var contextSize = FlareSizes.fontSizeMd
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    private let labels: FlareContactDetailLabels
    private let onMessage: (() -> Void)?
    private let onCall: (() -> Void)?
    private let onVideo: (() -> Void)?
    private let onRemarkAndTags: (() -> Void)?
    private let onBack: (() -> Void)?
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
    private let after: AnyView?
    @Environment(\.flareAppStrings) private var app

    public init(contact: Contact, contextLines: [String] = [], onBack: (() -> Void)? = nil,
                labels: FlareContactDetailLabels = FlareContactDetailLabels(),
                onMessage: (() -> Void)? = nil, onCall: (() -> Void)? = nil, onVideo: (() -> Void)? = nil,
                onRemarkAndTags: (() -> Void)? = nil, onBlock: (() -> Void)? = nil, onRemove: (() -> Void)? = nil,
                profileLinks: [FlareSettingsItem] = [],
                extraActions: [FlareDetailExtraAction] = [], onExtraAction: ((String) -> Void)? = nil,
                primaryActionLabel: String? = nil, onPrimaryAction: (() -> Void)? = nil,
                primaryActionBusy: Bool = false, after: AnyView? = nil) {
        self.contact = contact; self.onBack = onBack; self.labels = labels
        self.contextLines = contextLines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self.onMessage = onMessage; self.onCall = onCall; self.onVideo = onVideo
        self.onRemarkAndTags = onRemarkAndTags; self.onBlock = onBlock; self.onRemove = onRemove
        self.profileLinks = onExtraAction == nil ? [] : profileLinks.filter {
            $0.kind == .navigation && !$0.danger && $0.key != "remarkAndTags"
        }
        self.extraActions = extraActions
        self.onExtraAction = onExtraAction
        self.primaryActionLabel = primaryActionLabel; self.onPrimaryAction = onPrimaryAction
        self.primaryActionBusy = primaryActionBusy
        self.after = after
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

    var rows: [FlareSettingsItem] {
        guard onRemarkAndTags != nil else { return profileLinks }
        return [FlareSettingsItem(key: "remarkAndTags", label: app.contactDetailRemarkAndTags, icon: "edit")] + profileLinks
    }

    public var body: some View {
        if let onBack {
            // A pushed profile has no decision to make before leaving. Calling
            // dismiss at the start of the swipe would prevent cancellation.
            profile.modifier(FlareScreenHeaderModifier(
                title: app.contactDetailFriendTitle, onBack: onBack, backDisabled: false,
                actions: moreMenu, interceptsBack: false))
        } else {
            profile.overlay(alignment: .topTrailing) {
                moreMenu.padding(.trailing, FlareSizes.spacingMd)
            }
        }
    }

    @ViewBuilder private var moreMenu: some View {
        if !moreItems.isEmpty {
            ActionMenuView(items: moreItems, accessibilityLabel: copy.more, onSelect: selectMore) {
                FlareHeaderIconLabel("more")
            }
        }
    }

    private var profile: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let intents = Self.intents(primary: addingContact, message: onMessage != nil, call: onCall != nil, video: onVideo != nil)
        return ScrollView {
            VStack(spacing: 0) {
                hero(colors)
                if !rows.isEmpty {
                    SettingsListView(sections: [.init(items: rows)], onSelect: { item in
                        if item.key == "remarkAndTags" { onRemarkAndTags?() }
                        else { onExtraAction?(item.key) }
                    }, scrollable: false)
                }
                if !intents.isEmpty { actions(intents) }
                if let after { after.padding(.top, FlareSizes.spacingSm) }
            }
            .padding(.bottom, FlareSizes.spacingLg)
            .frame(maxWidth: FlareSizes.readableWidth)
        }
        .background(colors.bgPrimary.ignoresSafeArea())
    }

    private func hero(_ colors: FlareColors) -> some View {
        let title = FlareTextRoles.stateTitle
        let body = FlareTextRoles.body
        return VStack(spacing: FlareSizes.spacingSm) {
            VStack(spacing: FlareSizes.spacing2xs) {
                AvatarView(userId: contact.id, displayName: contact.name, avatarURL: contact.avatarURL,
                           localPath: contact.avatarLocalPath, size: 86, presence: contact.presence)
                Text(contact.name).font(title.font(scaledBy: scale)).foregroundColor(colors.textPrimary)
                    .frame(minHeight: ceil(title.fontSize * title.lineHeight * scale))
            }
            if let handle = contact.flareId?.trimmingCharacters(in: .whitespacesAndNewlines), !handle.isEmpty {
                Text("\(app.authAccountLabel)　\(handle)")
                    .font(body.font(scaledBy: scale)).foregroundColor(colors.textSecondary)
                    .frame(minHeight: ceil(body.fontSize * FlareSizes.lineHeightRelaxed * scale))
            }
            if let signature = contact.signature, !signature.isEmpty {
                Text(signature).font(body.font(scaledBy: scale)).foregroundColor(colors.textSecondary)
            }
            ForEach(contextLines.indices, id: \.self) { index in
                Text(contextLines[index])
                    .font(.system(size: contextSize)).foregroundColor(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, FlareSizes.controlPadXMd)
        .padding(.top, FlareSizes.spacingXl)
        .padding(.bottom, FlareSizes.spacingLg)
        .frame(maxWidth: .infinity)
    }

    private func actions(_ intents: [Intent]) -> some View {
        let lead = Self.primaryIntent(in: intents)
        return VStack(spacing: FlareSizes.spacingLg) {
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
        .padding(FlareSizes.controlPadXMd)
    }

    private func actionButton(_ label: String, _ icon: String?, _ action: (() -> Void)?,
                              primary: Bool = false, busy: Bool = false) -> some View {
        ButtonView(label: label, variant: primary ? .primary : .secondary, loading: busy,
                   block: true, icon: icon, appearance: .pageAction, maintainTouchTarget: true, action: action)
    }

    var moreItems: [FlareActionItem] {
        var items: [FlareActionItem] = []
        if onExtraAction != nil {
            items += extraActions.map {
                FlareActionItem(id: "extra." + $0.id, label: $0.label, icon: $0.icon, danger: $0.danger)
            }
        }
        if onBlock != nil {
            items.append(.init(id: "block", label: copy.block, icon: "block", group: "manage"))
        }
        if onRemove != nil {
            items.append(.init(id: "remove", label: copy.remove, icon: "delete", group: "manage", danger: true))
        }
        return items
    }

    private func selectMore(_ id: String) {
        switch id {
        case "block": onBlock?()
        case "remove": onRemove?()
        default:
            if let action = extraActions.first(where: { "extra." + $0.id == id }) {
                onExtraAction?(action.id)
            }
        }
    }
}
