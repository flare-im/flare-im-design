import SwiftUI

/// The shell chooses the control sizes independently of the draft's available width.
private struct ComposerMetrics {
    let band: Bool
    var text: EdgeInsets {
        guard band else { return EdgeInsets(top: 0, leading: FlareSizes.spacingLg, bottom: 0, trailing: 0) }
        return EdgeInsets(top: FlareSizes.spacing2sm, leading: 9, bottom: FlareSizes.spacing2sm, trailing: 0)
    }
    var stripKey: CGSize {
        band ? CGSize(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
            : CGSize(width: FlareSizes.componentComposerToolbarIcon, height: FlareSizes.controlHeightSm)
    }
    var stripInset: CGFloat { band ? FlareSizes.spacing2xs : 0 }
    var toolWidth: CGFloat? { band ? nil : FlareSizes.componentComposerToolbarIcon }
    var toolHeight: CGFloat? { band ? nil : 36 }
}

/// The shared message composer. Phones place panels below the tools. Wide
/// chat panes use ``SwiftUI/View/flareComposerPanelHost()`` to float panels
/// above their triggers. The host owns local echo and persistence.
public struct ComposerView: View {
    private let rich: Bool
    private let placeholder: String?
    private let disabled: Bool
    private let replyTo: FlareReplyTarget?
    private let replyLabel: String?
    private let maxLength: Int?
    private let onSend: ((String) -> Void)?
    private let onAttach: (() -> Void)?
    private let recentEmojiKeys: Binding<[String]>?
    private let onEmoji: (() -> Void)?
    /// A sticker the person picked in the composer's own panel (FR-097): the host sends it.
    private let onSendSticker: ((_ packageId: String, _ stickerId: String) -> Void)?
    private let onCancelReply: (() -> Void)?
    private let actions: [FlareComposerAction]?
    /// The host is still reading the menu: the "+" panel opens at once with skeleton squares for plugin items.
    private let actionsLoading: Bool
    private let capabilities: FlareComposerCapabilities
    private let onAction: ((FlareComposerAction) -> Void)?
    private let onVoiceSend: ((URL, Int) async -> Bool)?
    private let enableVoice: Bool
    private let onVoiceStart: (() -> Void)?
    private let onVoiceEnd: (() -> Void)?
    private let onVoiceCancel: (() -> Void)?
    private let voiceLabel: String?
    private let voiceRecordingLabel: String?
    private let voiceCancelLabel: String?
    private let sendAccent: AnyShapeStyle?
    private let mentionCandidates: [MentionCandidate]
    private let dockedMentionPresented: Binding<Bool>?
    private let editing: Bool
    private let editPreview: String?
    private let editID: String?
    private let onClearEdit: (() -> Void)?
    private let statusHint: String?
    private let sendBlocked: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareCompactOverlays) private var compactOverlays
    @Environment(\.flareOverlayHostSize) private var hostSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var localText = ""
    private let draft: Binding<String>?
    private let onImage: (() -> Void)?
    private let onSendRich: ((String) -> Void)?
    private let onUserInput: ((String) -> Void)?
    @State private var expanded = false
    @State private var formatMode = false
    @State private var formats: Set<String> = []
    @State private var headingLevel = 2
    @State private var pickingHeading = false
    private var text: String {
        get { draft?.wrappedValue ?? localText }
        nonmutating set { if let draft { draft.wrappedValue = newValue } else { localText = newValue } }
    }
    private var textBinding: Binding<String> {
        Binding(get: { text }, set: { value in
            let previous = text
            text = maxLength.map { String(value.prefix(max(0, $0))) } ?? value
            updateTypedMention(previous: previous, next: text)
            // Only what the person did: the clear after a send writes `text` directly, so a host driving
            // a typing signal from here never reports its own edits as the user's.
            onUserInput?(text)
        })
    }
    @State private var insertion = ComposerInsertion()
    @State private var focus = ComposerFocus.idle
    @State private var searchingMarkedText = false
    @FocusState private var triggerFocus: ComposerPanel?
    @AccessibilityFocusState private var accessibleTrigger: ComposerPanel?
    @ScaledMetric(relativeTo: .body) private var bodySize = FlareSizes.fontSize2xl
    @ScaledMetric(relativeTo: .headline) private var headingSize = FlareSizes.fontSize3xl
    @State private var voiceMode = false
    @State private var panelFlow = ComposerPanelFlow()

