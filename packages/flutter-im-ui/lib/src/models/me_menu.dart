import 'package:flutter/foundation.dart';

import '../components/flare_icon.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import 'directory_data.dart';

/// What a 我 page menu item is: a built-in destination or a plugin page entry.
enum FlareMeMenuItemKind { builtin, plugin }

/// One item of the IM SDK's `features.meMenu`, as the kit reads it.
@immutable
class FlareMeMenuItem {
  const FlareMeMenuItem({
    required this.kind,
    required this.id,
    this.icon,
    this.title,
    this.order = 0,
    this.upgrade,
  });

  /// Reads one SDK item; null for a kind the kit does not know.
  static FlareMeMenuItem? fromJson(Map<String, Object?> json) {
    final kind = switch (json['kind']) {
      'builtin' => FlareMeMenuItemKind.builtin,
      'plugin' => FlareMeMenuItemKind.plugin,
      _ => null,
    };
    final id = json['id'];
    if (kind == null || id is! String) return null;
    final order = json['order'];
    return FlareMeMenuItem(
      kind: kind,
      id: id,
      icon: json['icon'] is String ? json['icon']! as String : null,
      title: json['title'] is String ? json['title']! as String : null,
      order: order is num ? order.toInt() : 0,
      upgrade: switch (json['upgrade']) {
        final Map<Object?, Object?> raw => FlareMeMenuUpgrade(
          minBuild: raw['minBuild'] is num
              ? (raw['minBuild']! as num).toInt()
              : null,
        ),
        _ => null,
      },
    );
  }

  final FlareMeMenuItemKind kind;

  /// `moments` / `reports` / `invite` / `settings` for a built-in item;
  /// `plugin:<contributionId>` for a plugin item.
  final String id;

  /// A kit icon name; another name draws the plugin glyph.
  final String? icon;

  /// A plugin item's title.
  final String? title;

  /// The SDK's sort key. The kit keeps the given order and never re-sorts.
  final int order;

  /// The SDK's upgrade placeholder (`upgrade: {minBuild?}`): this build cannot
  /// open the plugin's page yet. The row keeps its place and label and carries
  /// the 「需更新」 tag; the host opens its upgrade notice.
  final FlareMeMenuUpgrade? upgrade;
}

/// A 我 page item this build cannot open yet: the first build that can, when
/// the catalog says.
@immutable
class FlareMeMenuUpgrade {
  const FlareMeMenuUpgrade({this.minBuild});
  final int? minBuild;
}

/// The IM SDK's `features.meMenu` result: the items in the SDK's order,
/// and whether everything was read ([complete] false: the switches or the
/// plugin catalog were not, and the host reads again later).
@immutable
class FlareMeMenu {
  const FlareMeMenu({this.items = const [], this.complete = true});

  /// Reads the SDK's JSON `{items, complete}`; items of an unknown kind are
  /// dropped.
  factory FlareMeMenu.fromJson(Map<String, Object?> json) {
    final raw = json['items'];
    return FlareMeMenu(
      items: [
        if (raw is List)
          for (final item in raw)
            if (item is Map)
              ?FlareMeMenuItem.fromJson(item.cast<String, Object?>()),
      ],
      complete: json['complete'] != false,
    );
  }

  final List<FlareMeMenuItem> items;
  final bool complete;
}

/// The 我 page's services ([FlareMePage.services]): one is a single row with
/// its own name; two or more get the 常用服务 heading and the 全部服务 link,
/// and [items] holds the first three in the SDK's order.
@immutable
class FlareMeServices {
  const FlareMeServices({
    required this.items,
    required this.catalog,
    this.heading = false,
    this.all = false,
  });

  /// The services the 我 page shows: the one, or the first three.
  final List<FlareSettingsItem> items;

  /// Every service in the SDK's order, for the 全部服务 page.
  final List<FlareSettingsItem> catalog;

  /// Draw the 常用服务 heading.
  final bool heading;

  /// Draw the 全部服务 › link.
  final bool all;
}

/// The 我 page below the identity row (`spec/me-page-vectors.json`).
@immutable
class FlareMePage {
  const FlareMePage({this.services, this.records = const [], this.settings});

  /// The plugin items, or null when there are none (the section is left out).
  final FlareMeServices? services;

  /// The built-in items other than settings, in the SDK's order.
  final List<FlareSettingsItem> records;

  /// The settings item, drawn last as the plain 设置 row, or null.
  final FlareSettingsItem? settings;
}

/// The 我 page from the SDK's [menu] (`spec/me-page-vectors.json`):
///
/// - services: the plugin items, or null when there are none; one item is a
///   single row with its own name, two or more get the heading and the link
///   and show the first three in the SDK's order. A service never shows a
///   summary: no balance or other detail is read on the 我 page;
/// - records: the built-in items other than settings, in the SDK's order (the
///   kit never re-sorts), with [summaries]`[id]` trimmed as the detail when
///   not empty (the host's line, such as 处理进度);
/// - settings: the settings item, or null;
/// - a built-in label is [labels]`[id]`, else the kit copy (我的动态 is
///   [FlareAppStrings.meMyMoments]; 我的举报 / 我的邀请 / 设置 are
///   meMenuReports / Invite / Settings); a built-in id the kit does not know
///   is dropped;
/// - a plugin label is its title trimmed, else meMenuPluginFallback; an item
///   with the SDK's `upgrade` carries the pluginUpgradeBadge tag; a service
///   draws its icon on a tinted tile;
/// - the icon is [flareIconNameOrFallback] of the item's icon, `plugin` when
///   it has none; of two items with one id the first is kept.
///
/// Every row is keyed by the item id: the host routes a built-in id itself
/// and opens a plugin item's page.
FlareMePage flareMePage(
  FlareMeMenu menu, {
  Map<String, String> labels = const {},
  Map<String, String> summaries = const {},
  FlareStrings strings = const FlareStrings(),
  FlareAppStrings appStrings = FlareAppStrings.zhCN,
}) {
  final seen = <String>{};
  final services = <FlareSettingsItem>[];
  final records = <FlareSettingsItem>[];
  FlareSettingsItem? settings;
  for (final item in menu.items) {
    if (!seen.add(item.id)) continue;
    final icon = flareIconNameOrFallback(item.icon) ?? 'plugin';
    switch (item.kind) {
      case FlareMeMenuItemKind.builtin:
        final copy = switch (item.id) {
          'moments' => appStrings.meMyMoments,
          'reports' => strings.meMenuReports,
          'invite' => strings.meMenuInvite,
          'settings' => strings.meMenuSettings,
          _ => null,
        };
        if (copy == null) continue;
        final summary = summaries[item.id]?.trim() ?? '';
        final row = FlareSettingsItem(
          key: item.id,
          label: labels[item.id] ?? copy,
          icon: icon,
          detail: summary.isEmpty ? null : summary,
        );
        if (item.id == 'settings') {
          settings = row;
        } else {
          records.add(row);
        }
      case FlareMeMenuItemKind.plugin:
        final title = item.title?.trim() ?? '';
        services.add(
          FlareSettingsItem(
            key: item.id,
            label: title.isEmpty ? strings.meMenuPluginFallback : title,
            icon: icon,
            tag: item.upgrade == null ? null : strings.pluginUpgradeBadge,
            tile: true,
          ),
        );
    }
  }
  final many = services.length > 1;
  return FlareMePage(
    services: services.isEmpty
        ? null
        : FlareMeServices(
            items: services.take(3).toList(),
            catalog: services,
            heading: many,
            all: many,
          ),
    records: records,
    settings: settings,
  );
}
