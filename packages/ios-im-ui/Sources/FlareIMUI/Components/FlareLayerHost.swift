import SwiftUI

private enum FlareLayerDismissKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

public extension EnvironmentValues {
    /// Closes the nearest kit overlay. Pushed pages use their navigation stack's back action.
    var flareLayerDismiss: (() -> Void)? {
        get { self[FlareLayerDismissKey.self] }
        set { self[FlareLayerDismissKey.self] = newValue }
    }
}

private enum FlareLayerWindowKey: EnvironmentKey {
    static let defaultValue: FlareLayerWindow? = nil
}

extension EnvironmentValues {
    var flareLayerWindow: FlareLayerWindow? {
        get { self[FlareLayerWindowKey.self] }
        set { self[FlareLayerWindowKey.self] = newValue }
    }
}

/// Carry the live view to the nearest host, outside the presenting row's scroll/clip bounds.
/// Capturing the environment here preserves the caller's app objects, locale and host wrappers.
private struct FlareLayerEntry: Identifiable {
    let id: UUID
    let active: Bool
    let render: (Bool) -> AnyView
}

private struct FlareLayerEntries: PreferenceKey {
    static let defaultValue: [FlareLayerEntry] = []
    static func reduce(value: inout [FlareLayerEntry], nextValue: () -> [FlareLayerEntry]) {
        value.append(contentsOf: nextValue())
    }
}

private struct FlareLayerIDs: PreferenceKey {
    static let defaultValue: [UUID] = []
    static func reduce(value: inout [UUID], nextValue: () -> [UUID]) {
        value.append(contentsOf: nextValue())
    }
}

struct FlareLayerOutlet<Layer: View>: View {
    let id: UUID
    let layer: Layer
    @Environment(\.flareDestinationActive) private var active
    @Environment(\.self) private var environment

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .preference(key: FlareLayerEntries.self, value: [
                FlareLayerEntry(id: id, active: active) { enabled in
                    AnyView(layer.environment(\.isEnabled, enabled).environment(\.self, environment))
                }
            ])
            .preference(key: FlareLayerIDs.self, value: active ? [id] : [])
    }
}

/// The feedback root and each layer own a separate stack. A nested picker takes over the
/// whole safe area, while the underlying form stays mounted and keeps its draft.
struct FlareLayerHost: ViewModifier {
    @State private var window = FlareLayerWindow()
    @State private var ordered: [UUID] = []

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.flareLayerWindow, window)
            .background(FlareWindowReader(target: window))
            .disabled(!ordered.isEmpty)
            .allowsHitTesting(ordered.isEmpty)
            .accessibilityHidden(!ordered.isEmpty)
            .onPreferenceChange(FlareLayerIDs.self) { present in
                ordered = ordered.filter(present.contains) + present.filter { !ordered.contains($0) }
            }
            .overlayPreferenceValue(FlareLayerEntries.self) { entries in
                ZStack {
                    ForEach(entries) { entry in
                        let top = entry.active && (ordered.last == entry.id || !ordered.contains(entry.id))
                        entry.render(top)
                            .opacity(entry.active ? 1 : 0)
                            .allowsHitTesting(top)
                            .accessibilityHidden(!top)
                            .zIndex(Double(ordered.firstIndex(of: entry.id) ?? ordered.count))
                    }
                }
            }
            .transformPreference(FlareLayerEntries.self) { $0 = [] }
            .transformPreference(FlareLayerIDs.self) { $0 = [] }
            .transformPreference(FlareLayerDismissDisabledKey.self) { $0 = false }
    }
}
