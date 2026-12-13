// GENERATED. Do not edit by hand. Sources: @flareim/design-tokens/tokens.json + themes.json
package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.geometry.Offset
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.Easing

enum class FlareBrandTheme { Violet, Ocean, Forest, Sunset, Rose, Graphite }

/** Flare IM semantic colors resolved by brand and dark mode. */
data class FlareColors(
    val bgDisabled: Color,
    val bgElevated: Color,
    val bgHover: Color,
    val bgPrimary: Color,
    val bgSecondary: Color,
    val bgSelected: Color,
    val bgTertiary: Color,
    val borderHover: Color,
    val borderPrimary: Color,
    val borderSecondary: Color,
    val borderSelected: Color,
    val messageIncomingBackground: Color,
    val messageIncomingForeground: Color,
    val messageIncomingBorder: Color,
    val messageOutgoingBackground: Color,
    val messageOutgoingForeground: Color,
    val messageOutgoingBorder: Color,
    val messageSelectedBackground: Color,
    val messageSelectedBorder: Color,
    val messageFailedBackground: Color,
    val messageFailedForeground: Color,
    val messageFailedBorder: Color,
    val messageMetaForeground: Color,
    val messageStatusPending: Color,
    val messageStatusSent: Color,
    val messageStatusDelivered: Color,
    val messageStatusRead: Color,
    val messageStatusFailed: Color,
    val messageStatusOnOutgoing: Color,
    val messageStatusReadOnOutgoing: Color,
    val messageReplyBackground: Color,
    val messageReplyBorder: Color,
    val messageReactionBackground: Color,
    val messageReactionSelected: Color,
    val error: Color,
    val errorHover: Color,
    val errorActive: Color,
    val errorText: Color,
    val focusRing: Color,
    val important: Color,
    val info: Color,
    val infoText: Color,
    val pinned: Color,
    val primary: Color,
    val primaryActive: Color,
    val primaryHover: Color,
    val primaryText: Color,
    val robot: Color,
    val success: Color,
    val successText: Color,
    val textDisabled: Color,
    val textLink: Color,
    val textLinkHover: Color,
    val textPrimary: Color,
    val textSecondary: Color,
    val textTertiary: Color,
    val warning: Color,
    val warningText: Color,
    val scrim: Color,
    val mediaStage: Color,
    val mediaOnStage: Color,
    val mediaStageShade: Color,
    val avatarTintBlueBg: Color,
    val avatarTintBlueFg: Color,
    val avatarTintPurpleBg: Color,
    val avatarTintPurpleFg: Color,
    val avatarTintPinkBg: Color,
    val avatarTintPinkFg: Color,
    val avatarTintGreenBg: Color,
    val avatarTintGreenFg: Color,
    val avatarTintAmberBg: Color,
    val avatarTintAmberFg: Color,
    val avatarTintSlateBg: Color,
    val avatarTintSlateFg: Color,
    val redPacketStart: Color,
    val redPacketMiddle: Color,
    val redPacketEnd: Color,
    val redPacketGold: Color,
    val redPacketGoldDeep: Color,
    val redPacketOnSurface: Color,
    val redPacketFadedInk: Color,
    val redPacketFadedMixTarget: Color,
    val redPacketAccent: Color,
    val redPacketEndHover: Color,
    val redPacketEndActive: Color,
    val chartSeries1: Color,
    val chartSeries2: Color,
    val chartSeries3: Color,
    val chartSeries4: Color,
    val chartSeries5: Color,
    val chartSeries6: Color,
    val callStage: Color,
    val callStageTint: Color,
    val callOnStage: Color,
    val callOnStageSecondary: Color,
    val callControl: Color,
    val callControlHover: Color,
    val callControlActive: Color,
    val callOnControlActive: Color,
    val callHangup: Color,
    val callHangupPressed: Color,
    val callAccept: Color,
    val callAcceptPressed: Color,
    val callSpeaking: Color,
    val callTile: Color,
    val callChip: Color,
    val callPopover: Color,
    val callErrorText: Color,
) {
    companion object {
        val VioletLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFF0ECFC),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFF7C3AED),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFF6D28D9),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF5B21B6),
            messageSelectedBackground = Color(0xFFF0ECFC),
            messageSelectedBorder = Color(0xFF7C3AED),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFF6D28D9),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFEDE9FE),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFF8B5CF6),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFEDE9FE),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x576D28D9),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFF6D28D9),
            primary = Color(0xFF6D28D9),
            primaryActive = Color(0xFF4C1D95),
            primaryHover = Color(0xFF5B21B6),
            primaryText = Color(0xFF6D28D9),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFF6D28D9),
            textLinkHover = Color(0xFF5B21B6),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val VioletDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF2D2340),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFFA78BFA),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF5B21B6),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF8B5CF6),
            messageSelectedBackground = Color(0xFF2D2340),
            messageSelectedBorder = Color(0xFFA78BFA),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFFC4B5FD),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFEDE9FE),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFFA78BFA),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x4D8B5CF6),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x6BC4B5FD),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFFC4B5FD),
            primary = Color(0xFF6D28D9),
            primaryActive = Color(0xFF5B21B6),
            primaryHover = Color(0xFF7C3AED),
            primaryText = Color(0xFFC4B5FD),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFFC4B5FD),
            textLinkHover = Color(0xFFDDD6FE),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val OceanLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFEFF6FF),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFF2563EB),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFF1D4ED8),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF1E40AF),
            messageSelectedBackground = Color(0xFFEFF6FF),
            messageSelectedBorder = Color(0xFF2563EB),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFF1D4ED8),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFDBEAFE),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFF3B82F6),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFDBEAFE),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x572563EB),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFF1D4ED8),
            primary = Color(0xFF1D4ED8),
            primaryActive = Color(0xFF1E3A8A),
            primaryHover = Color(0xFF1E40AF),
            primaryText = Color(0xFF1D4ED8),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFF1D4ED8),
            textLinkHover = Color(0xFF1E40AF),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val OceanDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF172A46),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFF60A5FA),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF1E40AF),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF3B82F6),
            messageSelectedBackground = Color(0xFF172A46),
            messageSelectedBorder = Color(0xFF60A5FA),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFF93C5FD),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFDBEAFE),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFF60A5FA),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x4D3B82F6),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x6B93C5FD),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFF93C5FD),
            primary = Color(0xFF1E40AF),
            primaryActive = Color(0xFF1E3A8A),
            primaryHover = Color(0xFF1D4ED8),
            primaryText = Color(0xFF93C5FD),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFF93C5FD),
            textLinkHover = Color(0xFFBFDBFE),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val ForestLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFF0FDF4),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFF16A34A),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFF15803D),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF166534),
            messageSelectedBackground = Color(0xFFF0FDF4),
            messageSelectedBorder = Color(0xFF16A34A),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFF15803D),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFDCFCE7),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFF22C55E),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFDCFCE7),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x5716A34A),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFF15803D),
            primary = Color(0xFF15803D),
            primaryActive = Color(0xFF14532D),
            primaryHover = Color(0xFF166534),
            primaryText = Color(0xFF166534),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFF166534),
            textLinkHover = Color(0xFF14532D),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val ForestDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF183528),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFF4ADE80),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF166534),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF22C55E),
            messageSelectedBackground = Color(0xFF183528),
            messageSelectedBorder = Color(0xFF4ADE80),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFF86EFAC),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFDCFCE7),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFF4ADE80),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x4722C55E),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x6686EFAC),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFF86EFAC),
            primary = Color(0xFF166534),
            primaryActive = Color(0xFF14532D),
            primaryHover = Color(0xFF15803D),
            primaryText = Color(0xFF86EFAC),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFF86EFAC),
            textLinkHover = Color(0xFFBBF7D0),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val SunsetLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFFFF7ED),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFFEA580C),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFFC2410C),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF9A3412),
            messageSelectedBackground = Color(0xFFFFF7ED),
            messageSelectedBorder = Color(0xFFEA580C),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFFC2410C),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFFFEDD5),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFFF97316),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFFFEDD5),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x57EA580C),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFFC2410C),
            primary = Color(0xFFC2410C),
            primaryActive = Color(0xFF7C2D12),
            primaryHover = Color(0xFF9A3412),
            primaryText = Color(0xFF9A3412),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFF9A3412),
            textLinkHover = Color(0xFF7C2D12),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val SunsetDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF3B2619),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFFFB923C),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF9A3412),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFFEA580C),
            messageSelectedBackground = Color(0xFF3B2619),
            messageSelectedBorder = Color(0xFFFB923C),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFFFDBA74),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFFFEDD5),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFFFB923C),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x47F97316),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x66FDBA74),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFFFDBA74),
            primary = Color(0xFF9A3412),
            primaryActive = Color(0xFF7C2D12),
            primaryHover = Color(0xFFC2410C),
            primaryText = Color(0xFFFDBA74),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFFFDBA74),
            textLinkHover = Color(0xFFFED7AA),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val RoseLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFFFF1F2),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFFE11D48),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFFBE123C),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF9F1239),
            messageSelectedBackground = Color(0xFFFFF1F2),
            messageSelectedBorder = Color(0xFFE11D48),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFFBE123C),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFFFE4E6),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFFF43F5E),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFFFE4E6),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x52E11D48),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFFBE123C),
            primary = Color(0xFFBE123C),
            primaryActive = Color(0xFF881337),
            primaryHover = Color(0xFF9F1239),
            primaryText = Color(0xFFBE123C),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFFBE123C),
            textLinkHover = Color(0xFF9F1239),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val RoseDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF3B2028),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFFFB7185),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF9F1239),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFFE11D48),
            messageSelectedBackground = Color(0xFF3B2028),
            messageSelectedBorder = Color(0xFFFB7185),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFFFDA4AF),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFFFE4E6),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFFFB7185),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x47F43F5E),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x66FDA4AF),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFFFDA4AF),
            primary = Color(0xFF9F1239),
            primaryActive = Color(0xFF881337),
            primaryHover = Color(0xFFBE123C),
            primaryText = Color(0xFFFDA4AF),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFFFDA4AF),
            textLinkHover = Color(0xFFFECDD3),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val GraphiteLight = FlareColors(
            bgDisabled = Color(0xFFF1F2F5),
            bgElevated = Color(0xFFFFFFFF),
            bgHover = Color(0xFFF1F2F5),
            bgPrimary = Color(0xFFFFFFFF),
            bgSecondary = Color(0xFFF7F8FA),
            bgSelected = Color(0xFFF1F5F9),
            bgTertiary = Color(0xFFF1F2F5),
            borderHover = Color(0xFFC9CDD7),
            borderPrimary = Color(0xFFE3E5EB),
            borderSecondary = Color(0xFFECEEF2),
            borderSelected = Color(0xFF64748B),
            messageIncomingBackground = Color(0xFFECEEF2),
            messageIncomingForeground = Color(0xFF20232D),
            messageIncomingBorder = Color(0xFFE3E5EB),
            messageOutgoingBackground = Color(0xFF475569),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF334155),
            messageSelectedBackground = Color(0xFFF1F5F9),
            messageSelectedBorder = Color(0xFF64748B),
            messageFailedBackground = Color(0xFFFEF2F2),
            messageFailedForeground = Color(0xFFB91C1C),
            messageFailedBorder = Color(0xFFFCA5A5),
            messageMetaForeground = Color(0xFF5C6371),
            messageStatusPending = Color(0xFF5F6776),
            messageStatusSent = Color(0xFF5F6776),
            messageStatusDelivered = Color(0xFF5C6371),
            messageStatusRead = Color(0xFF475569),
            messageStatusFailed = Color(0xFFDC2626),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFE2E8F0),
            messageReplyBackground = Color(0xFFF7F8FA),
            messageReplyBorder = Color(0xFF64748B),
            messageReactionBackground = Color(0xFFF1F2F5),
            messageReactionSelected = Color(0xFFE2E8F0),
            error = Color(0xFFC62828),
            errorHover = Color(0xFFBC2626),
            errorActive = Color(0xFFB22424),
            errorText = Color(0xFFC62828),
            focusRing = Color(0x57475569),
            important = Color(0xFFB45309),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFF4F46E5),
            pinned = Color(0xFF475569),
            primary = Color(0xFF475569),
            primaryActive = Color(0xFF1E293B),
            primaryHover = Color(0xFF334155),
            primaryText = Color(0xFF475569),
            robot = Color(0xFF64748B),
            success = Color(0xFF16A34A),
            successText = Color(0xFF15803D),
            textDisabled = Color(0xFFB7BDC8),
            textLink = Color(0xFF475569),
            textLinkHover = Color(0xFF334155),
            textPrimary = Color(0xFF20232D),
            textSecondary = Color(0xFF5C6371),
            textTertiary = Color(0xFF5F6776),
            warning = Color(0xFFB45309),
            warningText = Color(0xFFB45309),
            scrim = Color(0x70151220),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFFDBEAFE),
            avatarTintBlueFg = Color(0xFF1D4ED8),
            avatarTintPurpleBg = Color(0xFFE9D5FF),
            avatarTintPurpleFg = Color(0xFF6D28D9),
            avatarTintPinkBg = Color(0xFFFBCFE8),
            avatarTintPinkFg = Color(0xFF9D174D),
            avatarTintGreenBg = Color(0xFFD1FAE5),
            avatarTintGreenFg = Color(0xFF047857),
            avatarTintAmberBg = Color(0xFFFEF3C7),
            avatarTintAmberFg = Color(0xFFB45309),
            avatarTintSlateBg = Color(0xFFE5E7EB),
            avatarTintSlateFg = Color(0xFF374151),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFF5C140E),
            redPacketFadedMixTarget = Color(0xFFFFFFFF),
            redPacketAccent = Color(0xFFC8291F),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF2A78D6),
            chartSeries2 = Color(0xFFEB6834),
            chartSeries3 = Color(0xFF1BAF7A),
            chartSeries4 = Color(0xFFEDA100),
            chartSeries5 = Color(0xFFE87BA4),
            chartSeries6 = Color(0xFF6250D6),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val GraphiteDark = FlareColors(
            bgDisabled = Color(0xFF292D37),
            bgElevated = Color(0xFF292D37),
            bgHover = Color(0x0FFFFFFF),
            bgPrimary = Color(0xFF20232B),
            bgSecondary = Color(0xFF17191F),
            bgSelected = Color(0xFF2B3440),
            bgTertiary = Color(0xFF292D37),
            borderHover = Color(0x29FFFFFF),
            borderPrimary = Color(0x1AFFFFFF),
            borderSecondary = Color(0x14FFFFFF),
            borderSelected = Color(0xFF94A3B8),
            messageIncomingBackground = Color(0xFF2E323C),
            messageIncomingForeground = Color(0xF0FFFFFF),
            messageIncomingBorder = Color(0x1AFFFFFF),
            messageOutgoingBackground = Color(0xFF475569),
            messageOutgoingForeground = Color(0xFFFFFFFF),
            messageOutgoingBorder = Color(0xFF64748B),
            messageSelectedBackground = Color(0xFF2B3440),
            messageSelectedBorder = Color(0xFF94A3B8),
            messageFailedBackground = Color(0xFF3F1D24),
            messageFailedForeground = Color(0xFFFCA5A5),
            messageFailedBorder = Color(0xFF991B1B),
            messageMetaForeground = Color(0xFF9AA3B3),
            messageStatusPending = Color(0xFF9AA3B3),
            messageStatusSent = Color(0xFF9AA3B3),
            messageStatusDelivered = Color(0x9EFFFFFF),
            messageStatusRead = Color(0xFFCBD5E1),
            messageStatusFailed = Color(0xFFF87171),
            messageStatusOnOutgoing = Color(0xCCFFFFFF),
            messageStatusReadOnOutgoing = Color(0xFFE2E8F0),
            messageReplyBackground = Color(0x12FFFFFF),
            messageReplyBorder = Color(0xFF94A3B8),
            messageReactionBackground = Color(0x14FFFFFF),
            messageReactionSelected = Color(0x4794A3B8),
            error = Color(0xFFDC2626),
            errorHover = Color(0xFFD12424),
            errorActive = Color(0xFFC62222),
            errorText = Color(0xFFF87171),
            focusRing = Color(0x61CBD5E1),
            important = Color(0xFFD97706),
            info = Color(0xFF6D5DF6),
            infoText = Color(0xFFA5B4FC),
            pinned = Color(0xFFCBD5E1),
            primary = Color(0xFF475569),
            primaryActive = Color(0xFF334155),
            primaryHover = Color(0xFF64748B),
            primaryText = Color(0xFFCBD5E1),
            robot = Color(0xFF94A3B8),
            success = Color(0xFF16A34A),
            successText = Color(0xFF4ADE80),
            textDisabled = Color(0x47FFFFFF),
            textLink = Color(0xFFCBD5E1),
            textLinkHover = Color(0xFFE2E8F0),
            textPrimary = Color(0xF0FFFFFF),
            textSecondary = Color(0x9EFFFFFF),
            textTertiary = Color(0xFF9AA3B3),
            warning = Color(0xFFA16207),
            warningText = Color(0xFFFBBF24),
            scrim = Color(0x99080610),
            mediaStage = Color(0xF00B0912),
            mediaOnStage = Color(0xEBFFFFFF),
            mediaStageShade = Color(0x8C0B0912),
            avatarTintBlueBg = Color(0xFF1F3266),
            avatarTintBlueFg = Color(0xFFBFDBFE),
            avatarTintPurpleBg = Color(0xFF3A2566),
            avatarTintPurpleFg = Color(0xFFDDD6FE),
            avatarTintPinkBg = Color(0xFF5C1F3E),
            avatarTintPinkFg = Color(0xFFFBCFE8),
            avatarTintGreenBg = Color(0xFF15433C),
            avatarTintGreenFg = Color(0xFFA7F3D0),
            avatarTintAmberBg = Color(0xFF58351E),
            avatarTintAmberFg = Color(0xFFFDE68A),
            avatarTintSlateBg = Color(0xFF282D38),
            avatarTintSlateFg = Color(0xFFE5E7EB),
            redPacketStart = Color(0xFFF0503C),
            redPacketMiddle = Color(0xFFE23B2E),
            redPacketEnd = Color(0xFFC8291F),
            redPacketGold = Color(0xFFFFE9B8),
            redPacketGoldDeep = Color(0xFFF6C453),
            redPacketOnSurface = Color(0xFFFFF5E6),
            redPacketFadedInk = Color(0xFFFBE3DE),
            redPacketFadedMixTarget = Color(0xFF2A1513),
            redPacketAccent = Color(0xFFFF7B6B),
            redPacketEndHover = Color(0xFFB4251C),
            redPacketEndActive = Color(0xFFA02119),
            chartSeries1 = Color(0xFF3987E5),
            chartSeries2 = Color(0xFFD95926),
            chartSeries3 = Color(0xFF199E70),
            chartSeries4 = Color(0xFFC98500),
            chartSeries5 = Color(0xFFD55181),
            chartSeries6 = Color(0xFF9085E9),
            callStage = Color(0xFF17151D),
            callStageTint = Color(0xFF2B2340),
            callOnStage = Color(0xFFFFFFFF),
            callOnStageSecondary = Color(0xB8FFFFFF),
            callControl = Color(0x24FFFFFF),
            callControlHover = Color(0x38FFFFFF),
            callControlActive = Color(0xFFFFFFFF),
            callOnControlActive = Color(0xFF17131C),
            callHangup = Color(0xFFDC2626),
            callHangupPressed = Color(0xFFB91C1C),
            callAccept = Color(0xFF16A34A),
            callAcceptPressed = Color(0xFF15803D),
            callSpeaking = Color(0xFF34D17F),
            callTile = Color(0x0FFFFFFF),
            callChip = Color(0x6B000000),
            callPopover = Color(0xFF22232B),
            callErrorText = Color(0xFFF87171),
        )

        val Light = VioletLight
        val Dark = VioletDark

        fun resolve(brand: FlareBrandTheme, dark: Boolean): FlareColors = when (brand) {
        FlareBrandTheme.Violet -> if (dark) VioletDark else VioletLight
        FlareBrandTheme.Ocean -> if (dark) OceanDark else OceanLight
        FlareBrandTheme.Forest -> if (dark) ForestDark else ForestLight
        FlareBrandTheme.Sunset -> if (dark) SunsetDark else SunsetLight
        FlareBrandTheme.Rose -> if (dark) RoseDark else RoseLight
        FlareBrandTheme.Graphite -> if (dark) GraphiteDark else GraphiteLight
        }
    }
}

