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
/// Only images can open a local preview. Files have no caption field. With `original` images offer 原图: off sends
/// them compressed, on as they are; the host reads the binding when it sends.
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

    public var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            if let notice { StatusBannerView(text: notice) }
            if items.count == 1, let item = items.first {
                singleAttachment(item)
            } else if !items.isEmpty {
                MediaUploadView(title: kind == .images ? strings.composerImagePreview : nil, items: items,
                                layout: kind == .images ? .images : .files, onRemove: onRemove, onPreview: onPreview)
            }
            if let readOnce, kind == .images, items.count == 1 {
                Toggle(strings.messageReadOnce, isOn: readOnce)
                    .toggleStyle(FlareSwitchStyle(size: .md, fillsRow: true))
                    .disabled(!caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if readOnce.wrappedValue { Text(strings.messageReadOnceHint) }
            }
            if let original, kind == .images, !items.isEmpty {
                Toggle(strings.composerOriginalImage, isOn: original)
                    .toggleStyle(FlareSwitchStyle(size: .md, fillsRow: true))
            }
            if kind != .file, !items.isEmpty, readOnce?.wrappedValue != true {
                let prompt = kind == .images ? strings.composerImageCaption : strings.composerVideoCaption
                InputView(text: $caption, placeholder: prompt, multiline: true)
                    .multilineLines(2...4)
                    .accessibilityLabel(prompt)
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
        return VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                if let picture = item.thumbnail {
                    Button { onPreview?(item.id) } label: {
                        picture.resizable().scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: viewportHeight.map { $0 * 0.37 }
                                    ?? FlareSizes.componentMediaImageMaxWidth)
                    }
                    .buttonStyle(.plain)
                    .disabled(onPreview == nil)
                    .accessibilityLabel("\(strings.pluginFilePreview): \(item.name)")
                    .padding(.horizontal, FlareSizes.touchTargetMin)
                } else {
                    Color.clear.frame(height: FlareSizes.touchTargetMin)
                }
                IconButtonView(icon: "close", accessibilityLabel: "\(strings.pluginFileRemove): \(item.name)") {
                    onRemove(item.id)
                }
            }
            HStack(spacing: FlareSizes.spacingSm) {
                Text(verbatim: item.name).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                if let status = item.statusText { Text(verbatim: status).fixedSize() }
            }
            .foregroundColor(colors.textSecondary)
            .padding(FlareSizes.spacingMd)
        }
        .background(colors.bgSecondary, in: shape)
        .overlay(shape.strokeBorder(colors.borderPrimary))
    }
}
