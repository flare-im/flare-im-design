import SwiftUI

/// Profile identity and navigation. Spec: Profile/ProfilePanel (`ProfilePanelView`).
///
/// The identity and QR are separate controls. A sidebar omits the avatar and keeps
/// the identity fixed while the service and record groups scroll.
public struct ProfilePanelView: View {
    private let user: UserProfile
    private let entries: [FlareSettingsItem]?
    private let sections: [FlareSettingsSection]?
    /// Displayed in tertiary text on the phone when the viewer has no bio.
    private let signaturePlaceholder: String?
    private let identityActionLabel: String?
    /// An optional loading or error view replaces just the identity controls,
    /// keeping the service and settings entries available.
    private let identity: AnyView?
    private let onEdit: (() -> Void)?
    private let onQr: (() -> Void)?
    private let onEntry: ((FlareSettingsItem) -> Void)?
    private let onToggle: ((FlareSettingsItem, Bool) -> Void)?
    private let layout: FlareProfilePanelLayout
    private let services: MeServicesView?
    private let scrollToTop: Int
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareControlMetrics) private var controls

    /// Panel entries built from host-overridable copy.
    public static func entries(for strings: FlareStrings) -> [FlareSettingsItem] {
        [
            FlareSettingsItem(key: "favorites", label: strings.favorites, icon: "star"),
            FlareSettingsItem(key: "moments", label: strings.moments, icon: "moments"),
            FlareSettingsItem(key: "settings", label: strings.settings, icon: "settings"),
        ]
    }

    /// Entries with the kit's built-in copy. Prefer leaving `entries` unset so the view
    /// resolves them from the environment instead.
    public static let defaultEntries: [FlareSettingsItem] = entries(for: FlareStrings())

    public init(user: UserProfile,
                entries: [FlareSettingsItem]? = nil,
                sections: [FlareSettingsSection]? = nil,
                signaturePlaceholder: String? = nil,
                identityActionLabel: String? = nil,
                identity: AnyView? = nil,
                onEdit: (() -> Void)? = nil, onQr: (() -> Void)? = nil,
                onEntry: ((FlareSettingsItem) -> Void)? = nil,
                onToggle: ((FlareSettingsItem, Bool) -> Void)? = nil,
                layout: FlareProfilePanelLayout = .page,
                services: MeServicesView? = nil, scrollToTop: Int = 0) {
        self.user = user
        self.entries = entries
        self.sections = sections
        self.signaturePlaceholder = signaturePlaceholder
        self.identityActionLabel = identityActionLabel
        self.identity = identity
        self.onEdit = onEdit; self.onQr = onQr; self.onEntry = onEntry; self.onToggle = onToggle
        self.layout = layout
        self.services = services
        self.scrollToTop = scrollToTop
    }

    public var body: some View {
        VStack(spacing: 0) {
            if let identity { identity } else { header }
            if layout == .sidebar {
                // The identity stays put while the groups scroll.
                ScrollViewReader { proxy in
                    ScrollView { groups.id("profile-entries") }
                        .onChange(of: scrollToTop) { _ in proxy.scrollTo("profile-entries", anchor: .top) }
                }
            } else {
                groups
            }
        }
    }

    private var groups: some View {
        let sections = self.sections ?? [FlareSettingsSection(items: entries ?? Self.entries(for: strings))]
        return VStack(spacing: 0) {
            if let services {
                FlareSectionBand().padding(.bottom, FlareSizes.spacingXs)
                services
            }
            ForEach(sections) { section in
                FlareSectionBand().padding(.bottom, FlareSizes.spacingXs)
                SettingsListView(sections: [section], onToggle: onToggle, onSelect: onEntry, scrollable: false)
            }
        }
    }

    private var header: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        return HStack(spacing: .zero) {
            identityRow(colors)
            if let onQr {
                let metrics = FlareControlMetrics(phone: controls.phone && layout == .page, compact: layout == .page)
                let target = metrics.headerKey
                Button(action: onQr) {
                    IconView("qr", size: metrics.glyph, color: colors.textPrimary)
                        .frame(minWidth: target.width, minHeight: target.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.myQrCode)
            }
        }
        .padding(.trailing, FlareSizes.spacingXs)
        .background(colors.bgPrimary)
    }

    @ViewBuilder
    private func identityRow(_ colors: FlareColors) -> some View {
        let sidebar = layout == .sidebar
        let bio = user.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let content = HStack(spacing: FlareSizes.spacing2md) {
            if !sidebar {
                AvatarView(userId: user.id, displayName: user.name, avatarURL: user.avatarURL, localPath: user.avatarLocalPath, size: Self.avatarSize)
            }
            VStack(alignment: .leading, spacing: .zero) {
                Text(user.name)
                    .font(.system(size: sidebar ? FlareTextRoles.subPageTitleMobile.fontSize : FlareSizes.fontSize5xl,
                                  weight: .bold))
                    .foregroundColor(colors.textPrimary)
                    .lineLimit(2)
                if let id = user.flareId?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty {
                    Text("\(strings.contactDetailFlareId) · \(id)")
                        .font(.system(size: sidebar ? FlareSizes.fontSizeMd : FlareSizes.fontSizeLg))
                        .foregroundColor(colors.textSecondary)
                        .lineLimit(1)
                        .padding(.top, FlareSizes.spacing3xs)
                }
                if !sidebar, let line = bio.isEmpty ? signaturePlaceholder : bio, !line.isEmpty {
                    Text(line)
                        .font(.system(size: FlareSizes.fontSizeMd))
                        .foregroundColor(bio.isEmpty ? colors.textTertiary : colors.textSecondary)
                        .lineLimit(2)
                        .padding(.top, FlareSizes.spacing2xs)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .padding(.leading, FlareSizes.controlPadXMd)
        .padding(.trailing, FlareSizes.spacingSm)
        .padding(.top, sidebar ? FlareSizes.spacingSm : FlareSizes.spacingLg)
        .padding(.bottom, sidebar ? FlareSizes.spacingMd : FlareSizes.spacingXl)
        .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin, alignment: .leading)
        .contentShape(Rectangle())
        if let onEdit {
            Button(action: onEdit) { content }
                .buttonStyle(.plain)
                .accessibilityLabel(identityActionLabel ?? strings.profilePanelEditProfile(user.name))
        } else {
            content.accessibilityElement(children: .combine)
        }
    }

    static let avatarSize = FlareSizes.componentMeIdentityAvatarSize
}

/// How ``ProfilePanelView`` sits (Vue `layout`): `page` flows in the host's scroll view; `sidebar` fills the height
/// it is given, the identity row fixed and the groups scrolling under it.
public enum FlareProfilePanelLayout: Sendable { case page, sidebar }

/// The edit ``ProfileEditorView`` holds (Vue `FlareProfileDraft`), for a host that keeps it across pages.
public struct FlareProfileDraft: Equatable, Sendable {
    public var name: String
    public var signature: String
    public init(name: String, signature: String) { self.name = name; self.signature = signature }
}

/// Profile editor. Spec: Profile/ProfileEditor (`ProfileEditorView`).
///
/// A nonempty name enables saving. `draft` (Vue
/// `v-model:draft`) starts the fields from a kept edit and is written on every change, so a host can keep it while
/// the viewer moves around and drop it on cancel or a save that landed.
public struct ProfileEditorView: View {
    private let user: UserProfile
    private let labels: FlareProfileEditorLabels
    private let busy: Bool
    private let draft: Binding<FlareProfileDraft?>?
    private let onSave: ((String, String) -> Void)?
    private let onCancel: (() -> Void)?
    private let onPickAvatar: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @State private var localDraft: FlareProfileDraft

    public init(user: UserProfile, labels: FlareProfileEditorLabels = FlareProfileEditorLabels(), busy: Bool = false,
                draft: Binding<FlareProfileDraft?>? = nil,
                onSave: ((String, String) -> Void)? = nil, onCancel: (() -> Void)? = nil, onPickAvatar: (() -> Void)? = nil) {
        self.user = user; self.labels = labels; self.busy = busy; self.draft = draft
        self.onSave = onSave; self.onCancel = onCancel; self.onPickAvatar = onPickAvatar
        _localDraft = State(initialValue: FlareProfileDraft(name: user.name, signature: user.signature ?? ""))
    }

    /// Clearing a controlled draft discards both inputs immediately, including
    /// when the editor stays mounted in a wide workspace.
    var fields: Binding<FlareProfileDraft> {
        guard let draft else { return $localDraft }
        return Binding(get: {
            draft.wrappedValue ?? FlareProfileDraft(name: user.name, signature: user.signature ?? "")
        }, set: { draft.wrappedValue = $0 })
    }

    private var copy: FlareProfileEditorLabels.Resolved { labels.resolve(strings) }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: .zero) {
            Button { onPickAvatar?() } label: {
                AvatarView(userId: user.id, displayName: name.isEmpty ? user.name : name, avatarURL: user.avatarURL,
                           localPath: user.avatarLocalPath, size: FlareSizes.componentCallAvatarSizeWindow)
                    .overlay(alignment: .bottomTrailing) {
                        if onPickAvatar != nil {
                            IconView("camera", size: FlareSizes.iconSizeXs, color: colors.mediaOnStage)
                                .padding(FlareSizes.spacing2xs).background(Circle().fill(colors.primary))
                                .offset(x: FlareSizes.spacing3xs, y: FlareSizes.spacing3xs)
                        }
                    }
            }
            .buttonStyle(.plain)
            .disabled(busy || onPickAvatar == nil)
            .frame(maxWidth: .infinity)
            .padding(.bottom, FlareSizes.spacingLg)

            Text(copy.nickname).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
            InputView(text: fields.name, placeholder: copy.nicknamePlaceholder, maxLength: 24, disabled: busy, clearable: true)
            Text(copy.bio).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                .padding(.top, FlareSizes.spacingMd)
            InputView(text: fields.signature, placeholder: copy.bioPlaceholder, multiline: true, maxLength: 60, disabled: busy)
            HStack(spacing: FlareSizes.spacingMd) {
                ButtonView(label: copy.cancel, variant: .secondary, size: .lg,
                           disabled: busy || onCancel == nil, block: true, action: onCancel)
                ButtonView(label: copy.save, size: .lg, loading: busy,
                           disabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || onSave == nil,
                           block: true) { onSave?(name, signature) }
            }
            .padding(.top, FlareSizes.spacingLg)
        }
        .padding(FlareSizes.spacingLg)
    }

    private var name: String { fields.wrappedValue.name }
    private var signature: String { fields.wrappedValue.signature }
}

