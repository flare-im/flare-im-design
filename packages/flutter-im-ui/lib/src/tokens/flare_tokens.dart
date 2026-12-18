// GENERATED. Do not edit by hand. Sources: @flareim/design-tokens/tokens.json + themes.json

import 'dart:ui' show Brightness, Color, Offset;
import 'package:flutter/animation.dart' show Curve, Cubic;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/painting.dart' show BoxShadow;
import 'package:flutter/widgets.dart' show BuildContext, InheritedWidget;

enum FlareBrandTheme { violet, ocean, forest, sunset, rose, graphite }

/// Flare IM semantic colors resolved by brand and brightness.
class FlareColors {
  const FlareColors({
    required this.authOutline,
    required this.authSuccess,
    required this.authHero,
    required this.authOrbit,
    required this.authDisabled,
    required this.authOnDisabled,
    required this.bgDisabled,
    required this.bgElevated,
    required this.bgHover,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgSelected,
    required this.bgTertiary,
    required this.borderHover,
    required this.borderPrimary,
    required this.borderSecondary,
    required this.borderSelected,
    required this.menuText,
    required this.menuIcon,
    required this.messageIncomingBackground,
    required this.messageIncomingForeground,
    required this.messageIncomingBorder,
    required this.messageCanvas,
    required this.messageOutgoingBackground,
    required this.messageOutgoingForeground,
    required this.messageOutgoingBorder,
    required this.messageSelectedBackground,
    required this.messageSelectedBorder,
    required this.messageFailedBackground,
    required this.messageFailedForeground,
    required this.messageFailedBorder,
    required this.messageMetaForeground,
    required this.messageStatusPending,
    required this.messageStatusSent,
    required this.messageStatusDelivered,
    required this.messageStatusRead,
    required this.messageStatusFailed,
    required this.messageStatusOnOutgoing,
    required this.messageStatusReadOnOutgoing,
    required this.messageReplyBackground,
    required this.messageReplyBorder,
    required this.messageReactionBackground,
    required this.messageReactionSelected,
    required this.messageSheetScrim,
    required this.error,
    required this.errorHover,
    required this.errorActive,
    required this.errorText,
    required this.focusRing,
    required this.important,
    required this.info,
    required this.infoText,
    required this.pinned,
    required this.primary,
    required this.primaryActive,
    required this.primaryHover,
    required this.primaryText,
    required this.robot,
    required this.success,
    required this.successText,
    required this.textDisabled,
    required this.textLink,
    required this.textLinkHover,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.warning,
    required this.warningText,
    required this.scrim,
    required this.mediaStage,
    required this.mediaOnStage,
    required this.mediaStageShade,
    required this.avatarTintBlueBg,
    required this.avatarTintBlueFg,
    required this.avatarTintPurpleBg,
    required this.avatarTintPurpleFg,
    required this.avatarTintPinkBg,
    required this.avatarTintPinkFg,
    required this.avatarTintGreenBg,
    required this.avatarTintGreenFg,
    required this.avatarTintAmberBg,
    required this.avatarTintAmberFg,
    required this.avatarTintSlateBg,
    required this.avatarTintSlateFg,
    required this.redPacketStart,
    required this.redPacketMiddle,
    required this.redPacketEnd,
    required this.redPacketGold,
    required this.redPacketGoldDeep,
    required this.redPacketOnSurface,
    required this.redPacketFadedInk,
    required this.redPacketFadedMixTarget,
    required this.redPacketAccent,
    required this.redPacketEndHover,
    required this.redPacketEndActive,
    required this.chartSeries1,
    required this.chartSeries2,
    required this.chartSeries3,
    required this.chartSeries4,
    required this.chartSeries5,
    required this.chartSeries6,
    required this.callStage,
    required this.callStageTint,
    required this.callOnStage,
    required this.callOnStageSecondary,
    required this.callControl,
    required this.callControlHover,
    required this.callControlActive,
    required this.callOnControlActive,
    required this.callHangup,
    required this.callHangupPressed,
    required this.callAccept,
    required this.callAcceptPressed,
    required this.callSpeaking,
    required this.callTile,
    required this.callChip,
    required this.callPopover,
    required this.callErrorText,
    required this.tileGreenBackground,
    required this.tileGreenForeground,
    required this.tileBlueBackground,
    required this.tileBlueForeground,
    required this.tileAmberBackground,
    required this.tileAmberForeground,
    required this.tileOrangeBackground,
    required this.tileOrangeForeground,
    required this.tileRedBackground,
    required this.tileRedForeground,
    required this.tileVioletBackground,
    required this.tileVioletForeground,
  });

  final Color authOutline;
  final Color authSuccess;
  final Color authHero;
  final Color authOrbit;
  final Color authDisabled;
  final Color authOnDisabled;
  final Color bgDisabled;
  final Color bgElevated;
  final Color bgHover;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgSelected;
  final Color bgTertiary;
  final Color borderHover;
  final Color borderPrimary;
  final Color borderSecondary;
  final Color borderSelected;
  final Color menuText;
  final Color menuIcon;
  final Color messageIncomingBackground;
  final Color messageIncomingForeground;
  final Color messageIncomingBorder;
  final Color messageCanvas;
  final Color messageOutgoingBackground;
  final Color messageOutgoingForeground;
  final Color messageOutgoingBorder;
  final Color messageSelectedBackground;
  final Color messageSelectedBorder;
  final Color messageFailedBackground;
  final Color messageFailedForeground;
  final Color messageFailedBorder;
  final Color messageMetaForeground;
  final Color messageStatusPending;
  final Color messageStatusSent;
  final Color messageStatusDelivered;
  final Color messageStatusRead;
  final Color messageStatusFailed;
  final Color messageStatusOnOutgoing;
  final Color messageStatusReadOnOutgoing;
  final Color messageReplyBackground;
  final Color messageReplyBorder;
  final Color messageReactionBackground;
  final Color messageReactionSelected;
  final Color messageSheetScrim;
  final Color error;
  final Color errorHover;
  final Color errorActive;
  final Color errorText;
  final Color focusRing;
  final Color important;
  final Color info;
  final Color infoText;
  final Color pinned;
  final Color primary;
  final Color primaryActive;
  final Color primaryHover;
  final Color primaryText;
  final Color robot;
  final Color success;
  final Color successText;
  final Color textDisabled;
  final Color textLink;
  final Color textLinkHover;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color warning;
  final Color warningText;
  final Color scrim;
  final Color mediaStage;
  final Color mediaOnStage;
  final Color mediaStageShade;
  final Color avatarTintBlueBg;
  final Color avatarTintBlueFg;
  final Color avatarTintPurpleBg;
  final Color avatarTintPurpleFg;
  final Color avatarTintPinkBg;
  final Color avatarTintPinkFg;
  final Color avatarTintGreenBg;
  final Color avatarTintGreenFg;
  final Color avatarTintAmberBg;
  final Color avatarTintAmberFg;
  final Color avatarTintSlateBg;
  final Color avatarTintSlateFg;
  final Color redPacketStart;
  final Color redPacketMiddle;
  final Color redPacketEnd;
  final Color redPacketGold;
  final Color redPacketGoldDeep;
  final Color redPacketOnSurface;
  final Color redPacketFadedInk;
  final Color redPacketFadedMixTarget;
  final Color redPacketAccent;
  final Color redPacketEndHover;
  final Color redPacketEndActive;
  final Color chartSeries1;
  final Color chartSeries2;
  final Color chartSeries3;
  final Color chartSeries4;
  final Color chartSeries5;
  final Color chartSeries6;
  final Color callStage;
  final Color callStageTint;
  final Color callOnStage;
  final Color callOnStageSecondary;
  final Color callControl;
  final Color callControlHover;
  final Color callControlActive;
  final Color callOnControlActive;
  final Color callHangup;
  final Color callHangupPressed;
  final Color callAccept;
  final Color callAcceptPressed;
  final Color callSpeaking;
  final Color callTile;
  final Color callChip;
  final Color callPopover;
  final Color callErrorText;
  final Color tileGreenBackground;
  final Color tileGreenForeground;
  final Color tileBlueBackground;
  final Color tileBlueForeground;
  final Color tileAmberBackground;
  final Color tileAmberForeground;
  final Color tileOrangeBackground;
  final Color tileOrangeForeground;
  final Color tileRedBackground;
  final Color tileRedForeground;
  final Color tileVioletBackground;
  final Color tileVioletForeground;

