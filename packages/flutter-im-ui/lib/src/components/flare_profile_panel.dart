import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_quick_tiles.dart';
import 'flare_section_title.dart';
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
/// most four tiles, stacked as rows at accessibility text sizes.
/// How a [FlareProfilePanel] sits in its host (Vue `layout`).
enum FlareProfilePanelLayout {
  /// Sized to its content, inside a scrolling page.
  page,

  /// A desktop sidebar: the identity (name, Flare ID, QR; no avatar) stays at
  /// the top and the groups scroll in the height left under it. Needs a
  /// bounded height.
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
    this.onManageServices,
    this.identity,
    this.layout = FlareProfilePanelLayout.page,
  });

  final FlareUserProfile user;

  final FlareProfilePanelLayout layout;

  /// Flat entry list — used only when [sections] is null. Null shows the
  /// default entries ([entriesFor]) labelled from the ambient [FlareStrings].
  final List<FlareSettingsItem>? entries;

  /// Grouped rows, each group after a band. Overrides [entries] when provided.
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

  /// Opens management beside the single service or when all are hidden.
  final VoidCallback? onManageServices;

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
    // The QR control follows the identity control: each is reached and named
    // on its own.
    final identity =
        this.identity ??
        Material(
          type: MaterialType.transparency,
          child: Row(
            children: [
              Expanded(child: _identity(colors, strings, sidebar)),
              if (onQr != null)
                FlareIconControl(
                  label: strings.myQrCode,
                  onTap: onQr,
                  // A header-style key: 44 on a phone, 38 × 36 in the sidebar.
                  minWidth: sidebar
                      ? FlareSizes.componentIconButtonSideMd
                      : FlareSizes.touchTargetMin,
                  minHeight: sidebar
                      ? FlareSizes.controlHeightMd
                      : FlareSizes.touchTargetMin,
                  child: FlareIcon(
                    'qr',
                    color: colors.textPrimary,
                    size: FlareSizes.iconSizeMd,
                  ),
                ),
              const SizedBox(width: FlareSizes.spacingXs),
            ],
          ),
        );
    Widget group(List<FlareSettingsItem> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Shared with FlareSettingsList: renders kind + detail.
        for (final item in items)
          FlareSettingsRow(item: item, onSelect: onEntry, onToggle: onToggle),
      ],
    );
    // Every block after the identity is set off by a band (M6).
    const band = [FlareSectionBand(), SizedBox(height: FlareSizes.spacingXs)];
    final services = this.services;
    final app = FlareAppStrings.of(context);
    final blocks = [
      if (services != null) ...[
        ...band,
        if (services.heading) ...[
          FlareSectionTitle(
            app.meServicesHeading,
            trailing: services.all && onAllServices != null
                ? _allServicesLink(context, colors)
                : null,
          ),
          if (_largeText(context))
            group(services.items)
          else
            FlareQuickTiles(items: services.items, onSelect: onEntry),
        ] else if (services.all || services.catalog.isEmpty)
          FlareSettingsRow(
            item: FlareSettingsItem(
              key: 'services',
              label: services.all
                  ? app.meAllServices
                  : app.meManageHiddenServices,
              icon: 'plugin',
            ),
            onSelect: (_) =>
                (services.all ? onAllServices : onManageServices)?.call(),
          )
        else
          Row(
            children: [
              Expanded(child: group(services.catalog)),
              if (onManageServices != null)
                FlareIconControl(
                  label: app.meManageServices,
                  onTap: onManageServices,
                  child: FlareIcon('more', color: colors.textPrimary),
                ),
            ],
          ),
      ],
      for (final section in groups) ...[
        ...band,
        if (section.title != null) FlareSectionTitle(section.title!),
        group(section.items),
      ],
    ];
    final panel = ColoredBox(
      color: colors.bgPrimary,
      child: sidebar
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                identity,
                Expanded(
                  child: ListView(padding: EdgeInsets.zero, children: blocks),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [identity, ...blocks],
            ),
    );
    return panel;
  }

  /// 全部服务 ›: a primary-colour link at the end of the services heading.
  Widget _allServicesLink(BuildContext context, FlareColors colors) =>
      FlareButton(
        appearance: FlareButtonAppearance.text,
        variant: FlareButtonVariant.text,
        size: FlareControlSize.sm,
        maintainTouchTarget: true,
        onPressed: onAllServices,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              FlareAppStrings.of(context).meAllServices,
              style: TextStyle(
                color: colors.primaryText,
                fontSize: FlareSizes.fontSizeLg,
                fontWeight: FontWeight.w400,
              ),
            ),
            FlareIcon(
              'chevron-right',
              size: FlareSizes.iconSizeXs,
              color: colors.primaryText,
            ),
          ],
        ),
      );

  /// The identity row: avatar, name, Flare ID and signature in the text
  /// colours of the content around it; the sidebar (M14) leaves out the
  /// avatar and the signature. With [onEdit] it is one control named for what
  /// it does.
  Widget _identity(FlareColors colors, FlareStrings strings, bool sidebar) {
    final hasSignature = user.signature != null && user.signature!.isNotEmpty;
    final placeholder = signaturePlaceholder ?? '';
    final flareId = user.flareId ?? '';
    final row = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        flarePageInset,
        sidebar ? FlareSizes.spacingSm : FlareSizes.spacingLg,
        FlareSizes.spacingSm,
        sidebar ? FlareSizes.spacingMd : FlareSizes.spacingXl,
      ),
      child: Row(
        children: [
          if (!sidebar) ...[
            FlareAvatar(
              userId: user.id,
              displayName: user.name,
              avatarUrl: user.avatarUrl,
              localPath: user.avatarLocalPath,
              size: FlareSizes.componentMeIdentityAvatarSize,
            ),
            const SizedBox(width: FlareSizes.spacing2md),
          ],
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
                        ? FlareTextRoles.subPageTitleMobile.fontSize
                        : FlareSizes.fontSize5xl,
                    fontWeight: FontWeight.w700,
                    height: FlareSizes.lineHeightSnug,
                  ),
                ),
                if (flareId.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: FlareSizes.spacing3xs),
                    child: Text(
                      'Flare ID · $flareId',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: sidebar
                            ? FlareSizes.fontSizeMd
                            : FlareSizes.fontSizeLg,
                      ),
                    ),
                  ),
                if (!sidebar && (hasSignature || placeholder.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(top: FlareSizes.spacing2xs),
                    child: Text(
                      hasSignature ? user.signature! : placeholder,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasSignature
                            ? colors.textSecondary
                            : colors.textTertiary,
                        fontSize: FlareSizes.fontSizeMd,
                        height: FlareSizes.lineHeightNormal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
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
}