@Composable
fun flareColors(): FlareColors =
    LocalFlareColors.current ?: if (isSystemInDarkTheme()) FlareColors.Dark else FlareColors.Light

private val LocalFlareColors = staticCompositionLocalOf<FlareColors?> { null }

/**
 * The brand of the nearest [FlareThemeProvider] (SwiftUI's `flareBrandTheme`). A surface that draws its own palette,
 * such as the always-dark scan page, resolves that palette in the app's brand from here.
 */
val LocalFlareBrandTheme = staticCompositionLocalOf { FlareBrandTheme.Violet }

/** The theme a host asks for: [Light] and [Dark] are the person overriding the system, [System] follows it. */
enum class FlareThemeMode { Light, Dark, System }

/** Whether to draw dark (`spec/theme-mode-vectors.json`, the same rule on four kits). */
fun flareThemeIsDark(mode: FlareThemeMode, systemDark: Boolean): Boolean =
    if (mode == FlareThemeMode.System) systemDark else mode == FlareThemeMode.Dark

/**
 * Provides semantic Flare colors and their Material presentation from one theme. [mode] is the person's choice,
 * which the host holds and stores; the system setting answers for [FlareThemeMode.System].
 */
@Composable
fun FlareThemeProvider(
    mode: FlareThemeMode = FlareThemeMode.System,
    brand: FlareBrandTheme = FlareBrandTheme.Violet,
    colors: FlareColors? = null,
    content: @Composable () -> Unit,
) {
    val dark = flareThemeIsDark(mode, isSystemInDarkTheme())
    val resolved = colors ?: FlareColors.resolve(brand, dark)
    CompositionLocalProvider(LocalFlareColors provides resolved, LocalFlareBrandTheme provides brand) {
        androidx.compose.material3.MaterialTheme(
            colorScheme = flareMaterialColorScheme(resolved, dark),
            typography = flareMaterialTypography(),
            content = content,
        )
    }
}