  FlareColors copyWith({
    Color? authOutline,
    Color? authSuccess,
    Color? authHero,
    Color? authOrbit,
    Color? authDisabled,
    Color? authOnDisabled,
    Color? bgDisabled,
    Color? bgElevated,
    Color? bgHover,
    Color? bgPrimary,
    Color? bgSecondary,
    Color? bgSelected,
    Color? bgTertiary,
    Color? borderHover,
    Color? borderPrimary,
    Color? borderSecondary,
    Color? borderSelected,
    Color? menuText,
    Color? menuIcon,
    Color? messageIncomingBackground,
    Color? messageIncomingForeground,
    Color? messageIncomingBorder,
    Color? messageCanvas,
    Color? messageOutgoingBackground,
    Color? messageOutgoingForeground,
    Color? messageOutgoingBorder,
    Color? messageSelectedBackground,
    Color? messageSelectedBorder,
    Color? messageFailedBackground,
    Color? messageFailedForeground,
    Color? messageFailedBorder,
    Color? messageMetaForeground,
    Color? messageStatusPending,
    Color? messageStatusSent,
    Color? messageStatusDelivered,
    Color? messageStatusRead,
    Color? messageStatusFailed,
    Color? messageStatusOnOutgoing,
    Color? messageStatusReadOnOutgoing,
    Color? messageReplyBackground,
    Color? messageReplyBorder,
    Color? messageReactionBackground,
    Color? messageReactionSelected,
    Color? messageSheetScrim,
    Color? error,
    Color? errorHover,
    Color? errorActive,
    Color? errorText,
    Color? focusRing,
    Color? important,
    Color? info,
    Color? infoText,
    Color? pinned,
    Color? primary,
    Color? primaryActive,
    Color? primaryHover,
    Color? primaryText,
    Color? robot,
    Color? success,
    Color? successText,
    Color? textDisabled,
    Color? textLink,
    Color? textLinkHover,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? warning,
    Color? warningText,
    Color? scrim,
    Color? mediaStage,
    Color? mediaOnStage,
    Color? mediaStageShade,
    Color? avatarTintBlueBg,
    Color? avatarTintBlueFg,
    Color? avatarTintPurpleBg,
    Color? avatarTintPurpleFg,
    Color? avatarTintPinkBg,
    Color? avatarTintPinkFg,
    Color? avatarTintGreenBg,
    Color? avatarTintGreenFg,
    Color? avatarTintAmberBg,
    Color? avatarTintAmberFg,
    Color? avatarTintSlateBg,
    Color? avatarTintSlateFg,
    Color? redPacketStart,
    Color? redPacketMiddle,
    Color? redPacketEnd,
    Color? redPacketGold,
    Color? redPacketGoldDeep,
    Color? redPacketOnSurface,
    Color? redPacketFadedInk,
    Color? redPacketFadedMixTarget,
    Color? redPacketAccent,
    Color? redPacketEndHover,
    Color? redPacketEndActive,
    Color? chartSeries1,
    Color? chartSeries2,
    Color? chartSeries3,
    Color? chartSeries4,
    Color? chartSeries5,
    Color? chartSeries6,
    Color? callStage,
    Color? callStageTint,
    Color? callOnStage,
    Color? callOnStageSecondary,
    Color? callControl,
    Color? callControlHover,
    Color? callControlActive,
    Color? callOnControlActive,
    Color? callHangup,
    Color? callHangupPressed,
    Color? callAccept,
    Color? callAcceptPressed,
    Color? callSpeaking,
    Color? callTile,
    Color? callChip,
    Color? callPopover,
    Color? callErrorText,
    Color? tileGreenBackground,
    Color? tileGreenForeground,
    Color? tileBlueBackground,
    Color? tileBlueForeground,
    Color? tileAmberBackground,
    Color? tileAmberForeground,
    Color? tileOrangeBackground,
    Color? tileOrangeForeground,
    Color? tileRedBackground,
    Color? tileRedForeground,
    Color? tileVioletBackground,
    Color? tileVioletForeground,
  }) => FlareColors(
    authOutline: authOutline ?? this.authOutline,
    authSuccess: authSuccess ?? this.authSuccess,
    authHero: authHero ?? this.authHero,
    authOrbit: authOrbit ?? this.authOrbit,
    authDisabled: authDisabled ?? this.authDisabled,
    authOnDisabled: authOnDisabled ?? this.authOnDisabled,
    bgDisabled: bgDisabled ?? this.bgDisabled,
    bgElevated: bgElevated ?? this.bgElevated,
    bgHover: bgHover ?? this.bgHover,
    bgPrimary: bgPrimary ?? this.bgPrimary,
    bgSecondary: bgSecondary ?? this.bgSecondary,
    bgSelected: bgSelected ?? this.bgSelected,
    bgTertiary: bgTertiary ?? this.bgTertiary,
    borderHover: borderHover ?? this.borderHover,
    borderPrimary: borderPrimary ?? this.borderPrimary,
    borderSecondary: borderSecondary ?? this.borderSecondary,
    borderSelected: borderSelected ?? this.borderSelected,
    menuText: menuText ?? this.menuText,
    menuIcon: menuIcon ?? this.menuIcon,
    messageIncomingBackground: messageIncomingBackground ?? this.messageIncomingBackground,
    messageIncomingForeground: messageIncomingForeground ?? this.messageIncomingForeground,
    messageIncomingBorder: messageIncomingBorder ?? this.messageIncomingBorder,
    messageCanvas: messageCanvas ?? this.messageCanvas,
    messageOutgoingBackground: messageOutgoingBackground ?? this.messageOutgoingBackground,
    messageOutgoingForeground: messageOutgoingForeground ?? this.messageOutgoingForeground,
    messageOutgoingBorder: messageOutgoingBorder ?? this.messageOutgoingBorder,
    messageSelectedBackground: messageSelectedBackground ?? this.messageSelectedBackground,
    messageSelectedBorder: messageSelectedBorder ?? this.messageSelectedBorder,
    messageFailedBackground: messageFailedBackground ?? this.messageFailedBackground,
    messageFailedForeground: messageFailedForeground ?? this.messageFailedForeground,
    messageFailedBorder: messageFailedBorder ?? this.messageFailedBorder,
    messageMetaForeground: messageMetaForeground ?? this.messageMetaForeground,
    messageStatusPending: messageStatusPending ?? this.messageStatusPending,
    messageStatusSent: messageStatusSent ?? this.messageStatusSent,
    messageStatusDelivered: messageStatusDelivered ?? this.messageStatusDelivered,
    messageStatusRead: messageStatusRead ?? this.messageStatusRead,
    messageStatusFailed: messageStatusFailed ?? this.messageStatusFailed,
    messageStatusOnOutgoing: messageStatusOnOutgoing ?? this.messageStatusOnOutgoing,
    messageStatusReadOnOutgoing: messageStatusReadOnOutgoing ?? this.messageStatusReadOnOutgoing,
    messageReplyBackground: messageReplyBackground ?? this.messageReplyBackground,
    messageReplyBorder: messageReplyBorder ?? this.messageReplyBorder,
    messageReactionBackground: messageReactionBackground ?? this.messageReactionBackground,
    messageReactionSelected: messageReactionSelected ?? this.messageReactionSelected,
    messageSheetScrim: messageSheetScrim ?? this.messageSheetScrim,
    error: error ?? this.error,
    errorHover: errorHover ?? this.errorHover,
    errorActive: errorActive ?? this.errorActive,
    errorText: errorText ?? this.errorText,
    focusRing: focusRing ?? this.focusRing,
    important: important ?? this.important,
    info: info ?? this.info,
    infoText: infoText ?? this.infoText,
    pinned: pinned ?? this.pinned,
    primary: primary ?? this.primary,
    primaryActive: primaryActive ?? this.primaryActive,
    primaryHover: primaryHover ?? this.primaryHover,
    primaryText: primaryText ?? this.primaryText,
    robot: robot ?? this.robot,
    success: success ?? this.success,
    successText: successText ?? this.successText,
    textDisabled: textDisabled ?? this.textDisabled,
    textLink: textLink ?? this.textLink,
    textLinkHover: textLinkHover ?? this.textLinkHover,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textTertiary: textTertiary ?? this.textTertiary,
    warning: warning ?? this.warning,
    warningText: warningText ?? this.warningText,
    scrim: scrim ?? this.scrim,
    mediaStage: mediaStage ?? this.mediaStage,
    mediaOnStage: mediaOnStage ?? this.mediaOnStage,
    mediaStageShade: mediaStageShade ?? this.mediaStageShade,
    avatarTintBlueBg: avatarTintBlueBg ?? this.avatarTintBlueBg,
    avatarTintBlueFg: avatarTintBlueFg ?? this.avatarTintBlueFg,
    avatarTintPurpleBg: avatarTintPurpleBg ?? this.avatarTintPurpleBg,
    avatarTintPurpleFg: avatarTintPurpleFg ?? this.avatarTintPurpleFg,
    avatarTintPinkBg: avatarTintPinkBg ?? this.avatarTintPinkBg,
    avatarTintPinkFg: avatarTintPinkFg ?? this.avatarTintPinkFg,
    avatarTintGreenBg: avatarTintGreenBg ?? this.avatarTintGreenBg,
    avatarTintGreenFg: avatarTintGreenFg ?? this.avatarTintGreenFg,
    avatarTintAmberBg: avatarTintAmberBg ?? this.avatarTintAmberBg,
    avatarTintAmberFg: avatarTintAmberFg ?? this.avatarTintAmberFg,
    avatarTintSlateBg: avatarTintSlateBg ?? this.avatarTintSlateBg,
    avatarTintSlateFg: avatarTintSlateFg ?? this.avatarTintSlateFg,
    redPacketStart: redPacketStart ?? this.redPacketStart,
    redPacketMiddle: redPacketMiddle ?? this.redPacketMiddle,
    redPacketEnd: redPacketEnd ?? this.redPacketEnd,
    redPacketGold: redPacketGold ?? this.redPacketGold,
    redPacketGoldDeep: redPacketGoldDeep ?? this.redPacketGoldDeep,
    redPacketOnSurface: redPacketOnSurface ?? this.redPacketOnSurface,
    redPacketFadedInk: redPacketFadedInk ?? this.redPacketFadedInk,
    redPacketFadedMixTarget: redPacketFadedMixTarget ?? this.redPacketFadedMixTarget,
    redPacketAccent: redPacketAccent ?? this.redPacketAccent,
    redPacketEndHover: redPacketEndHover ?? this.redPacketEndHover,
    redPacketEndActive: redPacketEndActive ?? this.redPacketEndActive,
    chartSeries1: chartSeries1 ?? this.chartSeries1,
    chartSeries2: chartSeries2 ?? this.chartSeries2,
    chartSeries3: chartSeries3 ?? this.chartSeries3,
    chartSeries4: chartSeries4 ?? this.chartSeries4,
    chartSeries5: chartSeries5 ?? this.chartSeries5,
    chartSeries6: chartSeries6 ?? this.chartSeries6,
    callStage: callStage ?? this.callStage,
    callStageTint: callStageTint ?? this.callStageTint,
    callOnStage: callOnStage ?? this.callOnStage,
    callOnStageSecondary: callOnStageSecondary ?? this.callOnStageSecondary,
    callControl: callControl ?? this.callControl,
    callControlHover: callControlHover ?? this.callControlHover,
    callControlActive: callControlActive ?? this.callControlActive,
    callOnControlActive: callOnControlActive ?? this.callOnControlActive,
    callHangup: callHangup ?? this.callHangup,
    callHangupPressed: callHangupPressed ?? this.callHangupPressed,
    callAccept: callAccept ?? this.callAccept,
    callAcceptPressed: callAcceptPressed ?? this.callAcceptPressed,
    callSpeaking: callSpeaking ?? this.callSpeaking,
    callTile: callTile ?? this.callTile,
    callChip: callChip ?? this.callChip,
    callPopover: callPopover ?? this.callPopover,
    callErrorText: callErrorText ?? this.callErrorText,
    tileGreenBackground: tileGreenBackground ?? this.tileGreenBackground,
    tileGreenForeground: tileGreenForeground ?? this.tileGreenForeground,
    tileBlueBackground: tileBlueBackground ?? this.tileBlueBackground,
    tileBlueForeground: tileBlueForeground ?? this.tileBlueForeground,
    tileAmberBackground: tileAmberBackground ?? this.tileAmberBackground,
    tileAmberForeground: tileAmberForeground ?? this.tileAmberForeground,
    tileOrangeBackground: tileOrangeBackground ?? this.tileOrangeBackground,
    tileOrangeForeground: tileOrangeForeground ?? this.tileOrangeForeground,
    tileRedBackground: tileRedBackground ?? this.tileRedBackground,
    tileRedForeground: tileRedForeground ?? this.tileRedForeground,
    tileVioletBackground: tileVioletBackground ?? this.tileVioletBackground,
    tileVioletForeground: tileVioletForeground ?? this.tileVioletForeground,
  );