    public init(
        text: Binding<String>? = nil,
        rich: Bool = false,
        placeholder: String? = nil,
        disabled: Bool = false,
        replyTo: FlareReplyTarget? = nil,
        /// Prefix on the reply strip above the input, e.g. "Reply Ivy".
        replyLabel: String? = nil,
        maxLength: Int? = nil,
        /// Optional brand accent for the active send button (e.g. a gradient). Defaults to `primary`.
        sendAccent: AnyShapeStyle? = nil,
        onSend: ((String) -> Void)? = nil,
        /// Every edit the person makes to the text — not the clear after a send, and not a text the host
        /// sets. Hosts drive the typing signal (``FlareTypingSignal``) from this.
        onUserInput: ((String) -> Void)? = nil,
        onAttach: (() -> Void)? = nil,
        onImage: (() -> Void)? = nil,
        onSendRich: ((String) -> Void)? = nil,
        onEmoji: (() -> Void)? = nil,
        /// Local history of the current app and account. The open picker keeps
        /// its snapshot while every insertion updates the host's stored list.
        recentEmojiKeys: Binding<[String]>? = nil,
        onSendSticker: ((_ packageId: String, _ stickerId: String) -> Void)? = nil,
        onCancelReply: (() -> Void)? = nil,
        actions: [FlareComposerAction]? = nil,
        /// The menu is still being read (the panel draws skeleton squares for plugin items, it never waits).
        actionsLoading: Bool = false,
        capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
        onAction: ((FlareComposerAction) -> Void)? = nil,
        enableVoice: Bool = false,
        onVoiceSend: ((URL, Int) async -> Bool)? = nil,
        /// Hold-to-talk labels — forwarded to `FlareVoiceHoldButton` so hosts can localize them.
        voiceLabel: String? = nil,
        voiceRecordingLabel: String? = nil,
        voiceCancelLabel: String? = nil,
        onVoiceStart: (() -> Void)? = nil,
        onVoiceEnd: (() -> Void)? = nil,
        onVoiceCancel: (() -> Void)? = nil,
        /// The people the mention key offers (a group's members, without the current user), each named by
        /// the roster display name the core matches mentions against. With any, the mention key and an "@"
        /// typed at the start of a word open the kit ``MentionPickerView`` (everyone first),
        /// and picking someone puts "@name " into the text; `onSend` still sends the text, and the core
        /// finds the mentions in it. Empty keeps the key typing "@".
        mentionCandidates: [MentionCandidate] = [],
        /// The phone chat can intercept Back while this is true. Set it to false to dismiss the picker.
        dockedMentionPresented: Binding<Bool>? = nil,
        /// The text holds a sent message being edited: an edit strip replaces the reply strip (its cancel calls
        /// `onClearEdit`), the empty field reads ``FlareStrings/composerEditingPlaceholder`` and the send key saves.
        /// The host owns the edit until it saves successfully or is cancelled. The send key always
        /// submits the exact source via `onSend` and keeps the field intact for retry.
        /// `editPreview` is the strip's summary; without one the strip shows the text.
        editing: Bool = false,
        editPreview: String? = nil,
        editID: String? = nil,
        onClearEdit: (() -> Void)? = nil,
        /// Why the conversation cannot be written to (read-only group, outdated build), shown above the field.
        statusHint: String? = nil,
        /// Offline keeps local editing, mentions, emoji and recording available while disabling all sends.
        sendBlocked: Bool = false
    ) {
        self.draft = text; self.onImage = onImage; self.onSendRich = onSendRich
        self.onUserInput = onUserInput
        self.rich = rich
        self.placeholder = placeholder
        self.disabled = disabled
        self.replyTo = replyTo
        self.replyLabel = replyLabel
        self.maxLength = maxLength
        self.sendAccent = sendAccent
        self.onSend = onSend
        self.onAttach = onAttach
        self.onEmoji = onEmoji
        self.recentEmojiKeys = recentEmojiKeys
        self.onSendSticker = onSendSticker
        self.onCancelReply = onCancelReply
        self.actions = actions
        self.actionsLoading = actionsLoading
        self.capabilities = capabilities
        self.onAction = onAction
        self.enableVoice = enableVoice
        self.onVoiceSend = onVoiceSend
        self.voiceLabel = voiceLabel
        self.voiceRecordingLabel = voiceRecordingLabel
        self.voiceCancelLabel = voiceCancelLabel
        self.onVoiceStart = onVoiceStart
        self.onVoiceEnd = onVoiceEnd
        self.onVoiceCancel = onVoiceCancel
        self.mentionCandidates = mentionCandidates
        self.dockedMentionPresented = dockedMentionPresented
        self.editing = editing
        self.editPreview = editPreview
        self.editID = editID
        self.onClearEdit = onClearEdit
        self.statusHint = statusHint
        self.sendBlocked = sendBlocked
    }

