import SwiftUI

struct VoiceScope: Equatable {
    let account: String
    let conversation: String
}

/// Collect both siblings from the same render pass. A new .id on the composer must
/// never see the previous timeline's scope, even for a single frame.
struct VoiceConnection: PreferenceKey, Equatable {
    var scope: VoiceScope?
    var voice: ComposerVoice?
    static let defaultValue = VoiceConnection()

    static func reduce(value: inout VoiceConnection, nextValue: () -> VoiceConnection) {
        let next = nextValue()
        value.scope = next.scope ?? value.scope
        value.voice = next.voice ?? value.voice
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.scope == rhs.scope && lhs.voice === rhs.voice
    }
}

/// Drafts live only for the lifetime of this chat pane and account.
@MainActor
final class VoiceDrafts: ObservableObject {
    private var drafts: [String: InlineVoiceCapture] = [:]
    private var scope: VoiceScope?
    private var current: ComposerVoice?

    func connect(_ voice: ComposerVoice?, to next: VoiceScope?) {
        guard scope != next || current !== voice else { return }
        if let current, let scope {
            current.interrupt()
            if current.capture.state != .idle { drafts[scope.conversation] = current.capture }
            if current === voice { current.restore(InlineVoiceCapture()) }
        }
        if let next, let scope, scope.account != next.account { drafts.removeAll() }
        current = voice
        if let next {
            scope = next
            if let voice, let draft = drafts.removeValue(forKey: next.conversation), draft.state != .idle {
                voice.restore(draft)
            }
        } else {
            current = nil
        }
    }
}

struct VoiceDraftHost: ViewModifier {
    @StateObject private var drafts = VoiceDrafts()

    func body(content: Content) -> some View {
        content.onPreferenceChange(VoiceConnection.self) { connection in
            drafts.connect(connection.voice, to: connection.scope)
        }
        .transformPreference(VoiceConnection.self) { $0 = .defaultValue }
    }
}
