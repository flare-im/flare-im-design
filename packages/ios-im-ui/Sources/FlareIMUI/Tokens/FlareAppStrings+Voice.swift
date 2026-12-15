import Foundation

/// Composer copy uses the active app language, including when a resource overlay is installed.
extension FlareAppStrings {
    private var englishVoice: Bool { localeTag == Self.enUS.localeTag }

    func voiceHoldHint(pointer: Bool) -> String {
        if pointer { return englishVoice ? "Hold the left mouse button to talk" : "按住鼠标左键说话" }
        return englishVoice ? "Hold to talk, release to send" : "按住说话，松开发送"
    }

    var voiceFinishEdit: String { englishVoice ? "Finish editing or replying first" : "请先完成当前编辑或回复" }
    var voiceCancelled: String { englishVoice ? "Recording cancelled" : "已取消录音" }
    var voiceShortRelease: String { englishVoice ? "Recording too short to send" : "说话时间太短，未发送" }
    var voiceContinueShort: String { englishVoice ? "Too short. Continue recording." : "录音太短，请继续" }
    var voiceReleaseSend: String { englishVoice ? "Release to send" : "松开发送" }
    var voiceReleaseKeep: String { englishVoice ? "Release to keep" : "松开保留" }

    func voiceMove(pointer: Bool, cancelling: Bool) -> String {
        if cancelling {
            if pointer { return englishVoice ? "Move back to keep recording" : "移回继续录音" }
            return englishVoice ? "Slide back to keep recording" : "滑回继续录音"
        }
        if pointer { return englishVoice ? "Move up to cancel" : "上移取消" }
        return englishVoice ? "Slide up to cancel" : "上滑取消"
    }

    func voiceCountdown(_ seconds: Int) -> String {
        englishVoice ? "Sending in \(seconds)s" : "\(seconds) 秒后自动发送"
    }
}

extension ComposerVoice.Tip {
    func text(_ copy: FlareAppStrings) -> String {
        switch self {
        case .hold(let pointer): return copy.voiceHoldHint(pointer: pointer)
        case .finishEdit: return copy.voiceFinishEdit
        case .short: return copy.voiceShortRelease
        case .cancelled: return copy.voiceCancelled
        }
    }
}
