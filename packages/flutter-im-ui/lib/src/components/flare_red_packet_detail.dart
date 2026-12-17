import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../models/plugin_view.dart' show flarePluginNowMs;
import '../models/red_packet.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_avatar.dart';
import 'flare_icon.dart';
import 'red_packet_summary.dart';
import 'flare_icon_button.dart';

/// Red packet details — the body of an ordinary page, not an overlay: the host
/// pushes it onto its navigation stack inside a `FlareScreen`, which owns the
/// scrolling. Spec: Message/RedPacketDetail (`FlareRedPacketDetail`); red
/// packet v5 §2.
///
/// The envelope owner sees the sent total and settlement, a paid recipient
/// sees their share and the account link. The list contains only server
/// supplied claims, formatted from integer minor units.
class FlareRedPacketDetail extends StatelessWidget {
  const FlareRedPacketDetail({
    super.key,
    required this.senderName,
    this.senderAvatar,
    required this.details,
    this.designatedName,
    this.claims = const [],
    this.title,
    this.nowMs,
    this.onBack,
    this.onDeposited,
  });

  final String senderName;
  final String? senderAvatar;

  /// The plugin's details result for this viewer.
  final FlareRedPacketDetailsView details;

  /// Exclusive packets: the designated member's name, for "仅 某某 可领取".
  final String? designatedName;

  /// Claim rows, names and avatars from the host's directory; drawn only when
  /// the server lists them.
  final List<FlareRedPacketClaim> claims;

  /// Title of the navigation bar drawn when [onBack] is set; defaults to the strings
  /// table's `packetDetailTitle`.
  final String? title;

  /// The clock times are read against; null reads `flarePluginNowMs`.
  final int? nowMs;

  /// With it the page draws its own neutral title bar — back key and [title] —
  /// and the host hides its own navigation bar.
  final VoidCallback? onBack;