extension View {
    /// R2.1 / §5.1: a plugin page's card (list card, overview card, wallet card) — `radius.card` on `bg.primary` with
    /// the shared hairline edge.
    func flarePluginCard(_ colors: FlareColors) -> some View {
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous)
        return background(shape.fill(colors.bgPrimary))
            .clipShape(shape)
            .overlay(shape.stroke(colors.borderSecondary, lineWidth: 1).allowsHitTesting(false))
    }
}

/// The shared separation between two groups on a primary page.
public struct FlareSectionBand: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    public init() {}

    public var body: some View {
        FlareColors.of(scheme, brand: brand).bgSecondary.frame(height: FlareSizes.spacingSm)
            .accessibilityHidden(true)
    }
}

struct FlareSectionTitle: View {
    let title: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        Text(title)
            .font(FlareTextRoles.section.font)
            .foregroundColor(FlareColors.of(scheme, brand: brand).textSecondary)
            .padding(.horizontal, FlareSizes.controlPadXMd)
            .padding(.top, FlareSizes.spacingSm)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Full-width settings rows. A section may opt out of the band when its own
/// title separates it from the previous group.
public struct SettingsListView: View {
    private let sections: [FlareSettingsSection]
    private let onToggle: ((FlareSettingsItem, Bool) -> Void)?
    private let onSelect: ((FlareSettingsItem) -> Void)?
    private let scrollable: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(sections: [FlareSettingsSection], onToggle: ((FlareSettingsItem, Bool) -> Void)? = nil,
                onSelect: ((FlareSettingsItem) -> Void)? = nil, scrollable: Bool = true) {
        self.sections = sections
        self.onToggle = onToggle
        self.onSelect = onSelect
        self.scrollable = scrollable
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Group {
            if scrollable {
                ScrollView { rows(colors).frame(maxWidth: FlareSizes.readableWidth) }
            } else {
                rows(colors)
            }
        }
        .background(colors.bgPrimary)
    }