/**
 * A named text role: what a title, a section header, body text or a caption is, in one place
 * (FR-051). [fontSize] is sp, [weight] the CSS weight mapped to a [FontWeight] by [fontWeight].
 */
data class FlareTextRole(val fontSize: TextUnit, val lineHeight: Float, val weight: Int) {
    val fontWeight: FontWeight get() = FontWeight(weight)
}

/** Flare IM text roles. */
object FlareTextRoles {
    val Title = FlareTextRole(20.sp, 1.2f, 700)
    val Section = FlareTextRole(13.sp, 1.2f, 500)
    val Body = FlareTextRole(14.sp, 1.5f, 400)
    val Caption = FlareTextRole(12.sp, 1.5f, 400)
    val Message = FlareTextRole(15.sp, 1.45f, 400)
}

/** Flare IM spacing / radius / font-size / line-height / layout tokens. */
object FlareSizes {
    val fontSize2xs: TextUnit = 10.sp
    val fontSizeXs: TextUnit = 11.sp
    val fontSizeSm: TextUnit = 12.sp
    val fontSizeMd: TextUnit = 13.sp
    val fontSizeLg: TextUnit = 14.sp
    val fontSizeXl: TextUnit = 15.sp
    val fontSize2xl: TextUnit = 16.sp
    val fontSize3xl: TextUnit = 18.sp
    val fontSize4xl: TextUnit = 20.sp
    val fontSize5xl: TextUnit = 24.sp
    val fontSizeAuthTitle: TextUnit = 28.sp
    val fontSizeAuthHeadline: TextUnit = 36.sp
    val iconSizeXs: Dp = 14.dp
    val iconSizeLg: Dp = 24.dp
    val iconSizeMd: Dp = 20.dp
    val iconSizeSm: Dp = 16.dp
    val iconSizeXl: Dp = 32.dp
    val authFormMaxWidth: Dp = 420.dp
    val authBrandLogoSize: Dp = 44.dp
    val authMobileLogoSize: Dp = 40.dp
    val authArtworkWidth: Dp = 320.dp
    val avatarSize: Dp = 44.dp
    val bubbleMaxWidth: Dp = 640.dp
    val messageTimelineContentMaxWidth: Dp = 920.dp
    val directoryContentMaxWidth: Dp = 880.dp
    val chatMinWidth: Dp = 360.dp
    val navigationRailWidth: Dp = 72.dp
    val navigationRailMinWidth: Dp = 600.dp
    val navigationRailDividerWidth: Dp = 32.dp
    val navigationRailNewSize: Dp = 28.dp
    val workbenchResizeHandleWidth: Dp = 8.dp
    val primaryPaneMinWidth: Dp = 280.dp
    val primaryPaneDefaultWidth: Dp = 320.dp
    val primaryPaneMaxWidth: Dp = 420.dp
    val detailPaneDefaultWidth: Dp = 300.dp
    val detailPaneMaxWidth: Dp = 420.dp
    val appShellCompactMinWidth: Dp = 900.dp
    val appShellExpandedMinWidth: Dp = 1500.dp
    val controlHeightLg: Dp = 48.dp
    val controlHeightMd: Dp = 40.dp
    val controlHeightSm: Dp = 32.dp
    val controlPadXLg: Dp = 24.dp
    val controlPadXMd: Dp = 18.dp
    val controlPadXSm: Dp = 12.dp
    val headerHeight: Dp = 60.dp
    val sessionItemHeight: Dp = 72.dp
    val touchTarget: Dp = 48.dp
    val touchTargetMin: Dp = 44.dp
    val conversationRowDesktopHeight: Dp = 64.dp
    val conversationRowMobileHeight: Dp = 68.dp
    val messageTimelinePaddingTop: Dp = 12.dp
    val messageTimelinePaddingBottom: Dp = 12.dp
    val readableWidth: Dp = 680.dp
    const val lineHeightNone: Float = 1.0f
    const val lineHeightTight: Float = 1.2f
    const val lineHeightSnug: Float = 1.4f
    const val lineHeightNormal: Float = 1.5f
    const val lineHeightRelaxed: Float = 1.6f
    val radiusXs: Dp = 3.dp
    val radiusBubbleTail: Dp = 4.dp
    val radiusSm: Dp = 6.dp
    val radiusMd: Dp = 8.dp
    val radiusLg: Dp = 10.dp
    val radiusCard: Dp = 12.dp
    val radiusXl: Dp = 14.dp
    val radiusBubble: Dp = 16.dp
    val radius2xl: Dp = 18.dp
    val radiusFull: Dp = 999.dp
    val spacing3xs: Dp = 2.dp
    val spacingXs: Dp = 4.dp
    val spacing2xs: Dp = 6.dp
    val spacingSm: Dp = 8.dp
    val spacing2sm: Dp = 10.dp
    val spacingMd: Dp = 12.dp
    val spacing2md: Dp = 14.dp
    val spacingLg: Dp = 16.dp
    val spacingXl: Dp = 20.dp
    val spacing2xl: Dp = 24.dp
    val componentSwitchWidthSm: Dp = 34.dp
    val componentSwitchHeightSm: Dp = 20.dp
    val componentSwitchThumbSm: Dp = 14.dp
    val componentSwitchWidthMd: Dp = 44.dp
    val componentSwitchHeightMd: Dp = 26.dp
    val componentSwitchThumbMd: Dp = 20.dp
    val componentSwitchWidthLg: Dp = 52.dp
    val componentSwitchHeightLg: Dp = 32.dp
    val componentSwitchThumbLg: Dp = 26.dp
    val componentIconButtonSideSm: Dp = 30.dp
    val componentIconButtonSideMd: Dp = 38.dp
    val componentIconButtonSideLg: Dp = 46.dp
    val componentIconButtonGlyphSm: Dp = 16.dp
    val componentIconButtonGlyphMd: Dp = 20.dp
    val componentIconButtonGlyphLg: Dp = 24.dp
    val componentRadioIndicator: Dp = 18.dp
    val componentRadioDot: Dp = 9.dp
    val componentBubblePaddingX: Dp = 14.dp
    val componentBubblePaddingY: Dp = 9.dp
    val componentMessageAvatarSize: Dp = 40.dp
    val componentMeIdentityAvatarSize: Dp = 64.dp
    val componentMessageSheetHandleWidth: Dp = 34.dp
    val componentMessageSheetHandleHeight: Dp = 4.dp
    val componentMessageSheetRadius: Dp = 18.dp
    const val componentMessageSheetMaxHeightRatio: Float = 0.72f
    val componentMessageSheetMaxWidth: Dp = 520.dp
    val componentMessageReactionSize: Dp = 27.dp
    val componentMessageReactionHitHeight: Dp = 46.dp
    val componentMessageQuickBlockSize: Dp = 46.dp
    val componentMessageQuickIconSize: Dp = 23.dp
    val componentMessageListRowMinHeight: Dp = 52.dp
    val componentMessageContextMenuWidth: Dp = 184.dp
    val componentMessageReactionPickerWidth: Dp = 224.dp
    val componentReadReceiptRingSize: Dp = 17.dp
    val componentEmojiPanelWidth: Dp = 400.dp
    val componentEmojiPanelHeight: Dp = 300.dp
    val componentComposerPanelWidth: Dp = 420.dp
    val componentPersonalCardWidth: Dp = 300.dp
    val componentPersonalCardAvatarSize: Dp = 48.dp
    val componentRestoreLogoSize: Dp = 60.dp
    val componentSelectFieldMinWidth: Dp = 160.dp
    val componentTimeFieldMinWidth: Dp = 130.dp
    val componentDateFieldMinWidth: Dp = 150.dp
    val componentCommandPaletteMaxWidth: Dp = 640.dp
    val componentCommandPaletteMaxHeight: Dp = 560.dp
    val componentCreateGroupSheetMaxHeight: Dp = 720.dp
    const val componentCreateGroupSheetMaxHeightRatio: Float = 0.9f
    const val componentMomentActivityDetailMaxHeightRatio: Float = 0.88f
    val componentComposerActionHeight: Dp = 40.dp
    val componentComposerActionWidth: Dp = 44.dp
    val componentComposerToolbarIcon: Dp = 34.dp
    val componentComposerToolbarWidth: Dp = 44.dp
    val componentComposerDesktopHeight: Dp = 46.dp
    val componentBubbleRichMinWidth: Dp = 220.dp
    val componentBubbleSystemMaxWidth: Dp = 560.dp
    val componentMessageGutterInline: Dp = 16.dp
    val componentMessageTailSpace: Dp = 10.dp
    val componentMediaCardMinWidth: Dp = 220.dp
    val componentMediaImageMaxWidth: Dp = 320.dp
    val componentMediaVideoWidth: Dp = 320.dp
    val componentRichCardWidth: Dp = 320.dp
    val componentRichCardCompactWidth: Dp = 240.dp
    val componentRichCardMediaHeight: Dp = 148.dp
    val componentSheetWidth: Dp = 420.dp
    val componentSheetDialogWidth: Dp = 480.dp
    val componentGlobalSearchModalWidth: Dp = 720.dp
    val componentConversationRowMetaWidth: Dp = 60.dp
    const val componentBubbleMaxWidthRatioCompact: Float = 0.88f
    const val componentBubbleMaxWidthRatioRegular: Float = 0.62f
    val componentRedPacketCardWidth: Dp = 248.dp
    val componentRedPacketEnvelopeWidth: Dp = 300.dp
    val componentRedPacketEnvelopeMinHeight: Dp = 440.dp
    val componentRedPacketOpenButtonSize: Dp = 96.dp
    val componentRedPacketAmountFontSize: Dp = 44.dp
    val componentRedPacketDetailHeaderHeight: Dp = 72.dp
    const val componentRedPacketFadedMix: Float = 0.4f
    val componentCallPreviewWidth: Dp = 112.dp
    val componentMessageRowPaddingBlock: Dp = 2.dp
    val componentMessageGroupStartPadding: Dp = 4.dp
    val componentMessageGroupGap: Dp = 6.dp
    val componentMessageBubblePaddingBlockCompact: Dp = 8.dp
    val componentRedPacketDetailAmountFontSize: Dp = 32.dp
    val componentQrCardWidth: Dp = 320.dp
    val componentQrCodeSize: Dp = 220.dp
    val componentCallControlSize: Dp = 56.dp
    val componentCallHangupSize: Dp = 64.dp
    val componentCallAvatarSize: Dp = 96.dp
    val componentCallAvatarSizeWindow: Dp = 80.dp
    val componentCallTileAvatar: Dp = 56.dp
    val componentCallDockHeight: Dp = 56.dp
    val componentCallWindowAudioWidth: Dp = 400.dp
    val componentCallWindowAudioHeight: Dp = 560.dp
    val componentCallWindowVideoWidth: Dp = 720.dp
    val componentCallWindowVideoHeight: Dp = 540.dp
    val componentCallIncomingBannerWidth: Dp = 360.dp
    val componentAmountHeroFontSize: Dp = 32.dp
    val componentResultIconSize: Dp = 56.dp
    const val componentDocumentFrameRatio: Float = 1.586f
    val componentCaptureShutterSize: Dp = 72.dp
    val componentCapturePreviewWidth: Dp = 560.dp
    val componentDocumentSlotHeight: Dp = 112.dp
    val componentFormColumnWidth: Dp = 560.dp
    val componentActionMinWidth: Dp = 120.dp
    val componentRedPacketAmountFontSizeWide: Dp = 36.dp
    val componentSkeletonCardHeight: Dp = 160.dp
    val componentDocumentThumbHeight: Dp = 72.dp
    val componentRedPacketFormRowHeight: Dp = 56.dp
    val componentPinCellWidth: Dp = 44.dp
    val componentPinCellHeight: Dp = 52.dp
    val componentPaymentDialogWidth: Dp = 400.dp
    val componentRedPacketArchCompactHeight: Dp = 32.dp
    val componentRedPacketDetailAvatarSize: Dp = 56.dp
    val componentRedPacketClaimRowHeight: Dp = 64.dp
    val componentCallIncomingBannerHeight: Dp = 88.dp
    val componentCallIncomingBannerAvatar: Dp = 48.dp
    val componentCallFailedActionWidth: Dp = 160.dp
    val componentCallDevicePanelWidth: Dp = 280.dp
    val componentCallStripTileHeight: Dp = 96.dp
    val componentRedPacketCloseSize: Dp = 36.dp
    val componentAccountSetupActionWidth: Dp = 200.dp
    val componentRecordRowHeight: Dp = 64.dp
    val componentPinCellMinWidth: Dp = 36.dp
    val componentCallDockAvatarSize: Dp = 40.dp
    val componentCallDockKeySize: Dp = 36.dp
    val componentFocusRingWidth: Dp = 2.dp
    val componentFocusRingOffset: Dp = 3.dp
    val componentCallDockNameMaxWidth: Dp = 140.dp
    val componentRecordIconSize: Dp = 36.dp
    val componentCaptureFrameStroke: Dp = 3.dp
    const val componentCapturePreviewRatio: Float = 1.6f
    const val componentPressScale: Float = 0.98f
    val componentResultActionWidth: Dp = 240.dp
    val componentEmptyStateIconSize: Dp = 44.dp
}

