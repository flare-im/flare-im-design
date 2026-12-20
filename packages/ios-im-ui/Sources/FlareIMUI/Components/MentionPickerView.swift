import SwiftUI

// MARK: - MentionPicker

/// @mention picker — search field + optional "Everyone" + member list.
/// Spec: Composer/MentionPicker (`MentionPickerView`).
public struct MentionPickerView: View {
    private let candidates: [MentionCandidate]
    private let allowEveryone: Bool
    private let editorQuery: String?
    private let docked: Bool
    private let onSelect: ((MentionCandidate) -> Void)?
    private let onClose: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flarePlatform) private var platform
    @State private var query: String = ""
    /// The row Enter picks; arrows move it (FR-103).
    @State private var highlighted = 0
    @FocusState private var searchFocused: Bool
    @State private var composing = false
    @State private var navigating = false

    /// The wide popover can search from the editor. The docked picker owns its search field.
    public init(candidates: [MentionCandidate], allowEveryone: Bool = false, editorQuery: String? = nil,
                docked: Bool = false,
                onSelect: ((MentionCandidate) -> Void)? = nil, onClose: (() -> Void)? = nil) {
        self.candidates = candidates; self.allowEveryone = allowEveryone
        self.editorQuery = docked ? nil : editorQuery
        self.docked = docked
        self.onSelect = onSelect; self.onClose = onClose
    }

    /// The rows for `query`: the everyone mention first when allowed, then the candidates, each kept when
    /// its name or detail contains the query (trimmed, any case) — Vue `results`.
    static func results(_ candidates: [MentionCandidate], allowEveryone: Bool, everyoneLabel: String,
                        query: String) -> [MentionCandidate] {
        let everyone = candidates.first(where: \.isEveryone) ?? (allowEveryone
            ? MentionCandidate(id: everyoneId, name: everyoneLabel, isEveryone: true) : nil)
        let all = everyone.map { [$0] + candidates.filter { !$0.isEveryone } } ?? candidates
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return all }
        return all.filter { "\($0.name) \($0.detail ?? "")".lowercased().contains(needle) }
    }

    /// The everyone row's id (Vue `__all__`).
    static let everyoneId = "__all__"

    /// The highlight after an arrow: one row up or down, wrapping at either end; 0 without rows.
    static func movedHighlight(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((index + delta) % count + count) % count
    }

    private var effectiveQuery: String { editorQuery ?? query }

    private var rows: [MentionCandidate] {
        Self.results(candidates, allowEveryone: allowEveryone, everyoneLabel: strings.everyone, query: effectiveQuery)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let rows = self.rows
        Group {
            if docked { dockedPanel(colors, rows) }
            else { popover(colors, rows) }
        }
        .onChange(of: effectiveQuery) { _ in highlighted = 0 }
    }

    private func dockedPanel(_ colors: FlareColors, _ rows: [MentionCandidate]) -> some View {
        VStack(spacing: FlareSizes.spacingSm) {
            HStack(spacing: FlareSizes.spacingXs) {
                Text(strings.composerMention)
                    .font(.system(size: FlareSizes.fontSizeLg, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let onClose {
                    IconButtonView(icon: "close", accessibilityLabel: strings.collapse,
                                   customSize: FlareSizes.componentComposerToolbarIcon, action: onClose)
                }
            }
            SearchBarView(text: $query, placeholder: strings.searchMembers, appearance: .compact,
                          dismissesKeyboardOnOutsideTap: true, committedOnly: true,
                          keyboard: FlareSearchKeyboard(onMove: { delta in
                              navigating = true
                              highlighted = Self.movedHighlight(highlighted, by: delta, count: rows.count)
                          }, onEscape: onClose, onCompositionChange: { composing = $0 }),
                          onSubmit: { pick(at: highlighted, in: rows) })
            candidateList(colors, rows).frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, FlareSizes.spacing2sm)
        .padding([.horizontal, .bottom], FlareSizes.spacing2md)
        .modifier(ComposerPanelEscape(composing: composing) { onClose?() })
    }

    private func popover(_ colors: FlareColors, _ rows: [MentionCandidate]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if editorQuery == nil {
                HStack(spacing: FlareSizes.spacingSm) {
                    Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundColor(colors.textTertiary)
                        .accessibilityHidden(true)
                    TextField(strings.searchMembers, text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary)
                        .focused($searchFocused)
                        // Return picks the highlighted person. The Return that commits an IME composition
                        // belongs to the input method and does not submit.
                        .onSubmit { pick(at: highlighted, in: rows) }
                        .modifier(MentionPickerKeys(move: { delta in
                            highlighted = Self.movedHighlight(highlighted, by: delta, count: rows.count)
                        }, close: { onClose?() }))
                }
                .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingSm)
                Divider().overlay(colors.borderPrimary)
            }

            candidateList(colors, rows)
        }
        .frame(width: 280)
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(colors.bgPrimary)
            .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).stroke(colors.borderPrimary, lineWidth: 1)))
        .shadow(color: Color.black.opacity(0.16), radius: 28, y: 12)
        // Desktop toolbar search may take focus. A typed mention stays in the editor and mobile toolbar
        // search waits for a tap.
        .onAppear {
            if editorQuery == nil, !flareUsesMobileComposerPanels, Self.focusesSearchOnOpen(platform.capabilities) {
                searchFocused = true
            }
        }
    }

    @ViewBuilder
    private func candidateList(_ colors: FlareColors, _ rows: [MentionCandidate]) -> some View {
        if rows.isEmpty {
            Text(strings.noMatchingMembers)
                .font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textTertiary)
                .frame(maxWidth: .infinity).padding(.vertical, 24)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            let active = (searchFocused || navigating) && index == highlighted
                            Group {
                                if row.isEveryone { everyoneRow(colors, row, active: active) }
                                else { personRow(colors, row, active: active) }
                            }
                            .id(row.id)
                        }
                    }
                }
                .frame(maxHeight: docked ? nil : 264)
                .onChange(of: highlighted) { index in
                    guard rows.indices.contains(index) else { return }
                    proxy.scrollTo(rows[index].id)
                }
            }
        }
    }

    /// Whether the search field takes focus when the picker opens: where a keyboard is the input (macOS,
    /// or a host that declares keyboard shortcuts), never on touch alone.
    static func focusesSearchOnOpen(_ capabilities: FlarePlatformCapabilities) -> Bool {
        #if os(macOS)
        return true
        #else
        return capabilities.keyboardShortcut
        #endif
    }

    private func pick(at index: Int, in rows: [MentionCandidate]) {
        guard rows.indices.contains(index) else { return }
        onSelect?(rows[index])
    }

    static let dockedAvatarSize: CGFloat = 40
    private var avatarSize: CGFloat { docked ? Self.dockedAvatarSize : 32 }

    private func everyoneRow(_ colors: FlareColors, _ row: MentionCandidate, active: Bool) -> some View {
        Button {
            onSelect?(row)
        } label: {
            HStack(spacing: FlareSizes.spacingMd) {
                Image(systemName: "person.2").font(.system(size: 15)).foregroundColor(.white)
                    .frame(width: avatarSize, height: avatarSize).background(Circle().fill(colors.primary))
                VStack(alignment: .leading, spacing: 1) {
                    Text(strings.everyone).font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary)
                    Text(strings.notifyEveryone).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textTertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingSm)
            .background(active ? colors.bgSelected : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func personRow(_ colors: FlareColors, _ c: MentionCandidate, active: Bool) -> some View {
        Button { onSelect?(c) } label: {
            HStack(spacing: FlareSizes.spacingMd) {
                AvatarView(userId: c.id, displayName: c.name, avatarURL: c.avatarURL, localPath: c.avatarLocalPath, size: avatarSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.name).font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary).lineLimit(1)
                    if let d = c.detail, !d.isEmpty {
                        Text(d).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textTertiary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingSm)
            .background(active ? colors.bgSelected : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// The picker's keys while its search field has focus: the arrows move the highlight and Escape closes.
/// Key presses need iOS 17 / macOS 14; before that Escape still closes on macOS, and Return (on the field)
/// picks the highlighted row everywhere.
private struct MentionPickerKeys: ViewModifier {
    let move: (Int) -> Void
    let close: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.escape) { close(); return .handled }
        } else {
            #if os(macOS)
            content.onExitCommand(perform: close)
            #else
            content
            #endif
        }
    }
}
