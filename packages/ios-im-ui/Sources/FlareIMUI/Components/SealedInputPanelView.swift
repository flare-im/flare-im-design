import SwiftUI

public enum FlareSealedKind: String, CaseIterable {
    case pin, password

    func allows(_ value: String) -> Bool {
        value.utf8.count <= 4096 && (self != .pin || value.utf8.allSatisfy { (48...57).contains($0) })
    }
}

/// The body of a one-shot credential sheet. The host supplies the trusted source and prompt.
public struct FlareSealedInputPanel: View {
    private let kind: FlareSealedKind
    private let prompt: String
    private let sourceName: String
    private let sourceIcon: String?
    private let onSubmit: (String) -> Void
    private let onCancel: () -> Void
    @Environment(\.flareStrings) private var strings
    @Environment(\.scenePhase) private var scenePhase
    @State private var secret = ""
    @State private var answered = false

    public init(kind: FlareSealedKind, prompt: String, sourceName: String, sourceIcon: String?,
                onSubmit: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.kind = kind; self.prompt = prompt; self.sourceName = sourceName; self.sourceIcon = sourceIcon
        self.onSubmit = onSubmit; self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            HStack(spacing: FlareSizes.spacingSm) {
                IconView(flareIconNameOrFallback(sourceIcon) ?? "plugin")
                Text(sourceName).foregroundStyle(.secondary)
            }
            InputView(
                text: Binding(get: { secret }, set: { if kind.allows($0), !answered { secret = $0 } }),
                placeholder: prompt, secure: true, numeric: kind == .pin, onSubmit: { finish(submit: true) })
                .accessibilityLabel(prompt)
            HStack {
                Spacer()
                ButtonView(label: strings.cancel, variant: .secondary) { finish(submit: false) }
                ButtonView(label: strings.confirm) { finish(submit: true) }
                    .disabled(secret.isEmpty || answered)
            }
        }
        .padding(FlareSizes.spacingLg)
        .onChange(of: scenePhase) { if $0 != .active { secret = "" } }
        .onDisappear { secret = "" }
    }

    private func finish(submit: Bool) {
        guard !answered, !submit || !secret.isEmpty else { return }
        answered = true
        let value = secret
        secret = ""
        if submit { onSubmit(value) } else { onCancel() }
    }
}
