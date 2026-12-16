import AVFoundation
import SwiftUI

struct ComposerMic: ViewModifier {
    let voice: ComposerVoice
    let enabled: Bool
    let blocked: Bool
    let send: ComposerVoice.Send
    @FocusState private var focused: Bool
    @Environment(\.flareAppStrings) private var app

    func body(content: Content) -> some View {
        keyboard(content)
            .overlay {
                if enabled {
                    VoicePressSurface(voice: voice, blocked: blocked, send: send)
                        .accessibilityHidden(true)
                }
            }
            .anchorPreference(key: VoiceMicAnchor.self, value: .bounds) { $0 }
            .accessibilityHint(blocked ? app.voiceFinishEdit : ComposerVoice.Tip.hold(Self.pointer).text(app))
    }

    static var pointer: Bool {
        #if os(macOS)
            true
        #else
            false
        #endif
    }

    private func activate() {
        if enabled { voice.activate(blocked: blocked, send: send) }
    }

    @ViewBuilder private func keyboard(_ content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            content.focused($focused)
                .onKeyPress(keys: [.return, .space], phases: .down) { _ in
                    activate()
                    return .handled
                }
        } else {
            content.focused($focused)
                .background {
                    if focused {
                        Button("", action: activate).keyboardShortcut(.return, modifiers: [])
                            .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
                    }
                }
        }
    }
}

struct ComposerVoiceControls: ViewModifier {
    @ObservedObject var voice: ComposerVoice
    let disabled: Bool
    let blocked: Bool
    let offline: Bool
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .preference(key: VoiceConnection.self, value: VoiceConnection(voice: voice))
            .overlayPreferenceValue(VoiceMicAnchor.self) { anchor in
                if let anchor, voice.mode == .holding || voice.tip != nil {
                    GeometryReader { geometry in
                        VoiceFeedback(voice: voice, mic: geometry[anchor], width: geometry.size.width)
                    }
                    .allowsHitTesting(false)
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0).onChanged { _ in voice.hideTip() },
                including: voice.tip == nil ? .subviews : .all
            )
            .onAppear { voice.capture.sendBlocked = offline }
            .onChange(of: offline) { voice.capture.sendBlocked = $0 }
            .onChange(of: disabled) { if $0 { voice.interrupt() } }
            .onChange(of: blocked) { if $0 { voice.interrupt() } }
            .onChange(of: phase) { if $0 != .active { voice.interrupt() } }
            .onDisappear { voice.interrupt() }
            #if os(iOS)
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) {
                    event in
                    if event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                        == AVAudioSession.InterruptionType.began.rawValue
                    {
                        voice.interrupt()
                    }
                }
            #endif
    }
}
