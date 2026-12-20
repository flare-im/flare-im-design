import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliverList, SliverGeometry;
import 'package:flutter/services.dart';

import '../components/flare_conversation_workspace.dart';
import '../components/conversation_list_scope.dart';
import '../components/flare_action_menu.dart';
import '../components/flare_avatar.dart';
import '../components/flare_button.dart';
import '../models/directory_data.dart' show FlareControlSize;
import '../components/flare_skeleton.dart';
import '../components/flare_content_transition.dart';
import '../components/flare_overlay.dart' show flareReduceMotion;
import '../components/flare_empty_state.dart';
import '../components/flare_status_banner.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import '../components/flare_icon.dart';
import '../components/flare_shell_scope.dart';
import '../components/workspace_presentation_report.dart';
import '../models/count_badge.dart';
import '../models/interaction_state.dart';
import '../models/navigation_visit.dart';
import '../models/workspace_layout.dart';

part 'application_composition_app_kit.dart';
part 'application_composition_rail.dart';
part 'application_composition_inspector.dart';
part 'application_composition_shells.dart';
part 'application_composition_workspace.dart';

enum FlareNavigationPresentation { bottom, rail, sidebar, expandedSidebar }

enum FlareNavigationBadgeKind { dot, count, mention }

/// Keyboard commands a desktop shell emits; the host decides what each one does.
enum FlareDesktopShellCommand {
  closeOverlay,
  openCommandPalette,
  openSearch,
  newConversation,
  toggleDetails,
  openSettings,
  moreActions,
}

class FlareOpenSearchIntent extends Intent {
  const FlareOpenSearchIntent();
}

class FlareOpenCommandPaletteIntent extends Intent {
  const FlareOpenCommandPaletteIntent();
}

class FlareNewConversationIntent extends Intent {
  const FlareNewConversationIntent();
}

class FlareToggleDetailsIntent extends Intent {
  const FlareToggleDetailsIntent();
}

class FlareOpenSettingsIntent extends Intent {
  const FlareOpenSettingsIntent();
}

class FlareOpenMoreActionsIntent extends Intent {
  const FlareOpenMoreActionsIntent();
}

enum FlareWorkspacePane { primary, content, detail }

enum FlareViewStatus { loading, ready, empty, error, offline }

/// A navigation item's badge. A [FlareNavigationBadgeKind.count] badge reads
/// [count], or 99+ above 99 or when [more] says there are more than the count
/// (the server had more than it counted) — [flareCountBadgeText],
/// spec/count-badge-vectors.json.
class FlareNavigationBadge {
  const FlareNavigationBadge({
    required this.kind,
    this.count,
    this.label,
    this.more = false,
  });
  final FlareNavigationBadgeKind kind;
  final int? count;
  final String? label;
  final bool more;
}

class FlareNavigationItem {
  const FlareNavigationItem({
    required this.id,
    required this.label,
    required this.icon,
    this.badge,
    this.disabled = false,
    this.visible = true,
    this.order,
    this.capability,
    this.intent,
    this.accessibilityLabel,
    this.menu,
  });
  final String id;
  final String label;

  /// A semantic icon name from `flareIconNames`.
  final String icon;
  final FlareNavigationBadge? badge;
  final bool disabled;
  final bool visible;
  final int? order;
  final String? capability;
  final FlareNavigationIntent? intent;
  final String? accessibilityLabel;

  /// Optional anchored menu for a navigation action. Destination items leave
  /// this null; actions such as "new" use it and report the selected entry id
  /// through the same navigation callback.
  final List<FlareActionItem>? menu;
}

/// The signed-in identity displayed at the top of a desktop navigation rail.
class FlareNavigationIdentity {
  const FlareNavigationIdentity({
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    this.avatarLocalPath,
    this.accessibilityLabel,
  });

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final String? avatarLocalPath;
  final String? accessibilityLabel;
}

class FlareNavigationGroup {
  const FlareNavigationGroup({
    required this.id,
    required this.items,
    this.label,
  });
  final String id;
  final String? label;
  final List<FlareNavigationItem> items;
}

class FlareFeatureSet {
  const FlareFeatureSet(this.enabled);
  final Set<String> enabled;
  bool contains(String id) => enabled.contains(id);
}

class FlareCapabilitySet {
  const FlareCapabilitySet(this.enabled);
  final Set<String> enabled;
  bool contains(String id) => enabled.contains(id);
}

