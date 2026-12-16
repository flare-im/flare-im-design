import SwiftUI

public struct FlareRichMarkdownLabels: Sendable {
    public let bold: String
    public let italic: String
    public let code: String
    public let list: String
    public let link: String

    public init(bold: String, italic: String, code: String, list: String, link: String) {
        self.bold = bold; self.italic = italic; self.code = code; self.list = list; self.link = link
    }

    /// The formatting keys' names from the kit copy (as Compose `richMarkdownLabels`).
    public init(_ strings: FlareStrings = FlareStrings()) {
        self.init(bold: strings.composerFormatBold, italic: strings.composerFormatItalic, code: strings.composerFormatCode,
                  list: strings.composerFormatBullet, link: strings.composerFormatLink)
    }
}

/// The rich (RichDoc/Markdown) text field with a formatting bar, optional live
/// preview, and length limit. Spec: Composer/RichMarkdownInput
/// (`RichMarkdownInputView`). Used inside ``ComposerView``.
public struct RichMarkdownInputView: View {
    @Binding private var text: String
    private let disabled: Bool
    private let formattingPreview: Bool
    private let showFormatBar: Bool
    private let maxLength: Int?
    private let placeholder: String
    private let explicitLabels: FlareRichMarkdownLabels?
    @Environment(\.flareStrings) private var strings
    private var labels: FlareRichMarkdownLabels { explicitLabels ?? FlareRichMarkdownLabels(strings) }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareControlMetrics) private var controls

    public init(
        text: Binding<String>,
        disabled: Bool = false,
        formattingPreview: Bool = false,
        showFormatBar: Bool = true,
        maxLength: Int? = nil,
        placeholder: String = "",
        labels: FlareRichMarkdownLabels? = nil
    ) {
        self._text = text
        self.disabled = disabled
        self.formattingPreview = formattingPreview
        self.showFormatBar = showFormatBar
        self.maxLength = maxLength
        self.placeholder = placeholder
        explicitLabels = labels
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            if showFormatBar && !disabled { formatBar(colors) }

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder).foregroundColor(colors.textTertiary)
                        .font(.system(size: FlareSizes.fontSizeLg)).padding(.top, 2)
                }
                TextField("", text: $text, axis: .vertical)
                    .lineLimit(1...6)
                    .disabled(disabled)
                    .font(.system(size: FlareSizes.fontSizeLg))
                    .foregroundColor(colors.textPrimary)
            }

            if let maxLength {
                HStack {
                    Spacer()
                    Text("\(text.count)/\(maxLength)")
                        .font(.system(size: FlareSizes.fontSizeXs))
                        .foregroundColor(text.count >= maxLength ? colors.errorText : colors.textTertiary)
                }
            }

            if formattingPreview && !text.trimmingCharacters(in: .whitespaces).isEmpty {
                Divider()
                MarkdownPreviewView(content: text)
            }
        }
    }

    private func formatBar(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacingSm) {
            fmt(labels.bold, "bold") { wrap("**", "**") }
            fmt(labels.italic, "italic") { wrap("*", "*") }
            fmt(labels.code, "chevron.left.forwardslash.chevron.right") { wrap("`", "`") }
            fmt(labels.list, "list.bullet") { text += "\n- " }
            fmt(labels.link, "link") { wrap("[", "](url)") }
        }
    }

    private func fmt(_ label: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            let side = controls.phone ? FlareSizes.touchTargetMin : nil
            Image(systemName: icon)
                .font(.system(size: controls.phone ? FlareSizes.iconSizeLg : FlareSizes.iconSizeSm))
                .frame(minWidth: side, minHeight: side)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func wrap(_ l: String, _ r: String) {
        text = text.isEmpty ? l + r : l + text + r
    }
}