    private func rows(_ colors: FlareColors) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sections) { section in
                if section.id != sections.first?.id && section.separated { FlareSectionBand() }
                if let title = section.title, !title.isEmpty { FlareSectionTitle(title: title) }
                ForEach(section.items) { item in
                    FlareSettingsRow(item: item, onToggle: onToggle, onSelect: onSelect)
                        .listInset(FlareSizes.controlPadXMd)
                        .background(item.current ? colors.bgSelected : colors.bgPrimary)
                }
                if let footer = section.footer, !footer.isEmpty {
                    FlareSettingsSectionFooter(text: footer, colors: colors)
                }
            }
        }
    }
}

/// Footer for a settings section.
struct FlareSettingsSectionFooter: View {
    let text: String
    let colors: FlareColors

    var body: some View {
        Text(text)
            .font(.system(size: FlareSizes.fontSizeSm))
            .foregroundColor(colors.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, FlareSizes.controlPadXMd)
            .padding(.bottom, FlareSizes.spacingSm)
    }
}

/// One settings/profile entry row — icon, label, then the trailing affordance for its
/// ``FlareSettingKind``: a switch (toggle), detail + chevron (navigation), a button with no chevron
/// (action, red when `danger`), or plain information that ignores taps (value).
///
/// Shared by ``SettingsListView`` and ``ProfilePanelView`` so the two can't drift — previously
/// `ProfilePanelView` re-implemented this row and silently dropped `kind` and `detail`, rendering
/// every entry as a bare label + chevron.
public struct FlareSettingsRow: View {
    private let item: FlareSettingsItem
    private let onToggle: ((FlareSettingsItem, Bool) -> Void)?
    private let onSelect: ((FlareSettingsItem) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(item: FlareSettingsItem,
                onToggle: ((FlareSettingsItem, Bool) -> Void)? = nil,
                onSelect: ((FlareSettingsItem) -> Void)? = nil) {
        self.item = item; self.onToggle = onToggle; self.onSelect = onSelect
    }

    @Environment(\.flareCompactOverlays) private var compact
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    private var inset: CGFloat = 0

    fileprivate func listInset(_ value: CGFloat) -> Self {
        var row = self
        row.inset = value
        return row
    }

    private var centered: Bool { item.danger && item.kind == .action && item.icon == nil }
    private var minimumHeight: CGFloat {
        centered ? (compact ? FlareSizes.touchTargetMin : 36) : FlareSizes.componentListRowMinHeight
    }

    /// A value longer than this many characters goes under the label (Vue `STACK_AFTER_CHARACTERS`).
    static let stackAfterCharacters = 16

    /// Whether the row's value goes under its label, on up to three lines (FR-084): a value longer than
    /// 16 characters, counted as Unicode code points as Vue counts them. A toggle never stacks; a shorter
    /// value stays at the end of the row on one line.
    static func stacksValue(_ item: FlareSettingsItem) -> Bool {
        item.kind != .toggle && (item.detail?.unicodeScalars.count ?? 0) > stackAfterCharacters
    }

    /// Whether the row is a control the viewer can operate: everything but `value`, which is
    /// information and ignores taps even when the list has a select handler.
    static func isControl(_ item: FlareSettingsItem) -> Bool { item.kind != .value }

    static func drawsCountBadge(_ item: FlareSettingsItem) -> Bool {
        item.kind != .toggle && flareCountBadgeDrawn(count: item.badgeCount, more: item.badgeMore)
    }

    /// A visible count replaces the dot. Switches keep their own value.
    static func drawsBadge(_ item: FlareSettingsItem) -> Bool {
        item.badge && item.kind != .toggle && !drawsCountBadge(item)
    }

    private var badgeValue: String? {
        if Self.drawsCountBadge(item) {
            return flareCountBadgeText(count: item.badgeCount, more: item.badgeMore)
        }
        return Self.drawsBadge(item) ? strings.settingsRowBadge : nil
    }

    /// The row's tag, when it draws one: every kind but a toggle, and only non-blank words.
    static func tagText(_ item: FlareSettingsItem) -> String? {
        guard item.kind != .toggle, let tag = item.tag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty
        else { return nil }
        return tag
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Group {
            if item.kind == .toggle {
                Toggle(isOn: Binding(get: { item.value }, set: { onToggle?(item, $0) })) {
                    if let detail = item.detail, !detail.isEmpty {
                        // A switch's detail is its explanation, under the label (Vue settings row subtitle).
                        HStack(alignment: .top, spacing: FlareSizes.spacing2sm) {
                            rowIcon(colors)
                            VStack(alignment: .leading, spacing: FlareSizes.spacing2xs) {
                                rowTitle(colors)
                                Text(detail).font(FlareTextRoles.body.font)
                                    .foregroundColor(colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, FlareSizes.spacingSm)
                    } else {
                        rowLabel(colors)
                    }
                }
                .toggleStyle(FlareSwitchStyle(size: .sm, fillsRow: true, inset: inset, rowHeight: minimumHeight))
                .disabled(item.disabled || onToggle == nil)
            } else if item.kind != .value, let onSelect {
                SwiftUI.Button { onSelect(item) } label: { rowContent(colors) }
                    .buttonStyle(.plain)
                    .disabled(item.disabled)
            } else {
                // A `value` row is information, not a control: no button trait, no pressed state, and a
                // tap does nothing — it is read as one element, "label, detail". A row of any other kind
                // with nothing to run reads the same way.
                rowContent(colors)
                    .accessibilityElement(children: .combine)
            }
        }
        .frame(minHeight: minimumHeight)
        .opacity(item.disabled ? FlareOpacity.disabled : 1)
        .modifier(FlareSettingsRowBadgeValue(text: badgeValue))
        .accessibilityAddTraits(item.current || (item.kind == .select && item.value) ? .isSelected : [])
    }

    /// The row's label, value and chevron (stacked or on one line).
    private func rowContent(_ colors: FlareColors) -> some View {
        HStack(spacing: 0) {
            if centered {
                rowTitle(colors).frame(maxWidth: .infinity, alignment: .center)
            } else if Self.stacksValue(item), let detail = item.detail {
                // The value under the label, beside the icon column; the chevron stays on the label's line.
                HStack(alignment: .top, spacing: FlareSizes.spacing2sm) {
                    rowIcon(colors)
                    VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                        HStack(spacing: FlareSizes.spacingMd) {
                            rowTitle(colors)
                            Spacer(minLength: 0)
                            tag()
                            badge()
                            chevron(colors)
                        }
                        Text(detail).font(.system(size: FlareSizes.fontSizeMd))
                            .foregroundColor(colors.textSecondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, FlareSizes.spacingSm)
            } else {
                HStack(spacing: FlareSizes.spacing2sm) {
                    rowLabel(colors)
                    Spacer()
                    if let detail = item.detail {
                        Text(detail).font(.system(size: FlareSizes.fontSizeMd))
                            .foregroundColor(colors.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    tag()
                    badge()
                    chevron(colors)
                }
            }
        }
        .padding(.horizontal, inset)
        .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func rowLabel(_ colors: FlareColors) -> some View {
        HStack(spacing: item.tile == nil ? FlareSizes.spacing2sm : 9) {
            rowIcon(colors)
            if let sub = item.sub, !sub.isEmpty {
                VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                    rowTitle(colors)
                    Text(sub).font(FlareTextRoles.body.font).foregroundColor(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, FlareSizes.spacingSm)
            } else {
                rowTitle(colors)
            }
        }
    }

    @ViewBuilder private func rowIcon(_ colors: FlareColors) -> some View {
        // A name outside the registry draws the plugin glyph; an empty one draws no icon.
        if let icon = flareIconNameOrFallback(item.icon) {
            if let tile = item.tile {
                FlareIconTile(icon, tone: tile)
            } else {
                IconView(icon, size: FlareSizes.iconSizeMd, color: item.danger ? colors.errorText : colors.textPrimary)
                    .frame(width: FlareSizes.iconSizeMd, height: FlareSizes.iconSizeMd)
            }
        }
    }

    private func rowTitle(_ colors: FlareColors) -> some View {
        let role = compact ? FlareTextRoles.listRowMobile : FlareTextRoles.listRow
        return Text(item.label)
            .font(.system(size: role.fontSize * scale, weight: centered ? .medium : item.current ? .semibold : .regular))
            .foregroundColor(item.danger ? colors.errorText : item.current ? colors.primaryText : colors.textPrimary)
    }

    /// The warning tag, drawn like a plugin badge (the kit's tinted capsule).
    @ViewBuilder private func tag() -> some View {
        if let text = Self.tagText(item) {
            PluginBadgeView(badge: PluginBadge(text: text, tone: .warning))
                .fixedSize()
                .accessibilityIdentifier("settings.row.tag")
        }
    }

    @ViewBuilder private func badge() -> some View {
        if Self.drawsCountBadge(item) {
            NavigationBadgeView(badge: .init(count: item.badgeCount ?? 0, more: item.badgeMore))
                .accessibilityHidden(true)
        } else if Self.drawsBadge(item) {
            NavigationBadgeView(badge: .init(kind: .dot))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func chevron(_ colors: FlareColors) -> some View {
        if item.kind == .select && item.value {
            FlareIconImage(name: "check", size: FlareSizes.iconSizeXs, weight: .bold)
                .foregroundColor(colors.mediaOnStage)
                .frame(width: FlareSizes.iconSizeMd, height: FlareSizes.iconSizeMd)
                .background(Circle().fill(colors.primaryText))
                .accessibilityHidden(true)
        } else if item.kind == .navigation {
            // §12.3: every list row ends in chevron-right 16.
            FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm)
                .foregroundColor(colors.textSecondary)
                .accessibilityHidden(true)
        }
    }
}

/// Announce the count or dot once with its row, leaving a toggle's own value intact.
private struct FlareSettingsRowBadgeValue: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text {
            content.accessibilityValue(text)
        } else {
            content
        }
    }
}

/// Localizable labels for ``ProfileEditorView``. Defaults keep today's English copy.
public struct FlareProfileEditorLabels: Sendable {
    public var nickname: String?
    public var nicknamePlaceholder: String?
    public var bio: String?
    public var bioPlaceholder: String?
    public var cancel: String?
    public var save: String?

    public init(
        nickname: String? = nil,
        nicknamePlaceholder: String? = nil,
        bio: String? = nil,
        bioPlaceholder: String? = nil,
        cancel: String? = nil,
        save: String? = nil
    ) {
        self.nickname = nickname
        self.nicknamePlaceholder = nicknamePlaceholder
        self.bio = bio
        self.bioPlaceholder = bioPlaceholder
        self.cancel = cancel
        self.save = save
    }
}

public extension FlareProfileEditorLabels {
    /// Every label filled in: an explicit label wins, otherwise the `flareStrings` provider.
    struct Resolved: Sendable {
        public let nickname: String
        public let nicknamePlaceholder: String
        public let bio: String
        public let bioPlaceholder: String
        public let cancel: String
        public let save: String
    }
    func resolve(_ strings: FlareStrings) -> Resolved {
        Resolved(
            nickname: nickname ?? strings.profileEditorNickname,
            nicknamePlaceholder: nicknamePlaceholder ?? strings.profileEditorNicknamePlaceholder,
            bio: bio ?? strings.profileEditorBio,
            bioPlaceholder: bioPlaceholder ?? strings.profileEditorBioPlaceholder,
            cancel: cancel ?? strings.cancel,
            save: save ?? strings.profileEditorSave
        )
    }
}