  static const FlareColors violetLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFF0ECFC),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFF7C3AED),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFF6D28D9),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF5B21B6),
    messageSelectedBackground: Color(0xFFF0ECFC),
    messageSelectedBorder: Color(0xFF7C3AED),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFF6D28D9),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFEDE9FE),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFF8B5CF6),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFEDE9FE),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x576D28D9),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFF6D28D9),
    primary: Color(0xFF6D28D9),
    primaryActive: Color(0xFF4C1D95),
    primaryHover: Color(0xFF5B21B6),
    primaryText: Color(0xFF6D28D9),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFF6D28D9),
    textLinkHover: Color(0xFF5B21B6),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors violetDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF2D2340),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFFA78BFA),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF5B21B6),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF8B5CF6),
    messageSelectedBackground: Color(0xFF2D2340),
    messageSelectedBorder: Color(0xFFA78BFA),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFFC4B5FD),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFEDE9FE),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFFA78BFA),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x4D8B5CF6),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x6BC4B5FD),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFFC4B5FD),
    primary: Color(0xFF6D28D9),
    primaryActive: Color(0xFF5B21B6),
    primaryHover: Color(0xFF7C3AED),
    primaryText: Color(0xFFC4B5FD),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFFC4B5FD),
    textLinkHover: Color(0xFFDDD6FE),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors oceanLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFEFF6FF),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFF2563EB),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFF1D4ED8),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF1E40AF),
    messageSelectedBackground: Color(0xFFEFF6FF),
    messageSelectedBorder: Color(0xFF2563EB),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFF1D4ED8),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFDBEAFE),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFF3B82F6),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFDBEAFE),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x572563EB),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFF1D4ED8),
    primary: Color(0xFF1D4ED8),
    primaryActive: Color(0xFF1E3A8A),
    primaryHover: Color(0xFF1E40AF),
    primaryText: Color(0xFF1D4ED8),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFF1D4ED8),
    textLinkHover: Color(0xFF1E40AF),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors oceanDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF172A46),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFF60A5FA),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF1E40AF),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF3B82F6),
    messageSelectedBackground: Color(0xFF172A46),
    messageSelectedBorder: Color(0xFF60A5FA),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFF93C5FD),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFDBEAFE),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFF60A5FA),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x4D3B82F6),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x6B93C5FD),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFF93C5FD),
    primary: Color(0xFF1E40AF),
    primaryActive: Color(0xFF1E3A8A),
    primaryHover: Color(0xFF1D4ED8),
    primaryText: Color(0xFF93C5FD),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFF93C5FD),
    textLinkHover: Color(0xFFBFDBFE),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors forestLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFF0FDF4),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFF16A34A),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFF15803D),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF166534),
    messageSelectedBackground: Color(0xFFF0FDF4),
    messageSelectedBorder: Color(0xFF16A34A),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFF15803D),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFDCFCE7),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFF22C55E),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFDCFCE7),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x5716A34A),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFF15803D),
    primary: Color(0xFF15803D),
    primaryActive: Color(0xFF14532D),
    primaryHover: Color(0xFF166534),
    primaryText: Color(0xFF166534),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFF166534),
    textLinkHover: Color(0xFF14532D),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors forestDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF183528),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFF4ADE80),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF166534),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF22C55E),
    messageSelectedBackground: Color(0xFF183528),
    messageSelectedBorder: Color(0xFF4ADE80),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFF86EFAC),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFDCFCE7),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFF4ADE80),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x4722C55E),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x6686EFAC),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFF86EFAC),
    primary: Color(0xFF166534),
    primaryActive: Color(0xFF14532D),
    primaryHover: Color(0xFF15803D),
    primaryText: Color(0xFF86EFAC),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFF86EFAC),
    textLinkHover: Color(0xFFBBF7D0),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors sunsetLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFFFF7ED),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFFEA580C),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFFC2410C),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF9A3412),
    messageSelectedBackground: Color(0xFFFFF7ED),
    messageSelectedBorder: Color(0xFFEA580C),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFFC2410C),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFFFEDD5),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFFF97316),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFFFEDD5),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x57EA580C),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFFC2410C),
    primary: Color(0xFFC2410C),
    primaryActive: Color(0xFF7C2D12),
    primaryHover: Color(0xFF9A3412),
    primaryText: Color(0xFF9A3412),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFF9A3412),
    textLinkHover: Color(0xFF7C2D12),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors sunsetDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF3B2619),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFFFB923C),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF9A3412),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFFEA580C),
    messageSelectedBackground: Color(0xFF3B2619),
    messageSelectedBorder: Color(0xFFFB923C),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFFFDBA74),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFFFEDD5),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFFFB923C),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x47F97316),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x66FDBA74),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFFFDBA74),
    primary: Color(0xFF9A3412),
    primaryActive: Color(0xFF7C2D12),
    primaryHover: Color(0xFFC2410C),
    primaryText: Color(0xFFFDBA74),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFFFDBA74),
    textLinkHover: Color(0xFFFED7AA),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors roseLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFFFF1F2),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFFE11D48),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFFBE123C),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF9F1239),
    messageSelectedBackground: Color(0xFFFFF1F2),
    messageSelectedBorder: Color(0xFFE11D48),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFFBE123C),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFFFE4E6),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFFF43F5E),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFFFE4E6),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x52E11D48),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFFBE123C),
    primary: Color(0xFFBE123C),
    primaryActive: Color(0xFF881337),
    primaryHover: Color(0xFF9F1239),
    primaryText: Color(0xFFBE123C),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFFBE123C),
    textLinkHover: Color(0xFF9F1239),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors roseDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF3B2028),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFFFB7185),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF9F1239),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFFE11D48),
    messageSelectedBackground: Color(0xFF3B2028),
    messageSelectedBorder: Color(0xFFFB7185),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFFFDA4AF),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFFFE4E6),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFFFB7185),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x47F43F5E),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x66FDA4AF),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFFFDA4AF),
    primary: Color(0xFF9F1239),
    primaryActive: Color(0xFF881337),
    primaryHover: Color(0xFFBE123C),
    primaryText: Color(0xFFFDA4AF),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFFFDA4AF),
    textLinkHover: Color(0xFFFECDD3),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors graphiteLight = FlareColors(
    authOutline: Color(0xFF828897),
    authSuccess: Color(0xFF147658),
    authHero: Color(0xFFF1EDFF),
    authOrbit: Color(0xFFDED6FB),
    authDisabled: Color(0xFFEDE7FA),
    authOnDisabled: Color(0xFF69588B),
    bgDisabled: Color(0xFFF1F2F5),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFF1F2F5),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F8FA),
    bgSelected: Color(0xFFF1F5F9),
    bgTertiary: Color(0xFFF1F2F5),
    borderHover: Color(0xFFC9CDD7),
    borderPrimary: Color(0xFFE8E9ED),
    borderSecondary: Color(0xFFECEEF2),
    borderSelected: Color(0xFF64748B),
    menuText: Color(0xFF20232D),
    menuIcon: Color(0xFF5C6371),
    messageIncomingBackground: Color(0xFFFFFFFF),
    messageIncomingForeground: Color(0xFF20232D),
    messageIncomingBorder: Color(0xFFE8E9ED),
    messageCanvas: Color(0xFFF7F8FA),
    messageOutgoingBackground: Color(0xFF475569),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF334155),
    messageSelectedBackground: Color(0xFFF1F5F9),
    messageSelectedBorder: Color(0xFF64748B),
    messageFailedBackground: Color(0xFFFEF2F2),
    messageFailedForeground: Color(0xFFB91C1C),
    messageFailedBorder: Color(0xFFFCA5A5),
    messageMetaForeground: Color(0xFF5C6371),
    messageStatusPending: Color(0xFF5C6371),
    messageStatusSent: Color(0xFF5C6371),
    messageStatusDelivered: Color(0xFF5C6371),
    messageStatusRead: Color(0xFF475569),
    messageStatusFailed: Color(0xFFDC2626),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFE2E8F0),
    messageReplyBackground: Color(0xFFF7F8FA),
    messageReplyBorder: Color(0xFF64748B),
    messageReactionBackground: Color(0xFFF1F2F5),
    messageReactionSelected: Color(0xFFE2E8F0),
    messageSheetScrim: Color(0x520C0E16),
    error: Color(0xFFC62828),
    errorHover: Color(0xFFBC2626),
    errorActive: Color(0xFFB22424),
    errorText: Color(0xFFC62828),
    focusRing: Color(0x57475569),
    important: Color(0xFFB45309),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFF4F46E5),
    pinned: Color(0xFF475569),
    primary: Color(0xFF475569),
    primaryActive: Color(0xFF1E293B),
    primaryHover: Color(0xFF334155),
    primaryText: Color(0xFF475569),
    robot: Color(0xFF64748B),
    success: Color(0xFF16A34A),
    successText: Color(0xFF15803D),
    textDisabled: Color(0xFFB7BDC8),
    textLink: Color(0xFF475569),
    textLinkHover: Color(0xFF334155),
    textPrimary: Color(0xFF20232D),
    textSecondary: Color(0xFF5C6371),
    textTertiary: Color(0xFF5F6776),
    warning: Color(0xFFB45309),
    warningText: Color(0xFFB45309),
    scrim: Color(0x66151220),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFFDBEAFE),
    avatarTintBlueFg: Color(0xFF1D4ED8),
    avatarTintPurpleBg: Color(0xFFE9D5FF),
    avatarTintPurpleFg: Color(0xFF6D28D9),
    avatarTintPinkBg: Color(0xFFFBCFE8),
    avatarTintPinkFg: Color(0xFF9D174D),
    avatarTintGreenBg: Color(0xFFD1FAE5),
    avatarTintGreenFg: Color(0xFF047857),
    avatarTintAmberBg: Color(0xFFFEF3C7),
    avatarTintAmberFg: Color(0xFFB45309),
    avatarTintSlateBg: Color(0xFFE5E7EB),
    avatarTintSlateFg: Color(0xFF374151),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFF5C140E),
    redPacketFadedMixTarget: Color(0xFFFFFFFF),
    redPacketAccent: Color(0xFFC8291F),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF2A78D6),
    chartSeries2: Color(0xFFEB6834),
    chartSeries3: Color(0xFF1BAF7A),
    chartSeries4: Color(0xFFEDA100),
    chartSeries5: Color(0xFFE87BA4),
    chartSeries6: Color(0xFF6250D6),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFFDCF5ED),
    tileGreenForeground: Color(0xFF137A65),
    tileBlueBackground: Color(0xFFE7EFFF),
    tileBlueForeground: Color(0xFF2359BF),
    tileAmberBackground: Color(0xFFFFEFD8),
    tileAmberForeground: Color(0xFFA3510C),
    tileOrangeBackground: Color(0xFFFFF0DE),
    tileOrangeForeground: Color(0xFFB7521C),
    tileRedBackground: Color(0xFFFFE8EA),
    tileRedForeground: Color(0xFFC63550),
    tileVioletBackground: Color(0xFFF1EDFF),
    tileVioletForeground: Color(0xFF6750C5),
  );

  static const FlareColors graphiteDark = FlareColors(
    authOutline: Color(0xFF858B9A),
    authSuccess: Color(0xFF83DFC0),
    authHero: Color(0xFF251E39),
    authOrbit: Color(0xFF393052),
    authDisabled: Color(0xFF403456),
    authOnDisabled: Color(0xFFCDC1E4),
    bgDisabled: Color(0xFF292D37),
    bgElevated: Color(0xFF292D37),
    bgHover: Color(0x0FFFFFFF),
    bgPrimary: Color(0xFF20232B),
    bgSecondary: Color(0xFF17191F),
    bgSelected: Color(0xFF2B3440),
    bgTertiary: Color(0xFF292D37),
    borderHover: Color(0x29FFFFFF),
    borderPrimary: Color(0x1AFFFFFF),
    borderSecondary: Color(0x14FFFFFF),
    borderSelected: Color(0xFF94A3B8),
    menuText: Color(0xFFF2F2F2),
    menuIcon: Color(0xFFAAABB0),
    messageIncomingBackground: Color(0xFF20232B),
    messageIncomingForeground: Color(0xF0FFFFFF),
    messageIncomingBorder: Color(0x1AFFFFFF),
    messageCanvas: Color(0xFF17191F),
    messageOutgoingBackground: Color(0xFF475569),
    messageOutgoingForeground: Color(0xFFFFFFFF),
    messageOutgoingBorder: Color(0xFF64748B),
    messageSelectedBackground: Color(0xFF2B3440),
    messageSelectedBorder: Color(0xFF94A3B8),
    messageFailedBackground: Color(0xFF3F1D24),
    messageFailedForeground: Color(0xFFFCA5A5),
    messageFailedBorder: Color(0xFF991B1B),
    messageMetaForeground: Color(0xFF9AA3B3),
    messageStatusPending: Color(0xFF9AA3B3),
    messageStatusSent: Color(0xFF9AA3B3),
    messageStatusDelivered: Color(0x9EFFFFFF),
    messageStatusRead: Color(0xFFCBD5E1),
    messageStatusFailed: Color(0xFFF87171),
    messageStatusOnOutgoing: Color(0xFFFFFFFF),
    messageStatusReadOnOutgoing: Color(0xFFE2E8F0),
    messageReplyBackground: Color(0x12FFFFFF),
    messageReplyBorder: Color(0xFF94A3B8),
    messageReactionBackground: Color(0x14FFFFFF),
    messageReactionSelected: Color(0x4794A3B8),
    messageSheetScrim: Color(0x99080610),
    error: Color(0xFFDC2626),
    errorHover: Color(0xFFD12424),
    errorActive: Color(0xFFC62222),
    errorText: Color(0xFFF87171),
    focusRing: Color(0x61CBD5E1),
    important: Color(0xFFD97706),
    info: Color(0xFF6D5DF6),
    infoText: Color(0xFFA5B4FC),
    pinned: Color(0xFFCBD5E1),
    primary: Color(0xFF475569),
    primaryActive: Color(0xFF334155),
    primaryHover: Color(0xFF64748B),
    primaryText: Color(0xFFCBD5E1),
    robot: Color(0xFF94A3B8),
    success: Color(0xFF16A34A),
    successText: Color(0xFF4ADE80),
    textDisabled: Color(0x47FFFFFF),
    textLink: Color(0xFFCBD5E1),
    textLinkHover: Color(0xFFE2E8F0),
    textPrimary: Color(0xF0FFFFFF),
    textSecondary: Color(0x9EFFFFFF),
    textTertiary: Color(0xFF9AA3B3),
    warning: Color(0xFFA16207),
    warningText: Color(0xFFFBBF24),
    scrim: Color(0x99080610),
    mediaStage: Color(0xF00B0912),
    mediaOnStage: Color(0xEBFFFFFF),
    mediaStageShade: Color(0x8C0B0912),
    avatarTintBlueBg: Color(0xFF1F3266),
    avatarTintBlueFg: Color(0xFFBFDBFE),
    avatarTintPurpleBg: Color(0xFF3A2566),
    avatarTintPurpleFg: Color(0xFFDDD6FE),
    avatarTintPinkBg: Color(0xFF5C1F3E),
    avatarTintPinkFg: Color(0xFFFBCFE8),
    avatarTintGreenBg: Color(0xFF15433C),
    avatarTintGreenFg: Color(0xFFA7F3D0),
    avatarTintAmberBg: Color(0xFF58351E),
    avatarTintAmberFg: Color(0xFFFDE68A),
    avatarTintSlateBg: Color(0xFF282D38),
    avatarTintSlateFg: Color(0xFFE5E7EB),
    redPacketStart: Color(0xFFF0503C),
    redPacketMiddle: Color(0xFFE23B2E),
    redPacketEnd: Color(0xFFC8291F),
    redPacketGold: Color(0xFFFFE9B8),
    redPacketGoldDeep: Color(0xFFF6C453),
    redPacketOnSurface: Color(0xFFFFF5E6),
    redPacketFadedInk: Color(0xFFFBE3DE),
    redPacketFadedMixTarget: Color(0xFF2A1513),
    redPacketAccent: Color(0xFFFF7B6B),
    redPacketEndHover: Color(0xFFB4251C),
    redPacketEndActive: Color(0xFFA02119),
    chartSeries1: Color(0xFF3987E5),
    chartSeries2: Color(0xFFD95926),
    chartSeries3: Color(0xFF199E70),
    chartSeries4: Color(0xFFC98500),
    chartSeries5: Color(0xFFD55181),
    chartSeries6: Color(0xFF9085E9),
    callStage: Color(0xFF17151D),
    callStageTint: Color(0xFF2B2340),
    callOnStage: Color(0xFFFFFFFF),
    callOnStageSecondary: Color(0xB8FFFFFF),
    callControl: Color(0x24FFFFFF),
    callControlHover: Color(0x38FFFFFF),
    callControlActive: Color(0xFFFFFFFF),
    callOnControlActive: Color(0xFF17131C),
    callHangup: Color(0xFFDC2626),
    callHangupPressed: Color(0xFFB91C1C),
    callAccept: Color(0xFF16A34A),
    callAcceptPressed: Color(0xFF15803D),
    callSpeaking: Color(0xFF34D17F),
    callTile: Color(0x0FFFFFFF),
    callChip: Color(0x6B000000),
    callPopover: Color(0xFF22232B),
    callErrorText: Color(0xFFF87171),
    tileGreenBackground: Color(0xFF173D3A),
    tileGreenForeground: Color(0xFF86DEC6),
    tileBlueBackground: Color(0xFF25385A),
    tileBlueForeground: Color(0xFFA6C6FF),
    tileAmberBackground: Color(0xFF412C2A),
    tileAmberForeground: Color(0xFFFFBCA0),
    tileOrangeBackground: Color(0xFF412C2A),
    tileOrangeForeground: Color(0xFFFFBCA0),
    tileRedBackground: Color(0xFF412C2A),
    tileRedForeground: Color(0xFFFFBCA0),
    tileVioletBackground: Color(0xFF3E335C),
    tileVioletForeground: Color(0xFFC2B6FD),
  );

  static const FlareColors light = violetLight;
  static const FlareColors dark = violetDark;

  static FlareColors resolve(Brightness brightness, {FlareBrandTheme brand = FlareBrandTheme.violet}) => switch (brand) {
      FlareBrandTheme.violet => brightness == Brightness.dark ? violetDark : violetLight,
      FlareBrandTheme.ocean => brightness == Brightness.dark ? oceanDark : oceanLight,
      FlareBrandTheme.forest => brightness == Brightness.dark ? forestDark : forestLight,
      FlareBrandTheme.sunset => brightness == Brightness.dark ? sunsetDark : sunsetLight,
      FlareBrandTheme.rose => brightness == Brightness.dark ? roseDark : roseLight,
      FlareBrandTheme.graphite => brightness == Brightness.dark ? graphiteDark : graphiteLight,
    };

  static FlareColors of(Object source, {FlareBrandTheme brand = FlareBrandTheme.violet}) {
    if (source is BuildContext) {
      final inherited = FlareTheme.maybeOf(source);
      final dark = flareThemeIsDark(
        inherited?.mode ?? FlareThemeMode.system,
        systemDark: flareSystemDark(source),
      );
      final colors = dark ? inherited?.darkColors ?? inherited?.colors : inherited?.colors;
      return colors ?? resolve(dark ? Brightness.dark : Brightness.light, brand: inherited?.brand ?? brand);
    }
    return resolve(source as Brightness, brand: brand);
  }
}

