import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_settings_list.dart';
import 'icon_control.dart';

/// The 我 page: the identity row, the services, then grouped entry rows.
/// Spec: Profile/ProfilePanel (`FlareProfilePanel`).
///
/// The identity row sits on the page, not on a card: the avatar
/// ([FlareSizes.componentMeIdentityAvatarSize]), name, Flare ID and signature
/// are one control named [FlareStrings.profilePanelEditProfile] that opens the
/// editor ([onEdit]); the QR control after it is a separate touch target named
/// [FlareStrings.myQrCode] ([onQr]). Each is present only with its callback.
/// [services] come from [flareMePage]: one is a row with its own name, two or
/// more a 常用服务 heading with the 全部服务 › link ([onAllServices]) over at
/// most three tiles, stacked as rows at accessibility text sizes.
/// How a [FlareProfilePanel] sits in its host (Vue `layout`).
enum FlareProfilePanelLayout {
  /// Sized to its content, inside a scrolling page.
  page,

  /// A desktop sidebar: the identity card stays at the top and the groups
  /// scroll in the height left under it. Needs a bounded height.
  sidebar,
}

class FlareProfilePanel extends StatelessWidget {
  const FlareProfilePanel({
    super.key,
    required this.user,
    this.entries,
    this.sections,
    this.signaturePlaceholder,
    this.identityActionLabel,
    this.onEdit,
    this.onQr,
    this.onEntry,
    this.onToggle,
    this.services,
    this.onAllServices,
    this.identity,
    this.layout = FlareProfilePanelLayout.page,
  });

  final FlareUserProfile user;

  final FlareProfilePanelLayout layout;

  /// Flat entry list — used only when [sections] is null. Null shows the
  /// default entries ([entriesFor]) labelled from the ambient [FlareStrings].
  final List<FlareSettingsItem>? entries;

  /// Grouped rows (iOS-style cards). Overrides [entries] when provided.
  final List<FlareSettingsSection>? sections;

  /// Placeholder shown in the header when the user has no signature yet.
  final String? signaturePlaceholder;
  final String? identityActionLabel;

  /// Opens the profile editor from the identity row.
  final VoidCallback? onEdit;

  /// Opens the user's QR code — a control beside the identity row, not in it.
  final VoidCallback? onQr;
  final ValueChanged<FlareSettingsItem>? onEntry;

  /// Toggle-row callback — without this a `FlareSettingKind.toggle` entry can't
  /// report back, so hosts that pass toggles must supply it.
  final void Function(FlareSettingsItem item, bool value)? onToggle;

  /// The services between the identity row and [sections]; a tile or row
  /// reports through [onEntry]. Null leaves the section out.
  final FlareMeServices? services;

  /// Opens the 全部服务 page from the services heading.
  final VoidCallback? onAllServices;

  /// Drawn instead of the identity row: a loading skeleton or a load error
  /// while the profile is unknown, so the entries below stay reachable.
  final Widget? identity;