  /// With it the "已存入钱包 ›" line under the viewer's amount opens the
  /// wallet; without it the line is plain text.
  final VoidCallback? onDeposited;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final now = nowMs ?? flarePluginNowMs();
    final view = flareRedPacketDetailPresentation(
      details,
      strings: strings,
      nowMs: now,
      designatedName: details.viewerRole == FlareRedPacketViewerRole.ineligible
          ? null
          : designatedName,
    );
    final owner = details.viewerRole == FlareRedPacketViewerRole.sender;
    final paid = details.viewerRole == FlareRedPacketViewerRole.claimer;
    final kind = switch (details.kind) {
      FlareRedPacketKind.lucky => strings.packetKindLucky,
      FlareRedPacketKind.normal => strings.packetKindNormal,
      FlareRedPacketKind.exclusive => strings.packetKindExclusive,
    };
    final heading = (owner ? strings.packetIssuer : strings.packetIssued)
        .replaceAll('{kind}', kind)
        .replaceAll('{name}', senderName);
    final amount = owner
        ? _money(details.totalMinor)
        : paid
        ? view.amount
        : null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.region,
      label: heading,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onBack != null)
            flarePhoneControls(context)
                ? FlareHeaderIconScope(child: _bar(colors, strings))
                : _bar(colors, strings),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: FlareSizes.detailPaneMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(
                    colors,
                    strings,
                    heading,
                    owner,
                    amount,
                    view.headline,
                  ),
                  if (owner || paid) ...[
                    _summary(strings, owner, now),
                    if (view.claims && claims.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: FlareSizes.spacingMd,
                        ),
                        child: Text(
                          strings.packetClaimDetails,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeMd,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      Semantics(
                        key: claimsKey,
                        label: strings.packetClaims,
                        explicitChildNodes: true,
                        child: Container(
                          decoration: BoxDecoration(
                            color: colors.bgPrimary,
                            borderRadius: BorderRadius.circular(
                              FlareSizes.radiusCard,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final claim in claims)
                                _row(colors, strings, claim, now),
                            ],
                          ),
                        ),
                      ),
                    ] else if (owner && details.claimedCount == 0)
                      Padding(
                        padding: const EdgeInsets.all(FlareSizes.spacingLg),
                        child: Text(
                          strings.packetNoClaims,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (owner && _returned != null)
                      Padding(
                        padding: const EdgeInsets.all(FlareSizes.spacingLg),
                        child: Text(
                          strings.packetReturnNote,
                          key: noteKey,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.successText),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _money(String? value) =>
      flareRedPacketMoney(value, details.currencyExponent, details.currency);

  String? get _returned {
    if (details.status != FlareRedPacketStatus.refunded &&
        details.status != FlareRedPacketStatus.expired)
      return null;
    return (details.refundedMinor ?? '').replaceAll('0', '').isEmpty
        ? null
        : _money(details.refundedMinor);
  }

  Widget _summary(FlareStrings strings, bool owner, int now) {
    final shares = strings.packetShares.replaceAll(
      '{count}',
      '${details.shareCount}',
    );
    return flareRedPacketSummary([
      if (designatedName case final recipient?)
        (strings.packetRecipient, recipient),
      (strings.packetStateClaimed, '${details.claimedCount} / $shares'),
      if (_money(owner ? details.claimedMinor : details.totalMinor)
          case final value?)
        (owner ? strings.packetPaid : strings.packetPool, value),
      if (owner &&
          details.status == FlareRedPacketStatus.open &&
          details.expiresAtMs > 0)
        (
          strings.packetDeadline,
          flareRedPacketTime(details.expiresAtMs, now, strings),
        ),
      if (owner && details.status == FlareRedPacketStatus.closing)
        (strings.packetClosing, _money(details.remainingMinor) ?? '—'),
      if (owner && _returned != null) (strings.packetReturned, _returned!),
    ], key: summaryKey);
  }

  Widget _header(
    FlareColors colors,
    FlareStrings strings,
    String heading,
    bool owner,
    String? amount,
    String? headline,
  ) {
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingXl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: owner
                ? FlareIcon(
                    'red-packet',
                    size: FlareSizes.componentMessageAvatarSize,
                    color: colors.redPacketEnd,
                  )
                : FlareAvatar(
                    userId: senderName,
                    displayName: senderName,
                    avatarUrl: senderAvatar,
                    size: FlareSizes.touchTarget,
                  ),
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          Semantics(
            header: true,
            child: Text(
              heading,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: FlareSizes.fontSize2xl,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: FlareSizes.spacingSm),
          Text(
            details.greeting,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeLg,
            ),
          ),
          if (headline != null) ...[
            const SizedBox(height: FlareSizes.spacingMd),
            Semantics(
              liveRegion: true,
              child: Text(
                headline,
                key: headlineKey,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.fontSizeXl,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (amount != null) ...[
            const SizedBox(height: FlareSizes.spacingMd),
            Text(
              amount,
              key: amountKey,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.redPacketAccent,
                fontSize: FlareSizes.componentRedPacketDetailAmountFontSize,
                height: FlareSizes.lineHeightTight,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: FlareSizes.spacingSm),
            Text(
              owner ? strings.packetSent : strings.packetPaidIn,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeMd,
              ),
            ),
            if (!owner && onDeposited != null) _deposited(colors, strings),
          ],
        ],
      ),
    );
  }

  /// The viewer's own amount (tests).
  static const Key amountKey = ValueKey('flare-red-packet-detail-amount');

  /// The headline (tests).
  static const Key headlineKey = ValueKey('flare-red-packet-detail-headline');

  /// The summary line (tests).
  static const Key summaryKey = ValueKey('flare-red-packet-detail-summary');

  /// The claim list (tests).
  static const Key claimsKey = ValueKey('flare-red-packet-detail-claims');

  /// The refund note (tests).
  static const Key noteKey = ValueKey('flare-red-packet-detail-note');

  /// The viewer's amount went to the wallet: "已存入钱包", and with
  /// [onDeposited] a chevron and a 48 touch target that opens it.
  Widget _deposited(FlareColors colors, FlareStrings strings) {
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: FlareIcon(
            'success',
            size: FlareSizes.iconSizeSm,
            color: colors.successText,
          ),
        ),
        const SizedBox(width: FlareSizes.spacingXs),
        Flexible(
          child: Text(
            strings.packetViewFunds,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.successText,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
        ),
        if (onDeposited != null)
          ExcludeSemantics(
            child: FlareIcon(
              'chevron-right',
              size: FlareSizes.iconSizeSm,
              color: colors.successText,
            ),
          ),
      ],
    );
    if (onDeposited == null) return line;
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: depositedKey,
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
          onTap: onDeposited,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: FlareSizes.touchTarget,
              minWidth: FlareSizes.touchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingSm,
              ),
              child: line,
            ),
          ),
        ),
      ),
    );
  }

  /// The "已存入钱包 ›" key (tests).
  static const Key depositedKey = ValueKey('flare-red-packet-detail-deposited');

  /// The page's own neutral title bar follows the current theme and safe area.
  Widget _bar(FlareColors colors, FlareStrings strings) => ColoredBox(
    color: colors.bgPrimary,
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: FlareSizes.headerHeight,
        child: Row(
          children: [
            SizedBox(
              width: FlareSizes.touchTarget,
              child: Center(
                child: FlareIconButton(
                  icon: 'back',
                  semanticLabel: strings.back,
                  tintColor: colors.textPrimary,
                  backgroundColor: Colors.transparent,
                  onPressed: onBack,
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title ?? strings.packetDetailTitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: FlareSizes.fontSize2xl,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: FlareSizes.touchTarget),
          ],
        ),
      ),
    ),
  );

  Widget _row(
    FlareColors colors,
    FlareStrings strings,
    FlareRedPacketClaim c,
    int now,
  ) {
    final amount =
        flareRedPacketMoney(
          c.amountMinor,
          details.currencyExponent,
          details.currency,
        ) ??
        '';
    final time = flareRedPacketTime(c.claimedAtMs, now, strings);
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(
          minHeight: FlareSizes.componentRedPacketClaimRowHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingLg,
          vertical: FlareSizes.spacingSm,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.borderSecondary)),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: FlareAvatar(
                userId: c.id,
                displayName: c.name,
                avatarUrl: c.avatar,
                size: FlareSizes.componentMessageAvatarSize,
              ),
            ),
            const SizedBox(width: FlareSizes.spacingMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSizeXl,
                    ),
                  ),
                  const SizedBox(height: FlareSizes.spacing3xs),
                  Text(
                    time,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: FlareSizes.spacingMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    amount,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSize2xl,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (c.best) ...[
                    const SizedBox(height: FlareSizes.spacing3xs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          // The star is as tall as its 12 label.
                          child: FlareIcon.themed(
                            'star',
                            size: FlareSizes.fontSizeSm,
                            color: colors.warningText,
                          ),
                        ),
                        const SizedBox(width: FlareSizes.spacing3xs),
                        Text(
                          strings.packetBestLuck,
                          style: TextStyle(
                            color: colors.warningText,
                            fontSize: FlareSizes.fontSizeSm,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