/// The theme a host asks for: [light] and [dark] are the person overriding the system, [system] follows it.
enum FlareThemeMode { light, dark, system }

/// Whether to draw dark (`spec/theme-mode-vectors.json`, the same rule on four kits).
bool flareThemeIsDark(FlareThemeMode mode, {required bool systemDark}) =>
    mode == FlareThemeMode.system ? systemDark : mode == FlareThemeMode.dark;

/// What the app itself is set to: the enclosing Material theme's brightness, which `MaterialApp` resolves from the
/// platform for `ThemeMode.system` and which a host (or a test) can set directly by wrapping in a `Theme`.
bool flareSystemDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

/// The kit's theme for this subtree. [mode] is the person's choice, which the host holds and stores.
class FlareTheme extends InheritedWidget {
  const FlareTheme({
    super.key,
    this.brand = FlareBrandTheme.violet,
    this.mode = FlareThemeMode.system,
    this.colors,
    this.darkColors,
    required super.child,
  });
  final FlareBrandTheme brand;
  final FlareThemeMode mode;

  /// Fixed colours for this subtree, in either brightness unless [darkColors] is set.
  final FlareColors? colors;

  /// The colours of dark mode. With these, [colors] holds for light mode alone, so a subtree that sets its own
  /// brightness follows it.
  final FlareColors? darkColors;
  static FlareTheme? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<FlareTheme>();
  @override
  bool updateShouldNotify(FlareTheme oldWidget) =>
      brand != oldWidget.brand || mode != oldWidget.mode || colors != oldWidget.colors || darkColors != oldWidget.darkColors;
}

