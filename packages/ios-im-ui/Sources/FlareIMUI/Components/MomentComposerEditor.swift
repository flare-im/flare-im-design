import SwiftUI

/// The text and an unconfirmed location stay with the editor while its caller
/// replaces the image list or reports a failed attempt.
struct MomentComposerDraft {
    var text = ""
    var editingLocation = false
    var location = ""

    var body: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    func canPost(hasImages: Bool, busy: Bool, submitDisabled: Bool) -> Bool {
        !busy && !submitDisabled && (hasImages || !body.isEmpty)
    }

    mutating func edit(_ value: String?) {
        location = value ?? ""
        editingLocation = true
    }

    mutating func confirmLocation() -> String? {
        guard editingLocation else { return nil }
        editingLocation = false
        return location.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct MomentComposerEditor<Images: View>: View {
    let layout: MomentComposerLayout
    let colors: FlareColors
    let busy: Bool
    let hasImages: Bool
    let submitDisabled: Bool
    let submitError: String?
    let location: String?
    let locationPlaceholder: String?
    let visibility: String?
    let onSubmit: ((String) -> Void)?
    let onCancel: (() -> Void)?
    let onPickLocation: (() -> Void)?
    let locationInput: Binding<String>?
    let onPickVisibility: (() -> Void)?
    @ViewBuilder let images: () -> Images

    @Environment(\.flareStrings) private var strings
    @State private var draft = MomentComposerDraft()
    @State private var locationFocus = 0
    @FocusState private var writing: Bool
    @AccessibilityFocusState private var focusLocationRow: Bool

    private var canPost: Bool {
        draft.canPost(hasImages: hasImages, busy: busy, submitDisabled: submitDisabled)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if layout == .page {
                FlarePageHeader(title: strings.momentPublishTitle, back: onCancel, backDisabled: busy,
                                actions: ButtonView(label: strings.post, size: .sm, disabled: !canPost,
                                                    appearance: .text, maintainTouchTarget: true, action: submit))
                ScrollView { editor }
            } else {
                HStack {
                    ButtonView(label: strings.cancel, variant: .ghost, size: .sm, disabled: busy,
                               maintainTouchTarget: true, action: onCancel)
                    Spacer(minLength: .zero)
                    ButtonView(label: strings.post, size: .sm, disabled: !canPost,
                               maintainTouchTarget: true, action: submit)
                }
                .padding(.horizontal, FlareSizes.spacing2md).padding(.vertical, FlareSizes.spacingSm)
                divider
                editor
            }
        }
    }

    private var divider: some View { Rectangle().fill(colors.borderPrimary).frame(height: 1) }

    private var pageField: some View {
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
        let prompt = Text(strings.momentPublishPlaceholder).foregroundColor(colors.textSecondary)
        return TextField(strings.momentContentLabel, text: $draft.text, prompt: prompt, axis: .vertical)
            .accessibilityLabel(strings.momentContentLabel)
            .textFieldStyle(.plain)
            .font(.system(size: FlareSizes.fontSizeXl))
            .foregroundColor(colors.textPrimary)
            .lineLimit(4...8)
            .padding(.horizontal, 13)
            .padding(.vertical, FlareSizes.spacingSm)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(shape.fill(colors.bgTertiary))
            .overlay {
                if writing { shape.strokeBorder(colors.borderSelected, lineWidth: FlareSizes.componentFocusRingWidth) }
            }
            .padding(.horizontal, FlareSizes.controlPadXMd)
            .padding(.top, FlareSizes.controlPadXMd + FlareSizes.spacingSm)
            .padding(.bottom, FlareSizes.spacingSm)
            .disabled(busy)
            .focused($writing)
            .onAppear { writing = !busy }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if let submitError, !submitError.isEmpty, !busy {
                StatusBannerView(text: submitError, tone: .danger, dot: false,
                                 actionText: canPost ? strings.retry : nil, onAction: submit)
                    .padding(.horizontal, FlareSizes.spacingLg).padding(.top, FlareSizes.spacingMd)
            }
            if layout == .page {
                pageField
            } else {
                TextField(strings.momentTextHint, text: $draft.text, axis: .vertical)
                    .font(.system(size: FlareSizes.fontSizeXl))
                    .foregroundColor(colors.textPrimary)
                    .textFieldStyle(.plain)
                    .padding(FlareSizes.spacing2md)
                    .disabled(busy)
                    .lineLimit(4...)
            }
            images()
            divider
            locationRow
            divider
            row(icon: "globe", label: visibility ?? strings.pickVisibility, onTap: onPickVisibility)
            if layout == .page { divider }
        }
    }

    @ViewBuilder private var locationRow: some View {
        if draft.editingLocation {
            HStack(spacing: FlareSizes.spacingXs) {
                InputView(text: $draft.location, placeholder: locationPlaceholder ?? strings.pickLocation,
                          disabled: busy, clearable: true, size: .sm, focusRequest: locationFocus,
                          onSubmit: confirmLocation)
                    .accessibilityLabel(strings.pickLocation)
                    .onAppear { locationFocus += 1 }
                IconButtonView(icon: "check", accessibilityLabel: strings.confirm, size: .sm,
                               disabled: busy, action: confirmLocation)
                IconButtonView(icon: "close", accessibilityLabel: strings.cancel, size: .sm, disabled: busy) {
                    draft.editingLocation = false
                    focusLocationRow = true
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, FlareSizes.spacing2md).padding(.vertical, FlareSizes.spacingXs)
        } else {
            let value = locationInput?.wrappedValue ?? location ?? ""
            row(icon: flareIconSymbol("location"), label: value.isEmpty ? strings.pickLocation : value,
                onTap: locationInput == nil ? onPickLocation : editLocation)
                .accessibilityFocused($focusLocationRow)
        }
    }

    private func editLocation() {
        guard !busy else { return }
        draft.edit(locationInput?.wrappedValue)
    }

    private func confirmLocation() {
        guard !busy, let value = draft.confirmLocation() else { return }
        locationInput?.wrappedValue = value
        focusLocationRow = true
    }

    private func submit() {
        guard canPost else { return }
        if let value = draft.confirmLocation() { locationInput?.wrappedValue = value }
        onSubmit?(draft.body)
    }

    private func row(icon: String, label: String, onTap: (() -> Void)?) -> some View {
        Button { onTap?() } label: {
            HStack(spacing: FlareSizes.spacing2sm) {
                Image(systemName: icon).font(.system(size: FlareSizes.iconSizeMd))
                Text(label).font(.system(size: FlareSizes.fontSizeLg))
                Spacer(minLength: .zero)
            }
            .foregroundColor(colors.textSecondary)
            .padding(.horizontal, FlareSizes.spacing2md).padding(.vertical, FlareSizes.spacingMd)
            .flareTouchTarget()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(busy || onTap == nil)
    }
}
