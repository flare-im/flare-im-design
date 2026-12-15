import SwiftUI

/// Block navigation before handing a link to either a host or the system.
struct LinkWarningView: ViewModifier {
    @Binding var warning: FlareLinkMismatch?
    @Environment(\.flareAppStrings) private var strings

    func body(content: Content) -> some View {
        content.flareModal(item: $warning, title: strings.chatLinkSourceWarning,
                           footer: AnyView(ButtonView(label: strings.chatBackToChat, block: true) {
                               warning = nil
                           })) { problem in
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                Text(strings.chatLinkMismatch)
                Text(strings.chatLinkSource).foregroundStyle(.secondary)
                Text(verbatim: problem.source).environment(\.layoutDirection, .leftToRight)
                Text(strings.chatLinkDestination).foregroundStyle(.secondary)
                Text(verbatim: problem.destination).environment(\.layoutDirection, .leftToRight)
            }
        }
    }
}

struct RichLinkWarningPresenter: ViewModifier {
    let warnings: [URL: FlareLinkMismatch]
    @State private var warning: FlareLinkMismatch?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        if warnings.isEmpty {
            content
        } else {
            content.environment(\.openURL, OpenURLAction { url in
                if let problem = warnings[url] { warning = problem }
                else { openURL(url) }
                return .handled
            })
            .modifier(LinkWarningView(warning: $warning))
        }
    }
}

struct CheckedLinkCardView: View {
    @Environment(\.flareStrings) private var kit
    let card: FlareLinkCardContent
    let mediaAction: (() -> Void)?
    let onOpenLink: ((String) -> Void)?
    @State private var warning: FlareLinkMismatch?
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.openURL) private var openURL

    var body: some View {
        let target = safeExternalURL(card.url).flatMap(URL.init(string:))
        // A title or description is free text. Only siteName claims a source.
        let mismatch = target.flatMap { FlareLinkMismatch.check($0, label: card.siteName) }
        let domain = mismatch == nil ? (target?.host ?? "") : strings.chatLinkSourceWarning
        LinkCardMessageView(title: card.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (target?.absoluteString ?? kit.previewLink) : card.title, domain: domain,
                            thumb: card.imageURL, description: card.description, onOpen: target.map { url in
            {
                if let mismatch { warning = mismatch }
                else if let mediaAction { mediaAction() }
                else if let onOpenLink { onOpenLink(url.absoluteString) }
                else { openURL(url) }
            }
        })
        .modifier(LinkWarningView(warning: $warning))
    }
}
