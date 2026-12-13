import SwiftUI

/// Location wording for the same saved copy in the menu, file sheet and preview.
public func flareMediaLocateLabel(wide: Bool, strings: FlareStrings) -> String {
    wide ? strings.showInFolder : strings.messageActionLocate
}

extension EnvironmentValues {
    /// A standalone control can be embedded without a shell or an overlay host.
    var mediaLocateTitle: String {
        let wide = (flareShellResponsiveMode == nil && flareOverlayHostSize == nil) || !flareCompactOverlays
        return flareMediaLocateLabel(wide: wide, strings: flareStrings)
    }
}

extension FlareMediaDownloadState {
    var hasIssue: Bool { status == .failed || status == .moved }

    public func issueLabel(strings: FlareStrings) -> String? {
        switch status {
        case .moved: return "\(strings.mediaFileMoved) · \(strings.mediaResave)"
        case .failed: return strings.mediaDownloadFailed
        default: return nil
        }
    }
}

/// A retry stays with the item that failed. Never start a save simply because a lookup missed.
struct MediaDownloadIssueView: View {
    let state: FlareMediaDownloadState?
    let retry: (() -> Void)?
    var position: String? = nil
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareMessageBodyForeground) private var foreground
    @ScaledMetric(relativeTo: .caption) private var size = FlareSizes.fontSizeSm

    var body: some View {
        if let label = state?.issueLabel(strings: strings) {
            let text = position.map { "\($0) · \(label)" } ?? label
            let colors = FlareColors.of(scheme, brand: brand)
            let title = Text(verbatim: text).font(.system(size: size, weight: .medium))
                .foregroundColor(foreground ?? colors.errorText)
                .fixedSize(horizontal: false, vertical: true)
            if let retry {
                Button(action: retry) {
                    title.flareTouchTarget()
                }
                .buttonStyle(.plain)
                .accessibilityHint(state?.failureHint ?? strings.retry)
            } else {
                title
            }
        }
    }
}

/// A failure in the menu remains actionable on the originating row after the menu closes.
struct MessageMediaIssues: ViewModifier {
    let state: FlareMediaDownloadState?
    let messageId: String?
    let gallery: FlareImageGallerySource?
    let retry: (() -> Void)?
    @Environment(\.flareStrings) private var strings

    func body(content: Content) -> some View {
        if let gallery, !gallery.states.isEmpty, let messageId,
           let row = gallery.row ?? gallery.messages.first(where: { $0.id == messageId }),
           let album = row.content as? FlareImageGroupContent {
            VStack(alignment: .leading, spacing: .zero) {
                content
                ForEach(album.images.indices, id: \.self) { index in
                    if let key = flareMediaDownloadStateKey(row, imageIndex: index),
                       let issue = gallery.states[key], issue.hasIssue {
                        MediaDownloadIssueView(state: issue, retry: gallery.downloadAction(row, index: index),
                                               position: strings.imagePreviewPosition(index + 1, album.images.count))
                    }
                }
            }
        } else if state?.hasIssue == true {
            VStack(alignment: .leading, spacing: .zero) {
                content
                MediaDownloadIssueView(state: state, retry: retry)
            }
        } else {
            content
        }
    }
}