/** Opacity tokens (disabled / muted / tint overlays). */
object FlareOpacity {
    const val disabled: Float = 0.5f
    const val muted: Float = 0.7f
    const val tintWeak: Float = 0.1f
    const val tintStrong: Float = 0.24f
    const val dim: Float = 0.4f
}

data class FlareShadowLayer(val color: Color, val offset: Offset, val blur: Dp)

/** Elevation tokens; theme-aware via [flareShadows]. */
data class FlareShadows(
    val card: List<FlareShadowLayer>,
    val lg: List<FlareShadowLayer>,
    val md: List<FlareShadowLayer>,
    val none: List<FlareShadowLayer>,
    val sm: List<FlareShadowLayer>,
    val xl: List<FlareShadowLayer>,
) {
    companion object {
        val Light = FlareShadows(
            card = listOf(FlareShadowLayer(color = Color(0x0F141926), offset = Offset(0f, 2f), blur = 8.dp)),
            lg = listOf(FlareShadowLayer(color = Color(0x1F141926), offset = Offset(0f, 12f), blur = 32.dp)),
            md = listOf(FlareShadowLayer(color = Color(0x1A141926), offset = Offset(0f, 4f), blur = 16.dp)),
            none = listOf(),
            sm = listOf(FlareShadowLayer(color = Color(0x0D151220), offset = Offset(0f, 1f), blur = 2.dp), FlareShadowLayer(color = Color(0x0A151220), offset = Offset(0f, 1f), blur = 1.dp)),
            xl = listOf(FlareShadowLayer(color = Color(0x29141926), offset = Offset(0f, 20f), blur = 56.dp)),
        )
        val Dark = FlareShadows(
            card = listOf(FlareShadowLayer(color = Color(0x52000000), offset = Offset(0f, 8f), blur = 28.dp)),
            lg = listOf(FlareShadowLayer(color = Color(0x52000000), offset = Offset(0f, 8f), blur = 28.dp)),
            md = listOf(FlareShadowLayer(color = Color(0x52000000), offset = Offset(0f, 8f), blur = 28.dp)),
            none = listOf(),
            sm = listOf(FlareShadowLayer(color = Color(0x6B000000), offset = Offset(0f, 1f), blur = 2.dp), FlareShadowLayer(color = Color(0x4D000000), offset = Offset(0f, 1f), blur = 1.dp)),
            xl = listOf(FlareShadowLayer(color = Color(0x52000000), offset = Offset(0f, 8f), blur = 28.dp)),
        )
    }
}

@Composable
fun flareShadows(): FlareShadows = if (flareColors() == FlareColors.Dark) FlareShadows.Dark else FlareShadows.Light

/** Motion tokens: durations (ms) and easings shared with the web transitions. */
object FlareMotion {
    const val fast: Int = 150
    val fastEasing: Easing = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
    const val normal: Int = 200
    val normalEasing: Easing = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
    const val slow: Int = 260
    val slowEasing: Easing = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
    const val spring: Int = 360
    val springEasing: Easing = CubicBezierEasing(0.34f, 1.4f, 0.5f, 1f)
    const val refreshLoop: Int = 1200
    val refreshLoopEasing: Easing = CubicBezierEasing(0f, 0f, 1f, 1f)
}