  /// The default entries — favorites, moments and settings — labelled from
  /// [strings] (`favorites`, `moments`, `settings`), so a host changes their
  /// copy through [FlareStringsScope]. Mirrors iOS
  /// `ProfilePanelView.entries(for:)`.
  static List<FlareSettingsItem> entriesFor(FlareStrings strings) => [
    FlareSettingsItem(key: 'favorites', label: strings.favorites, icon: 'star'),
    FlareSettingsItem(key: 'moments', label: strings.moments, icon: 'moments'),
    FlareSettingsItem(
      key: 'settings',
      label: strings.settings,
      icon: 'settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final sidebar = layout == FlareProfilePanelLayout.sidebar;
    // Normalize to grouped sections so the body has one render path.
    final groups =
        sections ??
        [FlareSettingsSection(items: entries ?? entriesFor(strings))];
    final card = _cardDecoration(colors);
    final inset = sidebar ? FlareSizes.spacingSm : FlareSizes.spacingMd;
    // The QR control follows the identity control: each is reached and named
    // on its own, and neither sits on a card.
    final identity =
        this.identity ??
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(inset, inset, inset, 0),
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                Expanded(child: _identity(colors, strings, sidebar)),
                if (onQr != null)
                  FlareIconControl(
                    label: strings.myQrCode,
                    onTap: onQr,
                    child: FlareIcon(
                      'qr',
                      color: colors.textSecondary,
                      size: FlareSizes.iconSizeMd,
                    ),
                  ),
              ],
            ),
          ),
        );
    Widget group(List<FlareSettingsItem> items) => Container(
      margin: EdgeInsets.symmetric(horizontal: inset),
      // The sidebar's lists are rows on the rail, with no card.
      decoration: sidebar ? null : card,
      clipBehavior: sidebar ? Clip.none : Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0 && sidebar)
              const SizedBox(height: 2)
            else if (i > 0)
              Divider(
                height: 1,
                indent: FlareSizes.spacingMd,
                color: colors.borderSecondary,
              ),
            // Shared with FlareSettingsList: renders kind + detail.
            FlareSettingsRow(
              item: items[i],
              onSelect: onEntry,
              onToggle: onToggle,
              compact: sidebar,
            ),
          ],
        ],
      ),
    );
    Widget title(String text, {Widget? trailing}) => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        inset + FlareSizes.spacingSm,
        0,
        FlareSizes.spacingMd + FlareSizes.spacingSm,
        sidebar ? FlareSizes.spacingXs : FlareSizes.spacingSm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeSm,
                fontWeight: FontWeight.w500,
                height: FlareSizes.lineHeightNormal,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
    // Vue `.flare-profile__section`: 16 between blocks (12 in the sidebar); a
    // title sits 8 inside the cards' inset.
    final gap = SizedBox(
      height: sidebar ? FlareSizes.spacingMd : FlareSizes.spacingLg,
    );
    final services = this.services;
    final cards = [
      if (services != null) ...[
        gap,
        if (services.heading)
          title(
            FlareAppStrings.of(context).meServicesHeading,
            trailing: services.all && onAllServices != null
                ? FlareButton(
                    appearance: FlareButtonAppearance.text,
                    variant: FlareButtonVariant.text,
                    size: FlareControlSize.sm,
                    maintainTouchTarget: true,
                    onPressed: onAllServices,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(FlareAppStrings.of(context).meAllServices),
                        FlareIcon(
                          'chevron-right',
                          size: FlareSizes.iconSizeSm,
                          color: colors.textTertiary,
                        ),
                      ],
                    ),
                  )
                : null,
          ),
        if (services.heading && !_largeText(context))
          Container(
            margin: EdgeInsets.symmetric(horizontal: inset),
            decoration: sidebar ? null : card,
            clipBehavior: sidebar ? Clip.none : Clip.antiAlias,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in services.items)
                  Expanded(child: _serviceTile(colors, item)),
                // Fewer than three keep the tiles' width.
                for (var i = services.items.length; i < 3; i++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          )
        else
          group(services.items),
      ],
      for (final section in groups) ...[
        gap,
        if (section.title != null) title(section.title!),
        group(section.items),
      ],
    ];
    if (layout == FlareProfilePanelLayout.sidebar) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          identity,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: FlareSizes.spacingMd),
              children: cards,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [identity, ...cards],
    );
  }

  /// The identity row: avatar, name, signature and Flare ID in the text
  /// colours of the content around it. With [onEdit] it is one control named
  /// for what it does, with a trailing chevron.
  Widget _identity(FlareColors colors, FlareStrings strings, bool sidebar) {
    final hasSignature = user.signature != null && user.signature!.isNotEmpty;
    final placeholder = signaturePlaceholder ?? '';
    final flareId = user.flareId ?? '';
    final row = Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingMd),
      child: Row(
        children: [
          FlareAvatar(
            userId: user.id,
            displayName: user.name,
            avatarUrl: user.avatarUrl,
            size: FlareSizes.componentMeIdentityAvatarSize,
          ),
          const SizedBox(width: FlareSizes.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  user.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: sidebar
                        ? FlareSizes.fontSizeLg
                        : FlareSizes.fontSize3xl,
                    fontWeight: FontWeight.w600,
                    height: FlareSizes.lineHeightSnug,
                  ),
                ),
                if (flareId.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: FlareSizes.spacing3xs),
                    child: Text(
                      'Flare ID: $flareId',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: FlareSizes.fontSizeSm,
                      ),
                    ),
                  ),
                if (hasSignature || placeholder.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: FlareSizes.spacing2xs),
                    child: Text(
                      hasSignature ? user.signature! : placeholder,
                      maxLines: sidebar ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasSignature
                            ? colors.textSecondary
                            : colors.textTertiary,
                        fontSize: sidebar
                            ? FlareSizes.fontSizeSm
                            : FlareSizes.fontSizeMd,
                        height: FlareSizes.lineHeightNormal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (onEdit != null) ...[
            const SizedBox(width: FlareSizes.spacingXs),
            Icon(
              Icons.chevron_right,
              color: colors.textTertiary,
              size: FlareSizes.iconSizeSm,
            ),
          ],
        ],
      ),
    );
    if (onEdit == null) return row;
    return Semantics(
      container: true,
      button: true,
      label: identityActionLabel ?? strings.profilePanelEditProfile(user.name),
      onTap: onEdit,
      excludeSemantics: true,
      child: InkWell(onTap: onEdit, excludeFromSemantics: true, child: row),
    );
  }

  /// At accessibility text sizes the service tiles stack as rows.
  static bool _largeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeMd) >=
      2 * FlareSizes.fontSizeMd;

  /// One of the services side by side: the service's own icon over its name,
  /// one control named by it (and its tag, when it needs an update).
  Widget _serviceTile(FlareColors colors, FlareSettingsItem item) {
    final tag = item.tag;
    return Semantics(
      container: true,
      button: true,
      label: tag == null ? item.label : '${item.label}, $tag',
      onTap: onEntry == null ? null : () => onEntry!(item),
      excludeSemantics: true,
      child: InkWell(
        onTap: onEntry == null ? null : () => onEntry!(item),
        excludeFromSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingXs,
              vertical: FlareSizes.spacingMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FlareIcon(
                  item.icon ?? 'plugin',
                  color: colors.textPrimary,
                  size: FlareSizes.iconSizeLg,
                ),
                const SizedBox(height: FlareSizes.spacingXs),
                Text(
                  item.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: FlareSizes.fontSizeSm,
                    height: FlareSizes.lineHeightNormal,
                  ),
                ),
                if (tag != null)
                  Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: FlareSizes.fontSizeXs,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The quiet surface shared by the entry groups (Vue
  /// `.flare-profile__hdr` / `__list`): one hairline edge, no shadow.
  static BoxDecoration _cardDecoration(FlareColors colors) {
    return BoxDecoration(
      color: colors.bgElevated,
      borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
      border: Border.all(color: colors.borderSecondary),
    );
  }
}
