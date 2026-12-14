package com.flare.im.ui

enum class MessageAvatarPlacement { Leading, Trailing }

/** A message owns its avatar, sender label and corner irrespective of its neighbours. */
data class MessageRowPresentation(
    val showAvatar: Boolean = false,
    val showSenderName: Boolean = false,
    val avatarPlacement: MessageAvatarPlacement = MessageAvatarPlacement.Leading,
    val tail: Boolean = false,
) {
    val reserveAvatarSpace: Boolean get() = showAvatar
}

/** Sender presentation from spec/message-grouping-vectors.json. Centred notices have no sender. */
fun messageRowPresentation(
    message: FlareMessageData,
    currentUserId: String,
    groupConversation: Boolean,
    showIncomingAvatar: Boolean = true,
    showSelfAvatar: Boolean = true,
    showGroupSenderName: Boolean = true,
    surface: FlareMessageSurface = flareMessageSurface(message),
): MessageRowPresentation {
    if (surface == FlareMessageSurface.Centered) return MessageRowPresentation()
    val self = message.senderId == currentUserId
    return MessageRowPresentation(
        showAvatar = if (self) showSelfAvatar else showIncomingAvatar,
        showSenderName = !self && groupConversation && showGroupSenderName,
        avatarPlacement = if (self) MessageAvatarPlacement.Trailing else MessageAvatarPlacement.Leading,
        tail = surface == FlareMessageSurface.Bubble,
    )
}