/// The kit's default IM navigation, named by [strings] — a function rather
/// than a const list because the names belong to the strings table, not to
/// English literals in the source.
List<FlareNavigationItem> flareDefaultIMNavigation(FlareStrings strings) => [
  FlareNavigationItem(
    id: 'chats',
    label: strings.navigationChats,
    icon: 'chats',
    order: 0,
  ),
  FlareNavigationItem(
    id: 'contacts',
    label: strings.navigationContacts,
    icon: 'people',
    order: 1,
  ),
  FlareNavigationItem(
    id: 'profile',
    label: strings.navigationProfile,
    icon: 'person',
    order: 2,
  ),
];

/// The kit's default contacts navigation, named by [strings].
List<FlareNavigationItem> flareDefaultContactNavigation(FlareStrings strings) =>
    [
      FlareNavigationItem(
        id: 'friends',
        label: strings.navigationFriends,
        icon: 'person',
        order: 0,
      ),
      FlareNavigationItem(
        id: 'groups',
        label: strings.navigationGroups,
        icon: 'group',
        order: 1,
      ),
      FlareNavigationItem(
        id: 'newFriends',
        label: strings.navigationNewFriends,
        icon: 'person-add',
        order: 2,
      ),
      FlareNavigationItem(
        id: 'favorites',
        label: strings.favorites,
        icon: 'star',
        order: 3,
      ),
    ];

List<FlareNavigationItem> resolveFlareNavigationItems(
  List<FlareNavigationItem> defaults, {
  List<FlareNavigationItem>? items,
  FlareCapabilitySet capabilities = const FlareCapabilitySet({}),
}) {
  final seen = <String>{};
  final indexed = (items ?? defaults).indexed
      .where(
        (entry) =>
            entry.$2.id.isNotEmpty && entry.$2.visible && seen.add(entry.$2.id),
      )
      .where(
        (entry) =>
            entry.$2.capability == null ||
            capabilities.contains(entry.$2.capability!),
      )
      .toList(growable: false);
  indexed.sort((left, right) {
    final byOrder = (left.$2.order ?? left.$1).compareTo(
      right.$2.order ?? right.$1,
    );
    return byOrder != 0 ? byOrder : left.$1.compareTo(right.$1);
  });
  return indexed.map((entry) => entry.$2).toList(growable: false);
}

class FlareConversationCapabilities {
  const FlareConversationCapabilities({
    this.message = false,
    this.call = false,
    this.video = false,
    this.mute = false,
    this.pin = false,
    this.search = false,
    this.media = false,
    this.details = false,
  });
  final bool message, call, video, mute, pin, search, media, details;
}

class FlareContactCapabilities {
  const FlareContactCapabilities({
    this.message = false,
    this.call = false,
    this.video = false,
    this.viewProfile = false,
    this.block = false,
    this.delete = false,
  });
  final bool message, call, video, viewProfile, block, delete;
}

class FlareCallCapabilities {
  const FlareCallCapabilities({
    this.mute = false,
    this.speaker = false,
    this.camera = false,
    this.switchCamera = false,
    this.hangup = false,
    this.minimize = false,
    this.restore = false,
  });
  final bool mute, speaker, camera, switchCamera, hangup, minimize, restore;
}

class FlareViewState<T> {
  const FlareViewState({
    required this.status,
    this.data,
    this.error,
    this.emptyTitle,
    this.stale = false,
    this.hasMore = false,
  });
  final FlareViewStatus status;
  final T? data;

  /// What went wrong, for [FlareViewStatus.error] and [FlareViewStatus.offline]; never the empty
  /// state's words (FR-057).
  final String? error;

  /// What an empty list should say. Without it the container falls back to its own words.
  final String? emptyTitle;

  /// A failed refresh over content that is still worth showing: the rows stay and the failure is a
  /// banner above them, instead of replacing everything a person was reading (FR-057).
  final bool stale;
  final bool hasMore;
}

/// What a container draws for a state: the rows, the rows under a banner, or a state of its own.
enum FlareViewPresentation { content, contentWithNotice, state }