/// A named text role: what a title, a section header, body text or a caption is, in one place
/// (FR-051). Sizes are logical px; [weight] is the CSS weight the platform maps to its own.
class FlareTextRole {
  const FlareTextRole({required this.fontSize, required this.lineHeight, required this.weight});
  final double fontSize;
  final double lineHeight;
  final int weight;
}

/// Flare IM text roles.
abstract final class FlareTextRoles {
  static const FlareTextRole title = FlareTextRole(fontSize: 20.0, lineHeight: 1.2, weight: 700);
  static const FlareTextRole section = FlareTextRole(fontSize: 13.0, lineHeight: 1.2, weight: 500);
  static const FlareTextRole body = FlareTextRole(fontSize: 14.0, lineHeight: 1.5, weight: 400);
  static const FlareTextRole caption = FlareTextRole(fontSize: 12.0, lineHeight: 1.5, weight: 400);
  static const FlareTextRole message = FlareTextRole(fontSize: 15.0, lineHeight: 1.55, weight: 400);
  static const FlareTextRole screenTitleMobile = FlareTextRole(fontSize: 24.0, lineHeight: 1.48, weight: 600);
  static const FlareTextRole screenTitle = FlareTextRole(fontSize: 19.0, lineHeight: 1.48, weight: 600);
  static const FlareTextRole subPageTitleMobile = FlareTextRole(fontSize: 17.0, lineHeight: 1.48, weight: 600);
  static const FlareTextRole stateTitle = FlareTextRole(fontSize: 19.0, lineHeight: 1.48, weight: 700);
  static const FlareTextRole listRowMobile = FlareTextRole(fontSize: 16.0, lineHeight: 1.48, weight: 400);
  static const FlareTextRole listRow = FlareTextRole(fontSize: 15.0, lineHeight: 1.48, weight: 400);
  static const FlareTextRole messageMobile = FlareTextRole(fontSize: 16.0, lineHeight: 1.55, weight: 400);
}

