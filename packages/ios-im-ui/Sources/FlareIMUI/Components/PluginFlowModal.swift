import SwiftUI

public enum FlarePluginFlowOpen: Equatable { case opened, duplicate, unavailable }

public struct FlarePluginFlowStack<Content> {
    public struct Entry: Identifiable {
        public let id: String
        public let content: Content
    }

    public private(set) var entries: [Entry] = []
    public init() {}

    public mutating func open(id: String, parent: String?, content: Content) -> FlarePluginFlowOpen {
        if entries.contains(where: { $0.id == id }) { return .duplicate }
        guard entries.count < 3, entries.last?.id == parent else { return .unavailable }
        entries.append(Entry(id: id, content: content))
        return .opened
    }

    /// Closing a provider also dismisses the layers it opened.
    public mutating func close(_ id: String) -> Content? {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return nil }
        let content = entries[index].content
        entries.removeSubrange(index...)
        return content
    }
}

/// An overlay that keeps the source and covered provider views mounted.
public struct FlarePluginFlowModal<Content: View>: View {
    private let providerName: String
    private let providerIcon: String?
    private let onClose: () -> Void
    private let content: Content
    @Environment(\.flareStrings) private var strings

    public init(providerName: String, providerIcon: String?, onClose: @escaping () -> Void,
                @ViewBuilder content: () -> Content) {
        self.providerName = providerName; self.providerIcon = providerIcon; self.onClose = onClose
        self.content = content()
    }

    public var body: some View {
        FullScreenView(label: providerName, onClose: onClose) {
            VStack(spacing: 0) {
                HStack(spacing: FlareSizes.spacingSm) {
                    IconView(flareIconNameOrFallback(providerIcon) ?? "plugin")
                    Text(providerName).lineLimit(2).accessibilityAddTraits(.isHeader)
                    Spacer()
                    IconButtonView(icon: "close", accessibilityLabel: strings.close, action: onClose)
                }
                .padding(.horizontal, FlareSizes.spacingLg)
                .padding(.vertical, FlareSizes.spacingSm)
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