/// How a list container presents a state (`spec/view-state-vectors.json`, the same table on four kits).
FlareViewPresentation flareViewPresentation(
  FlareViewStatus status,
  bool stale,
) {
  if (status == FlareViewStatus.ready) return FlareViewPresentation.content;
  if (stale &&
      (status == FlareViewStatus.error || status == FlareViewStatus.offline)) {
    return FlareViewPresentation.contentWithNotice;
  }
  return FlareViewPresentation.state;
}

abstract interface class FlareDataSource<Q, R> {
  Future<FlareViewState<R>> read(Q query);
}

abstract class FlareIMHostAdapter {
  FlareDataSource<Object?, List<Object?>>? get conversations => null;
  FlareDataSource<Object?, List<Object?>>? get messages => null;
  FlareDataSource<Object?, List<Object?>>? get contacts => null;
  FlareDataSource<Object?, List<Object?>>? get groups => null;
  FlareDataSource<Object?, Object?>? get presence => null;
  FlareDataSource<Object?, Object?>? get uploads => null;
  FlareDataSource<Object?, Object?>? get calls => null;
}

sealed class FlareNavigationIntent {
  const FlareNavigationIntent();
}

class FlareNavigationOpenConversation extends FlareNavigationIntent {
  const FlareNavigationOpenConversation(this.conversationId);
  final String conversationId;
}

class FlareNavigationOpenContact extends FlareNavigationIntent {
  const FlareNavigationOpenContact(this.contactId);
  final String contactId;
}

class FlareNavigationOpenGroup extends FlareNavigationIntent {
  const FlareNavigationOpenGroup(this.groupId);
  final String groupId;
}

class FlareNavigationOpenSearch extends FlareNavigationIntent {
  const FlareNavigationOpenSearch([this.query]);
  final String? query;
}

class FlareNavigationOpenSettings extends FlareNavigationIntent {
  const FlareNavigationOpenSettings([this.sectionId]);
  final String? sectionId;
}

class FlareCustomNavigationIntent extends FlareNavigationIntent {
  const FlareCustomNavigationIntent(this.id, [this.payload]);
  final String id;
  final Object? payload;
}

class FlareIMAppConfiguration {
  const FlareIMAppConfiguration({
    required this.features,
    required this.navigation,
    this.capabilities = const FlareCapabilitySet({}),
    this.identity,
    this.newAction,
    this.searchAction,
  });
  final FlareFeatureSet features;
  final List<FlareNavigationGroup> navigation;
  final FlareCapabilitySet capabilities;

  /// The rail's first entry: the signed-in person's avatar, which opens the
  /// `profile` navigation id. Phone bottom navigation ignores it.
  final FlareNavigationIdentity? identity;

  /// The rail's ＋, under the avatar: a brand circle whose [FlareNavigationItem.menu]
  /// opens beside it; the picked entry's id goes to the navigation callback.
  /// Primary+N opens it from anywhere in the shell.
  final FlareNavigationItem? newAction;

  /// The rail's global search key, under the ＋; its label is the tooltip
  /// (name the shortcut with [flarePrimaryShortcutLabel]). Primary+K invokes it.
  final FlareNavigationItem? searchAction;
}

class FlareMessageActionExtension<T> {
  const FlareMessageActionExtension({
    required this.id,
    required this.label,
    this.icon,
    this.group,
    this.order,
    this.visible = true,
    this.enabled,
    this.capability,
    this.intent,
    this.accessibilityLabel,
    this.disabledReason,
    this.destructive = false,
    this.available,
  });
  final String id;
  final String label;

  /// A semantic icon name from `flareIconNames`.
  final String? icon;
  final String? group;
  final int? order;
  final bool visible;
  final bool Function(T context)? enabled;
  final String? capability;
  final String? intent;
  final String? accessibilityLabel;
  final String? disabledReason;
  final bool destructive;
  final bool Function(T context)? available;

  bool isEnabled(T context) => enabled?.call(context) ?? true;
}

List<FlareMessageActionExtension<T>> resolveFlareMessageActionExtensions<T>(
  List<FlareMessageActionExtension<T>> actions,
  T context, {
  FlareCapabilitySet capabilities = const FlareCapabilitySet({}),
}) {
  final indexed = actions.indexed
      .where((entry) => entry.$2.visible)
      .where(
        (entry) =>
            entry.$2.capability == null ||
            capabilities.contains(entry.$2.capability!),
      )
      .where((entry) => entry.$2.available?.call(context) ?? true)
      .toList(growable: false);
  indexed.sort((left, right) {
    final byOrder = (left.$2.order ?? left.$1).compareTo(
      right.$2.order ?? right.$1,
    );
    return byOrder != 0 ? byOrder : left.$1.compareTo(right.$1);
  });
  return indexed.map((entry) => entry.$2).toList(growable: false);
}