/// Flare IM spacing / radius / font-size / line-height / layout tokens (logical px).
abstract final class FlareSizes {
  static const double fontSize2xs = 10.0;
  static const double fontSizeXs = 11.0;
  static const double fontSizeSm = 12.0;
  static const double fontSizeMd = 13.0;
  static const double fontSizeLg = 14.0;
  static const double fontSizeXl = 15.0;
  static const double fontSize2xl = 16.0;
  static const double fontSize3xl = 18.0;
  static const double fontSize4xl = 20.0;
  static const double fontSize5xl = 24.0;
  static const double fontSizeAuthTitle = 28.0;
  static const double fontSizeAuthHeadline = 36.0;
  static const double iconSizeXs = 14.0;
  static const double iconSizeLg = 24.0;
  static const double iconSizeMd = 20.0;
  static const double iconSizeSm = 16.0;
  static const double iconSizeXl = 32.0;
  static const double authFormMaxWidth = 420.0;
  static const double authBrandLogoSize = 44.0;
  static const double authMobileLogoSize = 40.0;
  static const double authArtworkWidth = 320.0;
  static const double avatarSize = 44.0;
  static const double bubbleMaxWidth = 640.0;
  static const double messageTimelineContentMaxWidth = 912.0;
  static const double directoryContentMaxWidth = 880.0;
  static const double chatMinWidth = 360.0;
  static const double navigationRailWidth = 72.0;
  static const double navigationRailMinWidth = 600.0;
  static const double navigationRailDividerWidth = 32.0;
  static const double navigationRailNewSize = 28.0;
  static const double workbenchResizeHandleWidth = 8.0;
  static const double primaryPaneMinWidth = 280.0;
  static const double primaryPaneDefaultWidth = 320.0;
  static const double primaryPaneMaxWidth = 420.0;
  static const double detailPaneDefaultWidth = 300.0;
  static const double detailPaneMaxWidth = 420.0;
  static const double appShellCompactMinWidth = 900.0;
  static const double appShellExpandedMinWidth = 1500.0;
  static const double controlHeightLg = 44.0;
  static const double controlHeightMd = 36.0;
  static const double controlHeightSm = 32.0;
  static const double controlPadXLg = 24.0;
  static const double controlPadXMd = 18.0;
  static const double controlPadXSm = 12.0;
  static const double headerHeight = 60.0;
  static const double headerHeightMobile = 56.0;
  static const double sessionItemHeight = 72.0;
  static const double touchTarget = 48.0;
  static const double touchTargetMin = 44.0;
  static const double conversationRowDesktopHeight = 69.0;
  static const double conversationRowMobileHeight = 74.0;
  static const double messageTimelinePaddingTop = 12.0;
  static const double messageTimelinePaddingBottom = 12.0;
  static const double readableWidth = 740.0;
  static const double lineHeightNone = 1.0;
  static const double lineHeightTight = 1.2;
  static const double lineHeightSnug = 1.4;
  static const double lineHeightNormal = 1.5;
  static const double lineHeightRelaxed = 1.6;
  static const double radiusXs = 3.0;
  static const double radiusBubbleTail = 4.0;
  static const double radiusSm = 6.0;
  static const double radiusMd = 8.0;
  static const double radiusLg = 10.0;
  static const double radiusCard = 12.0;
  static const double radiusXl = 14.0;
  static const double radiusBubble = 14.0;
  static const double radius2xl = 18.0;
  static const double radiusSheet = 22.0;
  static const double radiusFull = 999.0;
  static const double spacing3xs = 2.0;
  static const double spacingXs = 4.0;
  static const double spacing2xs = 6.0;
  static const double spacingSm = 8.0;
  static const double spacing2sm = 10.0;
  static const double spacingMd = 12.0;
  static const double spacing2md = 14.0;
  static const double spacingLg = 16.0;
  static const double spacingXl = 20.0;
  static const double spacing2xl = 24.0;
  static const double componentSwitchWidthSm = 34.0;
  static const double componentSwitchHeightSm = 20.0;
  static const double componentSwitchThumbSm = 14.0;
  static const double componentSwitchWidthMd = 44.0;
  static const double componentSwitchHeightMd = 26.0;
  static const double componentSwitchThumbMd = 20.0;
  static const double componentSwitchWidthLg = 52.0;
  static const double componentSwitchHeightLg = 32.0;
  static const double componentSwitchThumbLg = 26.0;
  static const double componentIconButtonSideSm = 30.0;
  static const double componentIconButtonSideMd = 38.0;
  static const double componentIconButtonSideLg = 46.0;
  static const double componentIconButtonGlyphSm = 16.0;
  static const double componentIconButtonGlyphMd = 20.0;
  static const double componentIconButtonGlyphLg = 24.0;
  static const double componentRadioIndicator = 18.0;
  static const double componentRadioDot = 9.0;
  static const double componentBubblePaddingX = 14.0;
  static const double componentBubblePaddingY = 9.0;
  static const double componentMessageAvatarSize = 35.0;
  static const double componentMeIdentityAvatarSize = 64.0;
  static const double componentMessageSheetHandleWidth = 34.0;
  static const double componentMessageSheetHandleHeight = 4.0;
  static const double componentMessageSheetRadius = 18.0;
  static const double componentMessageSheetMaxHeightRatio = 0.72;
  static const double componentMessageSheetMaxWidth = 520.0;
  static const double componentMessageStickerSize = 160.0;
  static const double componentMessageStickerPixelScale = 0.5;
  static const double componentMessageStickerPlaceholderSize = 120.0;
  static const double componentMessageReactionSize = 27.0;
  static const double componentMessageReactionHitHeight = 46.0;
  static const double componentMessageQuickBlockSize = 46.0;
  static const double componentMessageQuickIconSize = 23.0;
  static const double componentMessageListRowMinHeight = 52.0;
  static const double componentMessageContextMenuWidth = 184.0;
  static const double componentMessageReactionPickerWidth = 224.0;
  static const double componentReadReceiptRingSize = 17.0;
  static const double componentEmojiPanelWidth = 400.0;
  static const double componentEmojiPanelHeight = 372.0;
  static const double componentComposerPanelWidth = 400.0;
  static const double componentPersonalCardWidth = 300.0;
  static const double componentPersonalCardAvatarSize = 48.0;
  static const double componentRestoreLogoSize = 60.0;
  static const double componentSelectFieldMinWidth = 160.0;
  static const double componentTimeFieldMinWidth = 130.0;
  static const double componentDateFieldMinWidth = 150.0;
  static const double componentCommandPaletteMaxWidth = 640.0;
  static const double componentCommandPaletteMaxHeight = 560.0;
  static const double componentCreateGroupSheetMaxHeight = 720.0;
  static const double componentCreateGroupSheetMaxHeightRatio = 0.9;
  static const double componentMomentActivityDetailMaxHeightRatio = 0.88;
  static const double componentComposerActionHeight = 40.0;
  static const double componentComposerActionWidth = 44.0;
  static const double componentComposerToolbarIcon = 34.0;
  static const double componentComposerToolbarWidth = 44.0;
  static const double componentComposerDesktopHeight = 46.0;
  static const double componentBubbleRichMinWidth = 220.0;
  static const double componentBubbleSystemMaxWidth = 560.0;
  static const double componentMessageGutterInline = 16.0;
  static const double componentMessageTailSpace = 10.0;
  static const double componentMediaCardMinWidth = 220.0;
  static const double componentMediaImageMaxWidth = 320.0;
  static const double componentMediaVideoWidth = 320.0;
  static const double componentRichCardWidth = 320.0;
  static const double componentEphemeralCardWidth = 264.0;
  static const double componentFailedImageWidth = 235.0;
  static const double componentFailedImageHeight = 128.0;
  static const double componentRichCardCompactWidth = 240.0;
  static const double componentRichCardMediaHeight = 148.0;
  static const double componentSheetWidth = 420.0;
  static const double componentSheetDialogWidth = 480.0;
  static const double componentGlobalSearchPanelWidth = 568.0;
  static const double componentConversationRowMetaWidth = 60.0;
  static const double componentConversationRowMobilePaddingX = 17.0;
  static const double componentConversationRowMobilePaddingY = 11.0;
  static const double componentBubbleMaxWidthRatioCompact = 0.8;
  static const double componentBubbleMaxWidthRatioRegular = 0.62;
  static const double componentRedPacketCardWidth = 280.0;
  static const double componentRedPacketEnvelopeWidth = 300.0;
  static const double componentRedPacketEnvelopeMinHeight = 440.0;
  static const double componentRedPacketOpenButtonSize = 96.0;
  static const double componentRedPacketAmountFontSize = 44.0;
  static const double componentRedPacketDetailHeaderHeight = 72.0;
  static const double componentRedPacketFadedMix = 0.4;
  static const double componentCallPreviewWidth = 112.0;
  static const double componentMessageRowPaddingBlock = 2.0;
  static const double componentMessageGroupStartPadding = 4.0;
  static const double componentMessageGroupGap = 6.0;
  static const double componentMessageBubblePaddingBlockCompact = 8.0;
  static const double componentRedPacketDetailAmountFontSize = 32.0;
  static const double componentQrCardWidth = 320.0;
  static const double componentQrCodeSize = 220.0;
  static const double componentCallControlSize = 56.0;
  static const double componentCallHangupSize = 64.0;
  static const double componentCallAvatarSize = 96.0;
  static const double componentCallAvatarSizeWindow = 80.0;
  static const double componentCallTileAvatar = 56.0;
  static const double componentCallDockHeight = 56.0;
  static const double componentCallWindowAudioWidth = 400.0;
  static const double componentCallWindowAudioHeight = 560.0;
  static const double componentCallWindowVideoWidth = 720.0;
  static const double componentCallWindowVideoHeight = 540.0;
  static const double componentCallIncomingBannerWidth = 360.0;
  static const double componentAmountHeroFontSize = 32.0;
  static const double componentResultIconSize = 56.0;
  static const double componentDocumentFrameRatio = 1.586;
  static const double componentCaptureShutterSize = 72.0;
  static const double componentCapturePreviewWidth = 560.0;
  static const double componentDocumentSlotHeight = 112.0;
  static const double componentFormColumnWidth = 560.0;
  static const double componentActionMinWidth = 120.0;
  static const double componentRedPacketAmountFontSizeWide = 36.0;
  static const double componentSkeletonCardHeight = 160.0;
  static const double componentDocumentThumbHeight = 72.0;
  static const double componentRedPacketFormRowHeight = 56.0;
  static const double componentPinCellWidth = 44.0;
  static const double componentPinCellHeight = 52.0;
  static const double componentPaymentDialogWidth = 400.0;
  static const double componentRedPacketArchCompactHeight = 32.0;
  static const double componentRedPacketDetailAvatarSize = 56.0;
  static const double componentRedPacketClaimRowHeight = 64.0;
  static const double componentCallIncomingBannerHeight = 88.0;
  static const double componentCallIncomingBannerAvatar = 48.0;
  static const double componentCallFailedActionWidth = 160.0;
  static const double componentCallDevicePanelWidth = 280.0;
  static const double componentCallStripTileHeight = 96.0;
  static const double componentRedPacketCloseSize = 36.0;
  static const double componentAccountSetupActionWidth = 200.0;
  static const double componentRecordRowHeight = 64.0;
  static const double componentPinCellMinWidth = 36.0;
  static const double componentCallDockAvatarSize = 40.0;
  static const double componentCallDockKeySize = 36.0;
  static const double componentFocusRingWidth = 2.0;
  static const double componentFocusRingOffset = 3.0;
  static const double componentCallDockNameMaxWidth = 140.0;
  static const double componentRecordIconSize = 36.0;
  static const double componentCaptureFrameStroke = 3.0;
  static const double componentCapturePreviewRatio = 1.6;
  static const double componentPressScale = 0.98;
  static const double componentLauncherScale = 0.965;
  static const double componentMenuScale = 0.977;
  static const double componentToolPanelScale = 0.976;
  static const double componentToolPanelOffset = 5.0;
  static const double componentTrayMinOffset = 12.0;
  static const double componentTrayMaxOffset = 22.0;
  static const double componentVoiceOffset = 10.0;
  static const double componentVoiceScale = 0.97;
  static const double componentVoiceHintOffset = 16.0;
  static const double componentVoiceTipOffset = 5.0;
  static const double componentPushOffset = 30.0;
  static const double componentBackOffset = 16.0;
  static const double componentThreadOffset = 4.0;
  static const double componentSentOffset = 9.0;
  static const double componentInspectorOffset = 22.0;
  static const double componentRegisterOffset = 7.0;
  static const double componentLoginOffset = 5.0;
  static const double componentSearchOffset = 6.0;
  static const double componentResultActionWidth = 240.0;
  static const double componentEmptyStateIconSize = 34.0;
  static const double componentConversationAvatarMobileSize = 48.0;
  static const double componentListAvatarSize = 35.0;
  static const double componentListRowMinHeight = 57.0;
  static const double componentIconTileSize = 35.0;
  static const double componentQuickTileSize = 46.0;
  static const double componentActionTileSize = 44.0;
  static const double componentHeaderNewSize = 32.0;
}

