import SwiftUI
import UniformTypeIdentifiers

public extension View {
    /// Only the active desktop composer accepts system file providers.
    func flareAttachmentDrop(enabled: Bool, receive: @escaping ([NSItemProvider]) -> Void) -> some View {
        onDrop(of: enabled ? [UTType.fileURL, .data] : [], isTargeted: nil) { providers in
            guard enabled, !providers.isEmpty else { return false }
            receive(providers)
            return true
        }
    }
}

/// Content of a confirmation sheet. The host owns local files, their order and the draft across retries.
/// Only images and playable videos omit raw filenames/sizes in the primary preview; files and failed previews keep
/// recognizable metadata. Captions expand on demand unless a draft is already present. With `original` images offer
/// 原图: off sends them compressed, on as they are; the host reads the binding when it sends.
public struct ComposerMediaPreviewView: View {
    public enum Kind: Sendable { case images, video, file }

    private let items: [FlareMediaUploadItem]
    private let kind: Kind
    @Binding private var caption: String
    private let readOnce: Binding<Bool>?
    private let original: Binding<Bool>?
    private let notice: String?
    private let error: String?
    private let sendBlocked: Bool
    private let onRemove: (String) -> Void
    private let onPreview: ((String) -> Void)?
    private let onCancel: () -> Void
    private let onSend: () -> Void
    @State private var captionExpanded = false
    @Environment(\.flareSheetViewportHeight) private var viewportHeight
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(items: [FlareMediaUploadItem], kind: Kind, caption: Binding<String>, readOnce: Binding<Bool>? = nil,
                notice: String? = nil,
                error: String? = nil, sendBlocked: Bool = false, onRemove: @escaping (String) -> Void,
                onPreview: ((String) -> Void)? = nil, onCancel: @escaping () -> Void, onSend: @escaping () -> Void,
                original: Binding<Bool>? = nil) {
        self.items = items
        self.original = original
        self.kind = kind
        _caption = caption
        self.readOnce = readOnce
        self.notice = notice
        self.error = error
        self.sendBlocked = sendBlocked
        self.onRemove = onRemove
        self.onPreview = onPreview
        self.onCancel = onCancel
        self.onSend = onSend
    }

    private var captionPrompt: String {
        kind == .images ? strings.composerImageCaption : strings.composerVideoCaption
    }