/// Width the navigation presentation for [mode] occupies beside the panes.
double flareNavigationWidthForMode(FlareApplicationResponsiveMode mode) =>
    switch (mode) {
      FlareApplicationResponsiveMode.mobile => 0,
      FlareApplicationResponsiveMode.tablet => FlareSizes.navigationRailWidth,
      FlareApplicationResponsiveMode.wideDesktop =>
        FlareSizes.primaryPaneDefaultWidth,
      FlareApplicationResponsiveMode.desktop => FlareSizes.primaryPaneMinWidth,
    };

/// Shared rule with Vue/Compose/SwiftUI (spec/application-layout-vectors.json): the pane rule
/// ([flarePaneModeForWidth]),
/// with the navigation [mode] draws, and the detail inline only when three panes fit.
FlareWorkspacePresentation flareWorkspacePresentation(
  FlareApplicationResponsiveMode mode, {
  bool hasDetail = false,
  double? width,
  double textScale = 1,
  double? navigationWidth,
  double primaryWidth = FlareSizes.primaryPaneDefaultWidth,
  double detailWidth = FlareSizes.detailPaneDefaultWidth,
}) {
  final routed = hasDetail
      ? FlareWorkspaceDetailPresentation.route
      : FlareWorkspaceDetailPresentation.hidden;
  if (mode == FlareApplicationResponsiveMode.mobile) {
    return FlareWorkspacePresentation(
      FlareWorkspacePaneMode.singlePane,
      routed,
    );
  }
  final measured = width != null && width.isFinite;
  FlareWorkspacePaneMode fit(bool detail) => flarePaneModeForWidth(
    width!,
    hasDetail: detail,
    textScale: textScale,
    navigationWidth: navigationWidth ?? flareNavigationWidthForMode(mode),
    primaryWidth: primaryWidth,
    detailWidth: detailWidth,
  );
  if (mode == FlareApplicationResponsiveMode.tablet) {
    // A tablet's layout has no detail column: two panes at most, and a detail
    // over them. One pane makes the detail a page the host routes to.
    if (measured && fit(false) == FlareWorkspacePaneMode.singlePane) {
      return FlareWorkspacePresentation(
        FlareWorkspacePaneMode.singlePane,
        routed,
      );
    }
    return FlareWorkspacePresentation(
      FlareWorkspacePaneMode.dualPane,
      hasDetail
          ? FlareWorkspaceDetailPresentation.overlay
          : FlareWorkspaceDetailPresentation.hidden,
    );
  }
  final paneMode = measured
      ? fit(hasDetail)
      : hasDetail
      ? FlareWorkspacePaneMode.triplePane
      : FlareWorkspacePaneMode.dualPane;
  return switch (paneMode) {
    FlareWorkspacePaneMode.triplePane => const FlareWorkspacePresentation(
      FlareWorkspacePaneMode.triplePane,
      FlareWorkspaceDetailPresentation.inline,
    ),
    // Two panes: a detail opens over the chat rather than crushing the navigation.
    FlareWorkspacePaneMode.dualPane => FlareWorkspacePresentation(
      FlareWorkspacePaneMode.dualPane,
      hasDetail
          ? FlareWorkspaceDetailPresentation.overlay
          : FlareWorkspaceDetailPresentation.hidden,
    ),
    FlareWorkspacePaneMode.singlePane => FlareWorkspacePresentation(
      FlareWorkspacePaneMode.singlePane,
      routed,
    ),
  };
}

FlareNavigationPresentation flareNavigationPresentation(
  FlareApplicationResponsiveMode mode,
) => switch (mode) {
  FlareApplicationResponsiveMode.mobile => FlareNavigationPresentation.bottom,
  FlareApplicationResponsiveMode.tablet => FlareNavigationPresentation.rail,
  FlareApplicationResponsiveMode.desktop => FlareNavigationPresentation.sidebar,
  FlareApplicationResponsiveMode.wideDesktop =>
    FlareNavigationPresentation.expandedSidebar,
};