/// Const palette for const widget and ThemeData declarations.
abstract final class FlarePalette {
  static const Color lightAuthOutline = Color(0xFF828897);
  static const Color darkAuthOutline = Color(0xFF858B9A);
  static const Color lightAuthSuccess = Color(0xFF147658);
  static const Color darkAuthSuccess = Color(0xFF83DFC0);
  static const Color lightAuthHero = Color(0xFFF1EDFF);
  static const Color darkAuthHero = Color(0xFF251E39);
  static const Color lightAuthOrbit = Color(0xFFDED6FB);
  static const Color darkAuthOrbit = Color(0xFF393052);
  static const Color lightAuthDisabled = Color(0xFFEDE7FA);
  static const Color darkAuthDisabled = Color(0xFF403456);
  static const Color lightAuthOnDisabled = Color(0xFF69588B);
  static const Color darkAuthOnDisabled = Color(0xFFCDC1E4);
  static const Color lightBgDisabled = Color(0xFFF1F2F5);
  static const Color darkBgDisabled = Color(0xFF292D37);
  static const Color lightBgElevated = Color(0xFFFFFFFF);
  static const Color darkBgElevated = Color(0xFF292D37);
  static const Color lightBgHover = Color(0xFFF1F2F5);
  static const Color darkBgHover = Color(0x0FFFFFFF);
  static const Color lightBgPrimary = Color(0xFFFFFFFF);
  static const Color darkBgPrimary = Color(0xFF20232B);
  static const Color lightBgSecondary = Color(0xFFF7F8FA);
  static const Color darkBgSecondary = Color(0xFF17191F);
  static const Color lightBgSelected = Color(0xFFF0ECFC);
  static const Color darkBgSelected = Color(0x337C3AED);
  static const Color lightBgTertiary = Color(0xFFF1F2F5);
  static const Color darkBgTertiary = Color(0xFF292D37);
  static const Color lightBorderHover = Color(0xFFC9CDD7);
  static const Color darkBorderHover = Color(0x29FFFFFF);
  static const Color lightBorderPrimary = Color(0xFFE8E9ED);
  static const Color darkBorderPrimary = Color(0x1AFFFFFF);
  static const Color lightBorderSecondary = Color(0xFFECEEF2);
  static const Color darkBorderSecondary = Color(0x14FFFFFF);
  static const Color lightBorderSelected = Color(0xFF7C3AED);
  static const Color darkBorderSelected = Color(0xFFA78BFA);
  static const Color lightMenuText = Color(0xFF20232D);
  static const Color darkMenuText = Color(0xFFF2F2F2);
  static const Color lightMenuIcon = Color(0xFF5C6371);
  static const Color darkMenuIcon = Color(0xFFAAABB0);
  static const Color lightMessageIncomingBackground = Color(0xFFFFFFFF);
  static const Color darkMessageIncomingBackground = Color(0xFF20232B);
  static const Color lightMessageIncomingForeground = Color(0xFF20232D);
  static const Color darkMessageIncomingForeground = Color(0xF0FFFFFF);
  static const Color lightMessageIncomingBorder = Color(0xFFE8E9ED);
  static const Color darkMessageIncomingBorder = Color(0x1AFFFFFF);
  static const Color lightMessageCanvas = Color(0xFFF7F8FA);
  static const Color darkMessageCanvas = Color(0xFF17191F);
  static const Color lightMessageOutgoingBackground = Color(0xFF6D28D9);
  static const Color darkMessageOutgoingBackground = Color(0xFF5B21B6);
  static const Color lightMessageOutgoingForeground = Color(0xFFFFFFFF);
  static const Color darkMessageOutgoingForeground = Color(0xFFFFFFFF);
  static const Color lightMessageOutgoingBorder = Color(0xFF5B21B6);
  static const Color darkMessageOutgoingBorder = Color(0xFF8B5CF6);
  static const Color lightMessageSelectedBackground = Color(0xFFF0ECFC);
  static const Color darkMessageSelectedBackground = Color(0x337C3AED);
  static const Color lightMessageSelectedBorder = Color(0xFF7C3AED);
  static const Color darkMessageSelectedBorder = Color(0xFFA78BFA);
  static const Color lightMessageFailedBackground = Color(0xFFFEF2F2);
  static const Color darkMessageFailedBackground = Color(0xFF3F1D24);
  static const Color lightMessageFailedForeground = Color(0xFFB91C1C);
  static const Color darkMessageFailedForeground = Color(0xFFFCA5A5);
  static const Color lightMessageFailedBorder = Color(0xFFFCA5A5);
  static const Color darkMessageFailedBorder = Color(0xFF991B1B);
  static const Color lightMessageMetaForeground = Color(0xFF5C6371);
  static const Color darkMessageMetaForeground = Color(0xFF9AA3B3);
  static const Color lightMessageStatusPending = Color(0xFF5C6371);
  static const Color darkMessageStatusPending = Color(0xFF9AA3B3);
  static const Color lightMessageStatusSent = Color(0xFF5C6371);
  static const Color darkMessageStatusSent = Color(0xFF9AA3B3);
  static const Color lightMessageStatusDelivered = Color(0xFF5C6371);
  static const Color darkMessageStatusDelivered = Color(0x9EFFFFFF);
  static const Color lightMessageStatusRead = Color(0xFF6D28D9);
  static const Color darkMessageStatusRead = Color(0xFFC4B5FD);
  static const Color lightMessageStatusFailed = Color(0xFFDC2626);
  static const Color darkMessageStatusFailed = Color(0xFFF87171);
  static const Color lightMessageStatusOnOutgoing = Color(0xFFFFFFFF);
  static const Color darkMessageStatusOnOutgoing = Color(0xFFFFFFFF);
  static const Color lightMessageStatusReadOnOutgoing = Color(0xFFEDE9FE);
  static const Color darkMessageStatusReadOnOutgoing = Color(0xFFEDE9FE);
  static const Color lightMessageReplyBackground = Color(0xFFF7F5FF);
  static const Color darkMessageReplyBackground = Color(0x298B5CF6);
  static const Color lightMessageReplyBorder = Color(0xFF8B5CF6);
  static const Color darkMessageReplyBorder = Color(0xFFA78BFA);
  static const Color lightMessageReactionBackground = Color(0xFFF1F2F5);
  static const Color darkMessageReactionBackground = Color(0x14FFFFFF);
  static const Color lightMessageReactionSelected = Color(0xFFEDE9FE);
  static const Color darkMessageReactionSelected = Color(0x478B5CF6);
  static const Color lightMessageSheetScrim = Color(0x520C0E16);
  static const Color darkMessageSheetScrim = Color(0x99080610);
  static const Color lightError = Color(0xFFC62828);
  static const Color darkError = Color(0xFFDC2626);
  static const Color lightErrorHover = Color(0xFFBC2626);
  static const Color darkErrorHover = Color(0xFFD12424);
  static const Color lightErrorActive = Color(0xFFB22424);
  static const Color darkErrorActive = Color(0xFFC62222);
  static const Color lightErrorText = Color(0xFFC62828);
  static const Color darkErrorText = Color(0xFFF87171);
  static const Color lightFocusRing = Color(0x597047D6);
  static const Color darkFocusRing = Color(0x66A78BFA);
  static const Color lightImportant = Color(0xFFB45309);
  static const Color darkImportant = Color(0xFFD97706);
  static const Color lightInfo = Color(0xFF6D5DF6);
  static const Color darkInfo = Color(0xFF6D5DF6);
  static const Color lightInfoText = Color(0xFF4F46E5);
  static const Color darkInfoText = Color(0xFFA5B4FC);
  static const Color lightPinned = Color(0xFF7047D6);
  static const Color darkPinned = Color(0xFFA78BFA);
  static const Color lightPrimary = Color(0xFF7047D6);
  static const Color darkPrimary = Color(0xFF7047D6);
  static const Color lightPrimaryActive = Color(0xFF512CAC);
  static const Color darkPrimaryActive = Color(0xFF6641C9);
  static const Color lightPrimaryHover = Color(0xFF6138C4);
  static const Color darkPrimaryHover = Color(0xFF7D58DD);
  static const Color lightPrimaryText = Color(0xFF7047D6);
  static const Color darkPrimaryText = Color(0xFFC4B5FD);
  static const Color lightRobot = Color(0xFF64748B);
  static const Color darkRobot = Color(0xFF94A3B8);
  static const Color lightSuccess = Color(0xFF16A34A);
  static const Color darkSuccess = Color(0xFF16A34A);
  static const Color lightSuccessText = Color(0xFF15803D);
  static const Color darkSuccessText = Color(0xFF4ADE80);
  static const Color lightTextDisabled = Color(0xFFB7BDC8);
  static const Color darkTextDisabled = Color(0x47FFFFFF);
  static const Color lightTextLink = Color(0xFF7047D6);
  static const Color darkTextLink = Color(0xFFC4B5FD);
  static const Color lightTextLinkHover = Color(0xFF6138C4);
  static const Color darkTextLinkHover = Color(0xFFDDD0FE);
  static const Color lightTextPrimary = Color(0xFF20232D);
  static const Color darkTextPrimary = Color(0xF0FFFFFF);
  static const Color lightTextSecondary = Color(0xFF5C6371);
  static const Color darkTextSecondary = Color(0x9EFFFFFF);
  static const Color lightTextTertiary = Color(0xFF5F6776);
  static const Color darkTextTertiary = Color(0xFF9AA3B3);
  static const Color lightWarning = Color(0xFFB45309);
  static const Color darkWarning = Color(0xFFA16207);
  static const Color lightWarningText = Color(0xFFB45309);
  static const Color darkWarningText = Color(0xFFFBBF24);
  static const Color lightScrim = Color(0x66151220);
  static const Color darkScrim = Color(0x99080610);
  static const Color lightMediaStage = Color(0xF00B0912);
  static const Color darkMediaStage = Color(0xF00B0912);
  static const Color lightMediaOnStage = Color(0xEBFFFFFF);
  static const Color darkMediaOnStage = Color(0xEBFFFFFF);
  static const Color lightMediaStageShade = Color(0x8C0B0912);
  static const Color darkMediaStageShade = Color(0x8C0B0912);
  static const Color lightAvatarTintBlueBg = Color(0xFFDBEAFE);
  static const Color darkAvatarTintBlueBg = Color(0xFF1F3266);
  static const Color lightAvatarTintBlueFg = Color(0xFF1D4ED8);
  static const Color darkAvatarTintBlueFg = Color(0xFFBFDBFE);
  static const Color lightAvatarTintPurpleBg = Color(0xFFE9D5FF);
  static const Color darkAvatarTintPurpleBg = Color(0xFF3A2566);
  static const Color lightAvatarTintPurpleFg = Color(0xFF6D28D9);
  static const Color darkAvatarTintPurpleFg = Color(0xFFDDD6FE);
  static const Color lightAvatarTintPinkBg = Color(0xFFFBCFE8);
  static const Color darkAvatarTintPinkBg = Color(0xFF5C1F3E);
  static const Color lightAvatarTintPinkFg = Color(0xFF9D174D);
  static const Color darkAvatarTintPinkFg = Color(0xFFFBCFE8);
  static const Color lightAvatarTintGreenBg = Color(0xFFD1FAE5);
  static const Color darkAvatarTintGreenBg = Color(0xFF15433C);
  static const Color lightAvatarTintGreenFg = Color(0xFF047857);
  static const Color darkAvatarTintGreenFg = Color(0xFFA7F3D0);
  static const Color lightAvatarTintAmberBg = Color(0xFFFEF3C7);
  static const Color darkAvatarTintAmberBg = Color(0xFF58351E);
  static const Color lightAvatarTintAmberFg = Color(0xFFB45309);
  static const Color darkAvatarTintAmberFg = Color(0xFFFDE68A);
  static const Color lightAvatarTintSlateBg = Color(0xFFE5E7EB);
  static const Color darkAvatarTintSlateBg = Color(0xFF282D38);
  static const Color lightAvatarTintSlateFg = Color(0xFF374151);
  static const Color darkAvatarTintSlateFg = Color(0xFFE5E7EB);
  static const Color lightRedPacketStart = Color(0xFFF0503C);
  static const Color darkRedPacketStart = Color(0xFFF0503C);
  static const Color lightRedPacketMiddle = Color(0xFFE23B2E);
  static const Color darkRedPacketMiddle = Color(0xFFE23B2E);
  static const Color lightRedPacketEnd = Color(0xFFC8291F);
  static const Color darkRedPacketEnd = Color(0xFFC8291F);
  static const Color lightRedPacketGold = Color(0xFFFFE9B8);
  static const Color darkRedPacketGold = Color(0xFFFFE9B8);
  static const Color lightRedPacketGoldDeep = Color(0xFFF6C453);
  static const Color darkRedPacketGoldDeep = Color(0xFFF6C453);
  static const Color lightRedPacketOnSurface = Color(0xFFFFF5E6);
  static const Color darkRedPacketOnSurface = Color(0xFFFFF5E6);
  static const Color lightRedPacketFadedInk = Color(0xFF5C140E);
  static const Color darkRedPacketFadedInk = Color(0xFFFBE3DE);
  static const Color lightRedPacketFadedMixTarget = Color(0xFFFFFFFF);
  static const Color darkRedPacketFadedMixTarget = Color(0xFF2A1513);
  static const Color lightRedPacketAccent = Color(0xFFC8291F);
  static const Color darkRedPacketAccent = Color(0xFFFF7B6B);
  static const Color lightRedPacketEndHover = Color(0xFFB4251C);
  static const Color darkRedPacketEndHover = Color(0xFFB4251C);
  static const Color lightRedPacketEndActive = Color(0xFFA02119);
  static const Color darkRedPacketEndActive = Color(0xFFA02119);
  static const Color lightChartSeries1 = Color(0xFF2A78D6);
  static const Color darkChartSeries1 = Color(0xFF3987E5);
  static const Color lightChartSeries2 = Color(0xFFEB6834);
  static const Color darkChartSeries2 = Color(0xFFD95926);
  static const Color lightChartSeries3 = Color(0xFF1BAF7A);
  static const Color darkChartSeries3 = Color(0xFF199E70);
  static const Color lightChartSeries4 = Color(0xFFEDA100);
  static const Color darkChartSeries4 = Color(0xFFC98500);
  static const Color lightChartSeries5 = Color(0xFFE87BA4);
  static const Color darkChartSeries5 = Color(0xFFD55181);
  static const Color lightChartSeries6 = Color(0xFF6250D6);
  static const Color darkChartSeries6 = Color(0xFF9085E9);
  static const Color lightCallStage = Color(0xFF17151D);
  static const Color darkCallStage = Color(0xFF17151D);
  static const Color lightCallStageTint = Color(0xFF2B2340);
  static const Color darkCallStageTint = Color(0xFF2B2340);
  static const Color lightCallOnStage = Color(0xFFFFFFFF);
  static const Color darkCallOnStage = Color(0xFFFFFFFF);
  static const Color lightCallOnStageSecondary = Color(0xB8FFFFFF);
  static const Color darkCallOnStageSecondary = Color(0xB8FFFFFF);
  static const Color lightCallControl = Color(0x24FFFFFF);
  static const Color darkCallControl = Color(0x24FFFFFF);
  static const Color lightCallControlHover = Color(0x38FFFFFF);
  static const Color darkCallControlHover = Color(0x38FFFFFF);
  static const Color lightCallControlActive = Color(0xFFFFFFFF);
  static const Color darkCallControlActive = Color(0xFFFFFFFF);
  static const Color lightCallOnControlActive = Color(0xFF17131C);
  static const Color darkCallOnControlActive = Color(0xFF17131C);
  static const Color lightCallHangup = Color(0xFFDC2626);
  static const Color darkCallHangup = Color(0xFFDC2626);
  static const Color lightCallHangupPressed = Color(0xFFB91C1C);
  static const Color darkCallHangupPressed = Color(0xFFB91C1C);
  static const Color lightCallAccept = Color(0xFF16A34A);
  static const Color darkCallAccept = Color(0xFF16A34A);
  static const Color lightCallAcceptPressed = Color(0xFF15803D);
  static const Color darkCallAcceptPressed = Color(0xFF15803D);
  static const Color lightCallSpeaking = Color(0xFF34D17F);
  static const Color darkCallSpeaking = Color(0xFF34D17F);
  static const Color lightCallTile = Color(0x0FFFFFFF);
  static const Color darkCallTile = Color(0x0FFFFFFF);
  static const Color lightCallChip = Color(0x6B000000);
  static const Color darkCallChip = Color(0x6B000000);
  static const Color lightCallPopover = Color(0xFF22232B);
  static const Color darkCallPopover = Color(0xFF22232B);
  static const Color lightCallErrorText = Color(0xFFF87171);
  static const Color darkCallErrorText = Color(0xFFF87171);
  static const Color lightTileGreenBackground = Color(0xFFDCF5ED);
  static const Color darkTileGreenBackground = Color(0xFF173D3A);
  static const Color lightTileGreenForeground = Color(0xFF137A65);
  static const Color darkTileGreenForeground = Color(0xFF86DEC6);
  static const Color lightTileBlueBackground = Color(0xFFE7EFFF);
  static const Color darkTileBlueBackground = Color(0xFF25385A);
  static const Color lightTileBlueForeground = Color(0xFF2359BF);
  static const Color darkTileBlueForeground = Color(0xFFA6C6FF);
  static const Color lightTileAmberBackground = Color(0xFFFFEFD8);
  static const Color darkTileAmberBackground = Color(0xFF412C2A);
  static const Color lightTileAmberForeground = Color(0xFFA3510C);
  static const Color darkTileAmberForeground = Color(0xFFFFBCA0);
  static const Color lightTileOrangeBackground = Color(0xFFFFF0DE);
  static const Color darkTileOrangeBackground = Color(0xFF412C2A);
  static const Color lightTileOrangeForeground = Color(0xFFB7521C);
  static const Color darkTileOrangeForeground = Color(0xFFFFBCA0);
  static const Color lightTileRedBackground = Color(0xFFFFE8EA);
  static const Color darkTileRedBackground = Color(0xFF412C2A);
  static const Color lightTileRedForeground = Color(0xFFC63550);
  static const Color darkTileRedForeground = Color(0xFFFFBCA0);
  static const Color lightTileVioletBackground = Color(0xFFF1EDFF);
  static const Color darkTileVioletBackground = Color(0xFF3E335C);
  static const Color lightTileVioletForeground = Color(0xFF6750C5);
  static const Color darkTileVioletForeground = Color(0xFFC2B6FD);
}