    private var allowsSending: Bool { !disabled && !sendBlocked }
    private var canSend: Bool { allowsSending && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    // A panel or shortcut may retain an earlier view value. Recheck the mounted composer's permission.
    private final class SendAccess {
        var enabled = true
        var mentions: [MentionCandidate] = []
    }
    @State private var sendAccess = SendAccess()
    var stickerAction: ((String, String) -> Void)? {
        guard allowsSending, let onSendSticker else { return nil }
        return { [sendAccess] pack, sticker in
            if sendAccess.enabled { onSendSticker(pack, sticker) }
        }
    }
    private var sendDisabledReason: String? {
        if disabled, let statusHint, !statusHint.isEmpty { return statusHint }
        return sendBlocked ? strings.composerOffline : nil
    }
    func panelActions(_ strings: FlareStrings) -> [FlareComposerAction] {
        let items = resolveComposerActions(defaults: FlareComposerActionPanel.actions(for: strings),
                                           capabilities: capabilities, actions: actions)
        return sendBlocked ? items.map { $0.blocked(strings.composerOffline) } : items
    }
    private var hasActionPanel: Bool { onAction != nil && (actionsLoading || !panelActions(strings).isEmpty) }
    /// "+" with nothing to open or attach is hidden, not drawn disabled.
    private var plusShown: Bool { allows("attachments") && (hasActionPanel || onAttach != nil) }
    private var availableMentions: [MentionCandidate] {
        !disabled && capabilities.allowsTool("mention") ? mentionCandidates : []
    }
    private var hasMentionPicker: Bool { !availableMentions.isEmpty }
    /// Each toolbar key the host offers (``FlareComposerCapabilities/availableToolIDs``). A key taken away also
    /// closes what it opened; the draft stays.
    private func allows(_ tool: String) -> Bool {
        !(editing && (tool == "richText" || tool == "voice")) && capabilities.allowsTool(tool)
    }
    private var offersVoice: Bool { enableVoice && onVoiceSend != nil && allows("voice") }
    /// Rich mode is on only while the host offers the rich-text key.
    private var richOn: Bool { allows("richText") && (rich || formatMode) }
    /// Copy in effect: an explicit parameter wins, otherwise the `flareStrings` provider.
    struct Copy {
        let placeholder, replyLabel, voiceLabel, voiceRecordingLabel: String
        let voiceCancelLabel: String
    }
    func resolveCopy(_ strings: FlareStrings) -> Copy {
        Copy(
            placeholder: placeholder ?? (editing ? strings.composerEditingPlaceholder : strings.composerPlaceholder),
            replyLabel: replyLabel ?? strings.composerReply,
            voiceLabel: voiceLabel ?? strings.voiceHoldButtonLabel,
            voiceRecordingLabel: voiceRecordingLabel ?? strings.voiceHoldButtonRecording,
            voiceCancelLabel: voiceCancelLabel ?? strings.releaseToCancel
        )
    }
    private var copy: Copy { resolveCopy(strings) }

    private var metrics: ComposerMetrics {
        ComposerMetrics(band: compactOverlays)
    }

    private var showsDockedPicker: Bool {
        compactOverlays && (panelFlow.active == .mention || panelFlow.active == .emoji)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let m = metrics
        VStack(spacing: 0) {
            if !voiceMode, let hint = sendDisabledReason ?? statusHint, !hint.isEmpty {
                statusHintRow(hint, colors, m)
            }
            if editing { editStrip(colors, m) } else if let replyTo { replyStrip(replyTo, colors, m) }
            if voiceMode, offersVoice, let onVoiceSend {
                InlineVoiceComposerView(disabled: disabled, sendBlocked: sendBlocked, sendAtLimit: true,
                                        onKeyboard: { voiceMode = false }, onSend: onVoiceSend)
                    .padding(.horizontal, m.band ? FlareSizes.spacingSm : 0)
                    .padding(.top, m.band ? FlareSizes.spacingXs : 0)
            } else {
                if !m.band && !flareUsesMobileComposerPanels && panelFlow.active == .mention { activePanel(m) }
                if richOn { formatStrip(colors, m) }
                ComposerInputLayout(phone: m.band, hasNewline: text.contains(where: \.isNewline), expanded: expanded) {
                    input(colors)
                        .frame(minHeight: FlareSizes.spacing2xl)
                        .padding(m.text)
                        .frame(minHeight: FlareSizes.touchTargetMin)
                    if m.band { expandKey(colors) }
                    toolbar(colors, distributed: m.band)
                }
                .padding(.horizontal, m.band ? FlareSizes.spacing2xs : 0)
                panelsBelowInput(m, colors)
            }
        }
        .padding(.horizontal, m.band ? 0 : FlareSizes.spacingMd)
        .padding(.top, ComposerFocus.idle.thickness + (m.band ? FlareSizes.spacingXs : FlareSizes.spacingSm))
        .padding(.bottom, m.band ? 0 : FlareSizes.spacingSm)
        .background(colors.bgPrimary)
        .layoutPriority(showsDockedPicker ? 1 : 0)
        .overlay(alignment: .top) { Rectangle().fill(colors.borderPrimary)
            .frame(height: ComposerFocus.idle.thickness)
            .opacity(focus == .idle ? 1 : 0)
            .overlay(alignment: .top) {
                if focus != .idle { Rectangle().fill(focus.color(colors)).frame(height: focus.thickness) }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        .anchorPreference(key: ComposerPopupKey.self, value: .bounds) { popup(anchor: $0) }
        .modifier(ComposerPanelHost())
        .onAppear { sendAccess.enabled = allowsSending; sendAccess.mentions = availableMentions }
        .onChange(of: allowsSending) { sendAccess.enabled = $0 }
        .onChange(of: availableMentions) { sendAccess.mentions = $0 }
        .onDisappear { sendAccess.enabled = false; sendAccess.mentions = [] }
        .onChange(of: capabilities) { _ in closeRevokedTools() }
        .onChange(of: disabled) { if $0 { panelFlow.close() } }
        .onChange(of: editing ? editID ?? editPreview ?? "" : nil) { identity in
            guard identity != nil, !disabled else { return }
            panelFlow.close()
            voiceMode = false
            focusEditor(.selectAll)
        }
        .onChange(of: replyTo.map { $0.messageId ?? "" }) { target in
            guard target != nil, !disabled, !voiceMode else { return }
            panelFlow.close()
            focusEditor()
        }
        .onChange(of: hasActionPanel) { available in if !available { panelFlow.close(.actions) } }
        .onChange(of: hasMentionPicker) { available in if !available { panelFlow.close(.mention) } }
    }

    private func input(_ colors: FlareColors) -> some View {
        // Editing a source temporarily hides the ordinary draft's formatting.
        let formats = richOn ? self.formats : []
        return FlareComposerEmojiTextEditor(
            text: textBinding, placeholder: copy.placeholder, disabled: disabled, expanded: expanded,
            dockedPicker: showsDockedPicker,
            fontSize: formats.contains("heading") ? headingSize : bodySize,
            bold: formats.contains("bold"), italic: formats.contains("italic"),
            strike: formats.contains("strike"), underline: formats.contains("link") || formats.contains("underline"),
            textColor: formats.contains("link") ? colors.primaryText : colors.textPrimary,
            hintColor: colors.textSecondary, insertion: insertion, onSubmit: send,
            onFocus: { entry in
                focus = entry
                if entry != .idle { panelFlow.close() }
            })
    }

    private func expandKey(_ colors: FlareColors) -> some View {
        iconButton(expanded ? "collapse" : "expand",
                   label: expanded ? strings.composerCollapseInput : strings.composerExpandInput,
                   { expanded.toggle() }, colors, active: expanded)
    }

    @ViewBuilder
    private func panelsBelowInput(_ m: ComposerMetrics, _ colors: FlareColors) -> some View {
        if showsDockedPicker {
            let height = FlareSizes.componentEmojiPanelHeight
            let minimum = hostSize.map { ComposerPanelHost.dockedSpace(in: $0.height).picker }
            activePanel(m)
                .frame(maxWidth: .infinity, minHeight: minimum, idealHeight: height, maxHeight: height)
                .background(colors.bgPrimary)
                .overlay(alignment: .top) { Divider().overlay(colors.borderPrimary) }
                .transaction { if reduceMotion { $0.animation = nil } }
        } else if m.band || (flareUsesMobileComposerPanels && panelFlow.active == .mention) {
            activePanel(m)
        }
    }

    @ViewBuilder
    private func activePanel(_ m: ComposerMetrics) -> some View {
        switch panelFlow.active {
        case .emoji where onEmoji == nil && allows("emoji"):
            FlareEmojiStickerPicker(
                emojiLabel: strings.composerEmoji,
                height: nil,
                recentEmojiKeys: recentEmojiKeys?.wrappedValue ?? [],
                keyboard: FlareSearchKeyboard(
                    onEscape: { dismissPanel(.emoji) }, onCompositionChange: { searchingMarkedText = $0 }),
                stickerDisabledReason: sendDisabledReason,
                onClose: { dismissPanel(.emoji) },
                onInsertEmoji: insertEmoji,
                onSendSticker: stickerAction
            )
            .modifier(ComposerPanelEscape(composing: searchingMarkedText) { dismissPanel(.emoji) })
            .onDisappear { searchingMarkedText = false }
        case .mention where hasMentionPicker:
            let query = panelFlow.mentionQuery(in: text)
            if m.band {
                MentionPickerView(candidates: mentionCandidates, allowEveryone: true, docked: true,
                                  onSelect: pickMention, onClose: { dismissPanel(.mention) })
                    .onAppear {
                        FlareLayerPlatform.endEditing()
                        dockedMentionPresented?.wrappedValue = true
                    }
                    .onDisappear { dockedMentionPresented?.wrappedValue = false }
                    .onChange(of: dockedMentionPresented?.wrappedValue) { if $0 == false { dismissPanel(.mention) } }
            } else if panelFlow.mentionTrigger == nil || query != nil {
                MentionPickerView(candidates: mentionCandidates, allowEveryone: true, editorQuery: query,
                                  onSelect: pickMention, onClose: { panelFlow.close(.mention) })
                    .padding(.horizontal, m.band ? FlareSizes.spacingSm : 0)
                    .padding(.vertical, FlareSizes.spacingXs)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .actions where hasActionPanel && allows("attachments"):
            FlareComposerActionPanel(actions: panelActions(strings),
                                     formFactor: m.band ? .mobile : .desktop,
                                     loading: actionsLoading,
                                     onAction: activatePanelAction)
                .modifier(ComposerPanelEscape { dismissPanel(.actions) })
        default:
            EmptyView()
        }
    }

    private func insertEmoji(_ key: String) {
        guard !disabled, allows("emoji") else { return }
        let token = "[\(key)]"
        if let insert = insertion.insert {
            guard insert(token) else { return }
        } else {
            textBinding.wrappedValue = text + token
        }
        if let recentEmojiKeys {
            recentEmojiKeys.wrappedValue = flareRecordEmojiUse(recentEmojiKeys.wrappedValue, key: key)
        }
    }

    private func dismissPanel(_ panel: ComposerPanel) {
        guard panelFlow.active == panel else { return }
        panelFlow.close(panel)
        // The disappearing grid or search field must relinquish focus first.
        DispatchQueue.main.async {
            guard panelFlow.active == nil else { return }
            triggerFocus = panel
            accessibleTrigger = panel
        }
    }

    private func popup(anchor: Anchor<CGRect>) -> ComposerPopup? {
        let m = metrics
        guard !m.band, let panel = panelFlow.active, panel != .mention else { return nil }
        return ComposerPopup(anchor: anchor, panel: panel, content: AnyView(activePanel(m)),
                             dismiss: { dismissPanel(panel) })
    }

    /// A "+" tile: the panel closes, and the tile goes to the host — except voice, which is the composer's own.
    private func activatePanelAction(_ action: FlareComposerAction) {
        guard allowsSending, sendAccess.enabled, allows("attachments"), action.enabled else { return }
        panelFlow.close(.actions)
        if Self.panelTileOpensRecorder(action, offersVoice: offersVoice) {
            voiceMode = true
            expanded = false
            return
        }
        onAction?(action)
    }

    /// Whether a "+" tile opens the composer's own recorder: the voice tile does whenever the voice key could, so
    /// both reach the same recorder (as on Flutter) and a host never has to recreate the composer's voice mode. The
    /// host still gets the recording through `onVoiceSend`; without a recorder the tile goes to the host.
    static func panelTileOpensRecorder(_ action: FlareComposerAction, offersVoice: Bool) -> Bool {
        action.id == "voice" && offersVoice
    }

    /// A key the host stops offering closes its panel or mode at once, so nothing it opened is left without
    /// the key that closes it. The draft is kept.
    private func closeRevokedTools() {
        if !allows("emoji") { panelFlow.close(.emoji) }
        if !allows("attachments") { panelFlow.close(.actions) }
        if !offersVoice { voiceMode = false }
        if !capabilities.allowsTool("richText") { formatMode = false; formats = []; pickingHeading = false }
    }

    private func panelButton(_ panel: ComposerPanel, icon: String, label: String, colors: FlareColors,
                             disabledReason: String? = nil,
                             activate: @escaping () -> Void) -> some View {
        iconButton(icon, label: label, activate, colors, active: panelFlow.active == panel,
                   disabledReason: disabledReason)
            .flareComposerFocus($triggerFocus, equals: panel) { if !disabled && disabledReason == nil { activate() } }
            .accessibilityFocused($accessibleTrigger, equals: panel)
    }

    private func toolbar(_ colors: FlareColors, distributed: Bool) -> some View {
        HStack(spacing: 0) {
            if !distributed { expandKey(colors) }
            // A host that handles the key keeps its own panel; otherwise the composer opens its own.
            if allows("emoji") {
                panelButton(.emoji, icon: "emoji", label: strings.composerEmoji, colors: colors) {
                    FlareLayerPlatform.endEditing()
                    if let onEmoji { panelFlow.close(); onEmoji() }
                    else { panelFlow.toggle(.emoji) }
                }
                if distributed { Spacer(minLength: 0) }
            }
            if allows("mention") {
                panelButton(.mention, icon: "mention", label: strings.composerMention, colors: colors, activate: mentionKey)
                if distributed { Spacer(minLength: 0) }
            }
            if offersVoice {
                iconButton("mic", label: strings.composerVoice, {
                    FlareLayerPlatform.endEditing()
                    panelFlow.close()
                    voiceMode = true
                }, colors)
                if distributed { Spacer(minLength: 0) }
            }
            if allows("image") {
                if let openImage = onImage ?? onAttach {
                    iconButton("image", label: strings.actionImage, {
                        guard sendAccess.enabled else { return }
                        FlareLayerPlatform.endEditing()
                        panelFlow.close()
                        openImage()
                    }, colors, disabledReason: sendDisabledReason)
                }
                if distributed { Spacer(minLength: 0) }
            }
            if allows("richText") {
                iconButton("rich-text", label: strings.composerRichText,
                           { formatMode.toggle(); if !formatMode { formats = []; pickingHeading = false }; panelFlow.close() }, colors,
                           active: richOn)
                if distributed { Spacer(minLength: 0) }
            }
            if plusShown {
                panelButton(.actions, icon: panelFlow.active == .actions ? "close" : "add",
                            label: strings.composerMore, colors: colors,
                            disabledReason: hasActionPanel ? nil : sendDisabledReason) {
                    FlareLayerPlatform.endEditing()
                    if hasActionPanel { panelFlow.toggle(.actions) }
                    else if sendAccess.enabled { panelFlow.close(); onAttach?() }
                }
                if distributed { Spacer(minLength: 0) }
            }
            FlareComposerSendButton(active: canSend, label: editing ? strings.composerSaveEdit : nil, onSend: send)
                .accessibilityHint(sendDisabledReason ?? "")
                .flareCompactLayout(width: metrics.toolWidth, height: metrics.toolHeight)
        }
        .frame(maxWidth: distributed ? .infinity : nil, alignment: .trailing)
    }

    /// The format keys in strip order: format id, SF Symbol (a kit icon where the registry has the
    /// concept) and the key's name.
    static func formatKeys(_ strings: FlareStrings) -> [(id: String, symbol: String, label: String)] {
        [("heading", "textformat.size", strings.composerFormatHeading),
         ("bold", "bold", strings.composerFormatBold),
         ("strike", "strikethrough", strings.composerFormatStrike),
         ("italic", "italic", strings.composerFormatItalic),
         ("underline", "underline", strings.composerFormatUnderline),
         ("code", "chevron.left.forwardslash.chevron.right", strings.composerFormatCode),
         ("link", flareIconSymbol("link"), strings.composerFormatLink),
         ("quote", flareIconSymbol("quote"), strings.composerFormatQuote),
         ("bullet", "list.bullet", strings.composerFormatBullet),
         ("ordered", "list.number", strings.composerFormatOrdered)]
    }

    private func formatStrip(_ colors: FlareColors, _ m: ComposerMetrics) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                if pickingHeading {
                    ForEach(0...6, id: \.self) { level in
                        let active = formats.contains("heading") ? level == headingLevel : level == 0
                        Button {
                            formats.subtract(["heading", "quote", "bullet", "ordered"])
                            if level > 0 { formats.insert("heading"); headingLevel = level }
                            pickingHeading = false
                        } label: {
                            Text(level == 0 ? "P" : "H\(level)")
                                .frame(width: m.stripKey.width, height: m.stripKey.height).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).foregroundColor(active ? colors.primaryText : colors.textSecondary)
                        .accessibilityLabel(level == 0 ? strings.composerFormatParagraph : "\(strings.composerFormatHeading) \(level)")
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .disabled(disabled)
                    }
                } else {
                    ForEach(Self.formatKeys(strings), id: \.id) { key in
                        let on = formats.contains(key.id)
                        Button { toggleFormat(key.id) } label: {
                            Group {
                                if key.id == "heading" {
                                    Text(on ? "H\(headingLevel)" : "P")
                                } else {
                                    Image(systemName: key.symbol)
                                }
                            }
                            .font(.system(size: FlareSizes.fontSizeLg))
                            .frame(width: m.stripKey.width, height: m.stripKey.height).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).foregroundColor(on ? colors.primaryText : colors.textSecondary)
                        .accessibilityLabel(key.label)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .disabled(disabled)
                    }
                }
            }.padding(.horizontal, m.stripInset)
        }
        .frame(height: m.stripKey.height)
        .background(colors.bgPrimary)
        // The row is the top of the same band; a hairline is all that separates
        // it from the text it formats.
        .overlay(alignment: .bottom) { Rectangle().fill(colors.borderPrimary).frame(height: 1) }
    }
    private func toggleFormat(_ id: String) {
        if id == "heading" { pickingHeading = true; return }
        if formats.contains(id) { formats.remove(id); return }
        let blocks: Set<String> = ["heading", "quote", "bullet", "ordered"]
        if blocks.contains(id) { formats.subtract(blocks) }
        formats.insert(id)
    }

    /// Flutter's toolbar toggles draft-wide modes, serialized on each nonempty line.
    static func formatted(_ source: String, formats: Set<String>, headingLevel: Int) -> String {
        var orderedIndex = 0
        return source.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").map { raw in
            let line = String(raw.reversed().drop(while: \.isWhitespace).reversed())
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
            orderedIndex += 1
            var value = line
            if formats.contains("link") { value = "[\(value)](\((value.hasPrefix("http://") || value.hasPrefix("https://")) ? value : "https://"))" }
            if formats.contains("code") { value = "`\(value)`" }
            if formats.contains("bold") { value = "**\(value)**" }
            if formats.contains("italic") { value = "*\(value)*" }
            if formats.contains("strike") { value = "~~\(value)~~" }
            if formats.contains("underline") { value = "<u>\(value)</u>" }
            if formats.contains("heading") { return String(repeating: "#", count: min(6, max(1, headingLevel))) + " " + value }
            if formats.contains("quote") { return "> " + value }
            if formats.contains("bullet") { return "- " + value }
            if formats.contains("ordered") { return "\(orderedIndex). " + value }
            return value
        }.joined(separator: "\n")
    }

    private func replyStrip(_ r: FlareReplyTarget, _ colors: FlareColors, _ m: ComposerMetrics) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(copy.replyLabel) \(flareQuoteSenderText(r, strings: strings))").font(.system(size: FlareSizes.fontSizeXs, weight: .semibold))
                    .foregroundColor(colors.primaryText)
                Text(r.summary).font(.system(size: FlareSizes.fontSizeSm))
                    .foregroundColor(colors.textSecondary).lineLimit(1)
            }
            Spacer()
            Button { onCancelReply?() } label: {
                Image(systemName: flareIconSymbol("close")).font(.system(size: 14)).foregroundColor(colors.textTertiary)
                    .flareTouchTarget()
            }
            .buttonStyle(.plain)
            .flareCompactLayout(width: 14, height: 14)
            .accessibilityLabel(strings.cancelReply)
        }
        .padding(.horizontal, m.band ? 16 : FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
        .background(
            RoundedRectangle(cornerRadius: m.band ? 0 : FlareSizes.radiusMd)
                .fill(m.band ? colors.bgPrimary : colors.bgSecondary)
        )
        .overlay(Rectangle().fill(colors.primary).frame(width: 3), alignment: .leading)
        .overlay(alignment: .bottom) { if m.band { Rectangle().fill(colors.borderPrimary).frame(height: 1) } }
    }

    /// The edit strip: the reply strip's frame, saying a sent message is being edited, with its cancel.
    private func editStrip(_ colors: FlareColors, _ m: ComposerMetrics) -> some View {
        let summary = [editPreview ?? "", text].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? strings.previewMessage
        return HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(strings.composerEditingMessage).font(.system(size: FlareSizes.fontSizeXs, weight: .semibold))
                    .foregroundColor(colors.primaryText)
                Text(summary).font(.system(size: FlareSizes.fontSizeSm))
                    .foregroundColor(colors.textSecondary).lineLimit(1)
            }
            Spacer()
            Button { onClearEdit?() } label: {
                Image(systemName: flareIconSymbol("close")).font(.system(size: 14)).foregroundColor(colors.textTertiary)
                    .flareTouchTarget()
            }
            .buttonStyle(.plain)
            .flareCompactLayout(width: 14, height: 14)
            .accessibilityLabel(strings.composerCancelEdit)
        }
        .padding(.horizontal, m.band ? 16 : FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
        .background(
            RoundedRectangle(cornerRadius: m.band ? 0 : FlareSizes.radiusMd)
                .fill(m.band ? colors.bgPrimary : colors.bgSecondary)
        )
        .overlay(Rectangle().fill(colors.primary).frame(width: 3), alignment: .leading)
        .overlay(alignment: .bottom) { if m.band { Rectangle().fill(colors.borderPrimary).frame(height: 1) } }
    }

    /// Why nothing can be sent here: a dot and the sentence, above the field (Vue `composer-status-hint`).
    private func statusHintRow(_ hint: String, _ colors: FlareColors, _ m: ComposerMetrics) -> some View {
        HStack(spacing: FlareSizes.spacingSm) {
            Circle().fill(colors.warning).frame(width: FlareSizes.spacingSm, height: FlareSizes.spacingSm)
                .accessibilityHidden(true)
            Text(hint).font(.system(size: FlareSizes.fontSizeSm, weight: .semibold))
                .foregroundColor(colors.warningText)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, m.band ? FlareSizes.spacingLg : FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
        .frame(minHeight: 36)
        .overlay(alignment: .bottom) { Rectangle().fill(colors.borderPrimary).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    /// The desktop panel key carries the highlight behind its muted glyph.
    static func toolColors(icon: String, active: Bool, compact: Bool,
                           colors: FlareColors) -> (glyph: Color, fill: Color) {
        let open = !compact && active && (icon == "emoji" || icon == "close" || icon == "rich-text")
        let accent = active && !open && icon != "close"
        return (accent ? colors.primaryText : colors.textSecondary, open ? colors.bgHover : .clear)
    }

    private func iconButton(_ icon: String, label: String, _ action: (() -> Void)?, _ colors: FlareColors,
                            active: Bool = false, disabledReason: String? = nil) -> some View {
        let style = Self.toolColors(icon: icon, active: active, compact: metrics.band, colors: colors)
        let unavailable = disabled || action == nil || disabledReason != nil
        return Button { if !unavailable { action?() } } label: {
            FlareIconImage(name: icon, size: FlareSizes.iconSizeMd)
                .frame(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin).contentShape(Rectangle())
                .foregroundColor(unavailable ? colors.textDisabled : style.glyph)
        }
        .buttonStyle(.plain).disabled(unavailable)
        .flareCompactLayout(width: metrics.toolWidth, height: metrics.toolHeight)
        .background(RoundedRectangle(cornerRadius: 7).fill(style.fill))
        .accessibilityLabel(label)
        .accessibilityValue(icon == "mention" && hasMentionPicker ? (active ? strings.expand : strings.collapse) : "")
        .accessibilityHint(disabledReason ?? "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func send() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard allowsSending, sendAccess.enabled, !t.isEmpty, onSend != nil || onSendRich != nil else { return }
        if richOn, let onSendRich {
            onSendRich(Self.formatted(t, formats: formats, headingLevel: headingLevel))
        } else {
            onSend?(editing ? text : t)
        }
        if !editing { text = "" }
        panelFlow.close(.mention)
    }

    // MARK: Mentions

    /// The mention key: the picker when there is someone to mention, else a typed "@".
    private func mentionKey() {
        guard hasMentionPicker else {
            panelFlow.close()
            textBinding.wrappedValue += "@"
            focusEditor(.caret(text.count))
            return
        }
        FlareLayerPlatform.endEditing()
        panelFlow.toggle(.mention)
    }

    private func updateTypedMention(previous: String, next: String) {
        guard hasMentionPicker, !richOn else { return }
        _ = panelFlow.textChanged(previous: previous, next: next)
    }

    private func pickMention(_ selected: MentionCandidate) {
        guard panelFlow.active == .mention, !sendAccess.mentions.isEmpty,
              let candidate = MentionPickerView.results(sendAccess.mentions, allowEveryone: true,
                  everyoneLabel: strings.everyone, query: "").first(where: {
                      $0.id == selected.id && $0.isEveryone == selected.isEveryone
                  }) else { return }
        let suffix = panelFlow.mentionSuffixLength
        let updated = panelFlow.pick(candidate, into: text, everyoneLabel: strings.everyone)
        if updated != text { textBinding.wrappedValue = updated }
        focusEditor(.caret(max(0, updated.count - suffix)))
    }

    /// The picker's search field or a message action can still own focus until the next render.
    private func focusEditor(_ selection: ComposerEditorSelection = .preserve) {
        DispatchQueue.main.async {
            guard panelFlow.active == nil, !voiceMode else { return }
            insertion.focus?(selection)
        }
    }

    /// Where a typed "@" opens the picker: a pure insertion (a keystroke, an IME commit or a paste) that
    /// ends in "@" at the start of a word. An "@" inside a word, such as an email address, stays text.
    static func typedMentionTrigger(previous: String, next: String) -> Int? {
        let old = Array(previous), new = Array(next)
        let inserted = new.count - old.count
        guard inserted >= 1 else { return nil }
        var start = 0
        while start < old.count, new[start] == old[start] { start += 1 }
        guard Array(new[(start + inserted)...]) == Array(old[start...]) else { return nil }
        let index = start + inserted - 1
        guard new[index] == "@", index == 0 || new[index - 1].isWhitespace else { return nil }
        return index
    }

    /// `text` with "@name " put in: over the typed token at `trigger` when it is still there, else at the
    /// end on a word boundary.
    static func insertingMention(_ name: String, into text: String, at trigger: Int?, queryLength: Int = 0) -> String {
        let token = "@\(name) "
        var characters = Array(text)
        if let trigger, characters.indices.contains(trigger), trigger + queryLength < characters.count,
           characters[trigger] == "@" {
            characters.replaceSubrange(trigger...(trigger + queryLength), with: Array(token))
            return String(characters)
        }
        let separator = text.isEmpty || text.last?.isWhitespace == true ? "" : " "
        return text + separator + token
    }
}
