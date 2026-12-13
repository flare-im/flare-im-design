import SwiftUI

/// Controlled comment composer for a moment detail or sheet. The host owns the draft and decides when a
/// submission succeeded. Return adds a line. Command-Return and Control-Return submit.
public struct CommentComposerView: View {
    @Binding private var text: String
    private enum Placement {
        case detail(MomentComment?)
        case sheet(String?)
    }
    private let placement: Placement
    private let error: String?
    private let busy: Bool
    private let disabled: Bool
    private let maxLength: Int
    private let placeholder: String
    private let cancel: () -> Void
    private let onSubmit: () -> Void
    @State private var focusRequest = 0
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(text: Binding<String>, replyTo: MomentComment? = nil, error: String? = nil,
                busy: Bool = false, disabled: Bool = false, maxLength: Int = 500, placeholder: String,
                onCancelReply: @escaping () -> Void, onSubmit: @escaping () -> Void) {
        self.init(text: text, placement: .detail(replyTo), error: error, busy: busy, disabled: disabled,
                  maxLength: maxLength, placeholder: placeholder, cancel: onCancelReply, onSubmit: onSubmit)
    }

    /// A focused comment or reply form. The reply target is fixed and Cancel dismisses the whole sheet.
    public init(text: Binding<String>, replyDescription: String? = nil, error: String? = nil,
                busy: Bool = false, disabled: Bool = false, maxLength: Int = 500, placeholder: String,
                onCancel: @escaping () -> Void, onSubmit: @escaping () -> Void) {
        self.init(text: text, placement: .sheet(replyDescription), error: error, busy: busy, disabled: disabled,
                  maxLength: maxLength, placeholder: placeholder, cancel: onCancel, onSubmit: onSubmit)
    }

    private init(text: Binding<String>, placement: Placement, error: String?, busy: Bool, disabled: Bool,
                 maxLength: Int, placeholder: String, cancel: @escaping () -> Void, onSubmit: @escaping () -> Void) {
        self._text = text
        self.placement = placement
        self.error = error
        self.busy = busy
        self.disabled = disabled
        self.maxLength = max(.zero, maxLength)
        self.placeholder = placeholder
        self.cancel = cancel
        self.onSubmit = onSubmit
    }

    private static let detailRows = 1...3
    private static let sheetRows = 2...5
    private static let countThreshold = 0.8
    private var locked: Bool { busy || disabled }
    private var canSubmit: Bool {
        !locked && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.count <= maxLength
    }

    private func submit() {
        if canSubmit { onSubmit() }
    }

    public var body: some View {
        switch placement {
        case .detail(let replyTo):
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                if let replyTo {
                    FlareComposerReplyStrip(senderName: replyTo.author.name, summary: replyTo.text,
                                            label: strings.momentReplyTo, onCancel: cancel)
                        .disabled(locked)
                }
                errorText(size: FlareSizes.fontSizeSm)
                HStack(alignment: .bottom, spacing: FlareSizes.spacingSm) {
                    editor(rows: Self.detailRows, label: replyTo.map { strings.momentReplyToComment($0.author.name, $0.text) })
                    sendButton(expanded: false)
                }
            }
            .onAppear { if !locked && replyTo != nil { focusRequest += 1 } }
            .onChange(of: replyTo?.id) { id in
                if !locked && id != nil { focusRequest += 1 }
            }
        case .sheet(let description):
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                if let description {
                    Text(description)
                        .foregroundColor(FlareColors.of(scheme, brand: brand).textSecondary)
                        .lineLimit(2)
                }
                editor(rows: Self.sheetRows, label: description)
                errorText(size: FlareSizes.fontSizeLg)
                HStack(spacing: FlareSizes.spacingMd) {
                    ButtonView(label: strings.cancel, variant: .secondary, disabled: locked, block: true,
                               maintainTouchTarget: true, action: cancel)
                    sendButton(expanded: true)
                }
                .padding(.top, FlareSizes.spacingSm)
            }
            .padding(.horizontal, FlareSizes.spacingLg)
            .padding(.top, FlareSizes.spacingXs)
            .padding(.bottom, FlareSizes.spacingLg)
            .flareLayerDismissDisabled(busy)
            .onAppear { if !locked { focusRequest += 1 } }
        }
    }

    private func editor(rows: ClosedRange<Int>, label: String?) -> some View {
        TextareaView(text: $text, placeholder: placeholder, size: .sm, rows: rows.lowerBound,
                     maxRows: rows.upperBound, showCount: Double(text.count) >= Double(maxLength) * Self.countThreshold,
                     maxlength: maxLength, disabled: locked, focusRequest: focusRequest)
            .accessibilityLabel(label ?? strings.comment)
            .accessibilityHint(error ?? "")
    }

    @ViewBuilder private func errorText(size: CGFloat) -> some View {
        if let error, !error.isEmpty {
            Text(error)
                .font(.system(size: size))
                .foregroundColor(FlareColors.of(scheme, brand: brand).errorText)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func sendButton(expanded: Bool) -> some View {
        ButtonView(label: error?.isEmpty == false ? strings.retry : strings.send,
                   size: expanded ? .md : .sm, loading: busy, disabled: !canSubmit,
                   block: expanded, maintainTouchTarget: true, action: submit)
            .keyboardShortcut(.return, modifiers: .command)
            .background {
                if canSubmit {
                    Button(action: submit) { EmptyView() }
                        .keyboardShortcut(.return, modifiers: .control)
                        .accessibilityHidden(true)
                }
            }
    }
}