    private var isReadOnce: Bool { readOnce?.wrappedValue == true }
    private var hasCaption: Bool { !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var showsCaptionField: Bool {
        kind != .file && !items.isEmpty && !isReadOnce && (captionExpanded || hasCaption)
    }
    private var showsCaptionTrigger: Bool {
        kind != .file && !items.isEmpty && !isReadOnce && !showsCaptionField
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if let notice { StatusBannerView(text: notice) }
            if items.count == 1, let item = items.first {
                singleAttachment(item)
            } else if !items.isEmpty {
                MediaUploadView(title: kind == .images ? strings.composerImagePreview : nil, items: items,
                                layout: kind == .images ? .images : .files, onRemove: onRemove, onPreview: onPreview)
            }
            if !items.isEmpty, (original != nil && kind == .images && !isReadOnce) ||
                (readOnce != nil && kind == .images && items.count == 1) || showsCaptionTrigger {
                HStack(spacing: FlareSizes.spacingXs) {
                    if let original, kind == .images, !isReadOnce {
                        Toggle(strings.composerOriginalImage, isOn: original)
                            .toggleStyle(CompactChipToggleStyle(colors: colors))
                    }
                    if let readOnce, kind == .images, items.count == 1 {
                        Toggle(strings.messageReadOnce, isOn: readOnce)
                            .toggleStyle(CompactChipToggleStyle(colors: colors, icon: "eye"))
                            .disabled(!readOnce.wrappedValue && hasCaption)
                    }
                    if showsCaptionTrigger {
                        Button { captionExpanded = true } label: {
                            HStack(spacing: FlareSizes.spacingXs) {
                                FlareIconImage(name: "edit", size: FlareSizes.iconSizeSm)
                                    .foregroundColor(colors.textSecondary)
                                Text(captionPrompt).lineLimit(1)
                            }
                            .font(.system(size: FlareSizes.fontSizeSm, weight: .medium))
                            .foregroundColor(colors.textSecondary)
                            .padding(.horizontal, FlareSizes.spacingMd)
                            .padding(.vertical, FlareSizes.spacingXs)
                            .frame(minHeight: FlareSizes.touchTarget)
                            .background(colors.bgSecondary, in: Capsule())
                            .overlay(Capsule().strokeBorder(colors.borderHover, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(captionPrompt)
                    }
                }
            }
            if isReadOnce, !items.isEmpty {
                Text(strings.messageReadOnceHint)
                    .font(.system(size: FlareSizes.fontSizeXs))
                    .foregroundColor(colors.textSecondary)
            }
            if showsCaptionField {
                InputView(text: $caption, placeholder: captionPrompt, multiline: true)
                    .multilineLines(2...4)
                    .accessibilityLabel(captionPrompt)
            }
            if let error { StatusBannerView(text: error, tone: .danger) }
            Divider()
            HStack(spacing: FlareSizes.spacingSm) {
                Spacer(minLength: 0)
                ButtonView(label: strings.cancel, variant: .secondary, action: onCancel)
                ButtonView(label: strings.send, disabled: items.isEmpty || sendBlocked, action: onSend)
            }
        }
        .padding(.horizontal, FlareSizes.spacingLg)
        .padding(.bottom, FlareSizes.spacingLg)
    }

    private func singleAttachment(_ item: FlareMediaUploadItem) -> some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
        let previewCap = min(280, max(132, (viewportHeight ?? 760) * 0.34))
        return Group {
            if kind == .images, let picture = item.thumbnail {
                ZStack(alignment: .topTrailing) {
                    Button { onPreview?(item.id) } label: {
                        picture.resizable().scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: previewCap)
                    }
                    .buttonStyle(.plain)
                    .disabled(onPreview == nil || isReadOnce)
                    .accessibilityLabel("\(strings.pluginFilePreview): \(item.name)")
                    IconButtonView(icon: "close", accessibilityLabel: "\(strings.pluginFileRemove): \(item.name)") {
                        onRemove(item.id)
                    }
                    .padding(FlareSizes.spacingXs)
                }
            } else if kind == .video, let preview = onPreview {
                ZStack(alignment: .topTrailing) {
                    Button { preview(item.id) } label: {
                        ZStack {
                            if let poster = item.thumbnail {
                                poster.resizable().scaledToFit()
                            } else {
                                colors.bgSecondary
                            }
                            VStack(spacing: FlareSizes.spacingXs) {
                                FlareIconImage(name: "play", size: FlareSizes.iconSizeXl)
                                    .foregroundColor(.white)
                                    .frame(width: 56, height: 56)
                                    .background(colors.scrim, in: Circle())
                                Text(strings.play)
                                    .font(.system(size: FlareSizes.fontSizeXs, weight: .medium))
                                    .foregroundColor(colors.textPrimary)
                                    .padding(.horizontal, FlareSizes.spacingSm)
                                    .padding(.vertical, FlareSizes.spacing3xs)
                                    .background(colors.bgPrimary.opacity(0.9), in: Capsule())
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 132, maxHeight: previewCap)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(strings.play): \(item.name)")
                    IconButtonView(icon: "close", accessibilityLabel: "\(strings.pluginFileRemove): \(item.name)") {
                        onRemove(item.id)
                    }
                    .padding(FlareSizes.spacingXs)
                }
            } else {
                let fallbackIcon = kind == .images ? "image" : kind == .video ? "video" : "file"
                let fallbackReason = kind == .images ? strings.imageLoadFailed : kind == .video ? strings.videoLoadFailed : nil
                HStack(spacing: FlareSizes.spacingSm) {
                    FlareIconImage(name: fallbackIcon, size: FlareSizes.iconSizeMd)
                        .foregroundColor(colors.textSecondary)
                    VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                        Text(verbatim: item.name)
                            .lineLimit(2)
                            .foregroundColor(colors.textPrimary)
                        if let status = item.statusText {
                            Text(verbatim: status)
                                .font(.system(size: FlareSizes.fontSizeXs))
                                .foregroundColor(colors.textSecondary)
                        }
                        if let fallbackReason {
                            Text(fallbackReason)
                                .font(.system(size: FlareSizes.fontSizeXs))
                                .foregroundColor(colors.errorText)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    IconButtonView(icon: "close", accessibilityLabel: "\(strings.pluginFileRemove): \(item.name)") {
                        onRemove(item.id)
                    }
                }
                .padding(FlareSizes.spacingMd)
            }
        }
        .background(colors.bgSecondary, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(colors.borderPrimary))
    }
}

private struct CompactChipToggleStyle: ToggleStyle {
    let colors: FlareColors
    var icon: String? = nil

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: FlareSizes.spacingXs) {
                if let icon {
                    FlareIconImage(name: icon, size: FlareSizes.iconSizeSm)
                        .foregroundColor(on ? colors.primaryText : colors.textSecondary)
                } else {
                    ZStack {
                        Circle()
                            .fill(on ? colors.primary : Color.clear)
                            .overlay(Circle().strokeBorder(on ? colors.primary : colors.textSecondary, lineWidth: 1.5))
                        if on {
                            FlareIconImage(name: "check", size: 10)
                                .foregroundColor(.white)
                        }
                    }
                    .frame(width: 15, height: 15)
                }
                configuration.label.lineLimit(1)
            }
            .font(.system(size: FlareSizes.fontSizeSm, weight: .medium))
            .foregroundColor(on ? colors.primaryText : colors.textSecondary)
            .padding(.horizontal, FlareSizes.spacingMd)
            .padding(.vertical, FlareSizes.spacingXs)
            .frame(minHeight: FlareSizes.touchTarget)
            .background(on ? colors.bgSelected : colors.bgSecondary, in: Capsule())
            .overlay(Capsule().strokeBorder(on ? colors.borderSelected : colors.borderPrimary))
        }
        .buttonStyle(.plain)
    }
}
