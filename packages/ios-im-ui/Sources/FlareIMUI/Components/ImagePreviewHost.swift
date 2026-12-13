import SwiftUI

public extension View {
    /// Draw images and videos above the entire shell, including navigation
    /// and the composer. A standalone timeline uses its own bounds instead.
    func flareImagePreviewHost() -> some View {
        modifier(ImagePreviewHost())
    }
}

private enum ImagePreviewOwner: EnvironmentKey {
    static let defaultValue: Binding<FlareMediaSession?>? = nil
}

private extension EnvironmentValues {
    var imagePreviewOwner: Binding<FlareMediaSession?>? {
        get { self[ImagePreviewOwner.self] }
        set { self[ImagePreviewOwner.self] = newValue }
    }
}

private struct ImagePreviewHost: ViewModifier {
    @State private var owner: FlareMediaSession?

    func body(content: Content) -> some View {
        content
            .environment(\.imagePreviewOwner, $owner)
            .disabled(owner != nil)
            .accessibilityHidden(owner != nil)
            .overlay {
                if let owner {
                    ImagePreviewLayer(session: owner, viewer: owner.viewer)
                }
            }
    }
}

/// Only the session that opened a preview can remove it. A nested sheet
/// (e.g. forwarded messages) draws over itself, above the window host.
struct ImagePreviewPresenter: ViewModifier {
    let session: FlareMediaSession
    @ObservedObject var viewer: FlareMediaViewerState
    @Environment(\.imagePreviewOwner) private var owner
    @Environment(\.flareDestinationActive) private var active

    func body(content: Content) -> some View {
        content
            .overlay {
                if owner == nil {
                    ImagePreviewLayer(session: session, viewer: viewer)
                }
            }
            .onChange(of: viewer.presentation?.id) { id in
                guard let owner else { return }
                if id != nil, active {
                    owner.wrappedValue = session
                } else if owner.wrappedValue === session {
                    owner.wrappedValue = nil
                }
            }
            .onChange(of: active) { if !$0 { close() } }
            .onDisappear(perform: close)
    }

    private func close() {
        if owner?.wrappedValue === session { owner?.wrappedValue = nil }
        if viewer.presentation != nil { session.dismiss() }
    }
}

private struct ImagePreviewLayer: View {
    let session: FlareMediaSession
    @ObservedObject var viewer: FlareMediaViewerState
    @Environment(\.flareFeedback) private var feedback
    @Environment(\.flareLayerWindow) private var window
    @State private var restoreFocus: (() -> Void)?

    var body: some View {
        if let image = viewer.presentation {
            FlareMediaViewer(presentation: image, onClose: session.dismiss, downloads: session.downloads)
                .accessibilityAddTraits(.isModal)
                .onAppear {
                    restoreFocus = window?.captureFocus()
                    FlareLayerPlatform.endEditing()
                    feedback?.layerPresented(image.id, kind: .modal)
                }
                .onDisappear {
                    let restore = restoreFocus
                    restoreFocus = nil
                    feedback?.layerDismissed(image.id)
                    DispatchQueue.main.async {
                        if viewer.presentation == nil { restore?() }
                    }
                }
                .overlay {
                    if let feedback {
                        Color.clear.allowsHitTesting(false)
                            .modifier(FlareToastLayer(feedback: feedback, presenter: .layer(image.id)))
                    }
                }
                .id(image.id)
        }
    }
}