/// Opacity tokens (disabled / muted / tint overlays).
abstract final class FlareOpacity {
  static const double disabled = 0.5;
  static const double muted = 0.7;
  static const double tintWeak = 0.1;
  static const double tintStrong = 0.24;
  static const double dim = 0.4;
  static const double sendDisabled = 0.38;
  static const double menu = 0.25;
  static const double toolPanel = 0.3;
  static const double tray = 0.58;
  static const double voice = 0.38;
  static const double voiceHint = 0.12;
  static const double peer = 0.58;
  static const double push = 0.38;
  static const double back = 0.52;
  static const double thread = 0.48;
  static const double sent = 0.32;
  static const double inspector = 0.34;
  static const double form = 0.48;
  static const double search = 0.48;
}

/// Elevation tokens as [BoxShadow] lists; pick by [Brightness] with [FlareShadows.of].
class FlareShadows {
  const FlareShadows({required this.card, required this.lg, required this.md, required this.none, required this.sm, required this.xl});
  final List<BoxShadow> card;
  final List<BoxShadow> lg;
  final List<BoxShadow> md;
  final List<BoxShadow> none;
  final List<BoxShadow> sm;
  final List<BoxShadow> xl;
  static const FlareShadows light = FlareShadows(
    card: [BoxShadow(color: Color(0x0F141926), offset: Offset(0, 2), blurRadius: 8, spreadRadius: 0)],
    lg: [BoxShadow(color: Color(0x1F141926), offset: Offset(0, 12), blurRadius: 32, spreadRadius: 0)],
    md: [BoxShadow(color: Color(0x1A141926), offset: Offset(0, 4), blurRadius: 16, spreadRadius: 0)],
    none: [],
    sm: [BoxShadow(color: Color(0x0D151220), offset: Offset(0, 1), blurRadius: 2, spreadRadius: 0), BoxShadow(color: Color(0x0A151220), offset: Offset(0, 1), blurRadius: 1, spreadRadius: 0)],
    xl: [BoxShadow(color: Color(0x29141926), offset: Offset(0, 20), blurRadius: 56, spreadRadius: 0)],
  );
  static const FlareShadows dark = FlareShadows(
    card: [BoxShadow(color: Color(0x52000000), offset: Offset(0, 8), blurRadius: 28, spreadRadius: 0)],
    lg: [BoxShadow(color: Color(0x52000000), offset: Offset(0, 8), blurRadius: 28, spreadRadius: 0)],
    md: [BoxShadow(color: Color(0x52000000), offset: Offset(0, 8), blurRadius: 28, spreadRadius: 0)],
    none: [],
    sm: [BoxShadow(color: Color(0x6B000000), offset: Offset(0, 1), blurRadius: 2, spreadRadius: 0), BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1), blurRadius: 1, spreadRadius: 0)],
    xl: [BoxShadow(color: Color(0x52000000), offset: Offset(0, 8), blurRadius: 28, spreadRadius: 0)],
  );
  static FlareShadows of(Brightness brightness) => brightness == Brightness.dark ? dark : light;
}

/// Motion tokens: durations and curves shared with the web transitions.
abstract final class FlareMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Curve fastCurve = Cubic(0.22, 1, 0.36, 1);
  static const Duration normal = Duration(milliseconds: 200);
  static const Curve normalCurve = Cubic(0.22, 1, 0.36, 1);
  static const Duration slow = Duration(milliseconds: 260);
  static const Curve slowCurve = Cubic(0.22, 1, 0.36, 1);
  static const Duration spring = Duration(milliseconds: 360);
  static const Curve springCurve = Cubic(0.34, 1.4, 0.5, 1);
  static const Duration refreshLoop = Duration(milliseconds: 1200);
  static const Curve refreshLoopCurve = Cubic(0, 0, 1, 1);
  static const Duration launcher = Duration(milliseconds: 140);
  static const Curve launcherCurve = Cubic(0.2, 0.7, 0.2, 1);
}
