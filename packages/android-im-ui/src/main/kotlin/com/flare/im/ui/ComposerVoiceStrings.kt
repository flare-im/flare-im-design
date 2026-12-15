package com.flare.im.ui

/** Composer copy follows the app's selected language, including when it differs from the device. */
private fun FlareAppStrings.voiceText(zh: String, en: String) = if (localeTag.startsWith("en")) en else zh

internal val FlareAppStrings.voiceHoldTip get() = voiceText("按住说话，松开发送", "Hold to talk, release to send")
internal val FlareAppStrings.voiceHoldMouseTip get() = voiceText("按住鼠标左键说话", "Hold the left mouse button to talk")
internal val FlareAppStrings.voiceReleaseSend get() = voiceText("松开发送", "Release to send")
internal val FlareAppStrings.voiceReleaseKeep get() = voiceText("松开保留", "Release to keep")
internal val FlareAppStrings.voiceReleaseCancel get() = voiceText("松开取消", "Release to cancel")
internal val FlareAppStrings.voiceSlideCancel get() = voiceText("上滑取消", "Slide up to cancel")
internal val FlareAppStrings.voiceMoveCancel get() = voiceText("上移取消", "Move up to cancel")
internal val FlareAppStrings.voiceSlideResume get() = voiceText("滑回继续录音", "Slide back to keep recording")
internal val FlareAppStrings.voiceMoveResume get() = voiceText("移回继续录音", "Move back to keep recording")
internal val FlareAppStrings.voiceFinishEdit get() = voiceText("请先完成当前编辑或回复", "Finish editing or replying first")
internal val FlareAppStrings.voiceShortNotSent get() = voiceText("说话时间太短，未发送", "Recording too short. Nothing was sent.")
internal val FlareAppStrings.voiceCancelled get() = voiceText("已取消录音", "Recording canceled")
internal val FlareAppStrings.voiceAutoSend get() = voiceText("{seconds} 秒后自动发送", "Sending in {seconds} s")
internal val FlareAppStrings.voiceInterrupted get() = voiceText("录音已暂停", "Recording paused")
