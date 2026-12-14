export const applicationPreviewComponents = [
  "AppLayout",
  "AdaptiveNavigation",
  "MobileAppShell",
  "DesktopAppShell",
  "ConversationListContainer",
  "FriendListContainer",
  "WorkspaceFrame",
  "IMAppKit",
];

export const directoryPreviewComponents = [
  "MomentsVisibilityRuleList",
  "ContactMatchList",
  "AnnouncementReadBar",
  "MomentAudienceSheet",
];

export const scenePreviewComponents = [
  "CapabilityBoundary",
  "DangerConfirm",
  "MemberPanel",
  "DeviceSessions",
  "NotificationPreferences",
  "MediaCenter",
];

export const previewAliases = {
  Composer: "ComposerDemo",
  PinnedMessageBar: "PinnedBarDemo",
};

const composedPreviews = {
  SyncIndicator: "InboxDemo",
  ConversationScopeMenu: "InboxDemo",
  ConversationLoadingHeader: "InboxDemo",
  ConversationRestingPane: "InboxDemo",
  ProfileOverview: "ProfileSettingsDemo",
  QuickTiles: "ProfileSettingsDemo",
  SettingsNotice: "ProfileSettingsDemo",
  SectionTitle: "ProfileSettingsDemo",
  IconTile: "ProfileSettingsDemo",
  GlobalSearchOverlay: "GlobalSearchDemo",
  GlobalSearchPanel: "GlobalSearchDemo",
};

export function previewDemoName(name) {
  if (applicationPreviewComponents.includes(name)) return "ApplicationCompositionDemo";
  if (directoryPreviewComponents.includes(name)) return "DirectoryMomentDemo";
  if (scenePreviewComponents.includes(name)) return "ScenePanelsDemo";
  return composedPreviews[name] ?? previewAliases[name] ?? `${name}Demo`;
}

export function previewDemoProps(name) {
  if (composedPreviews[name]) return { component: name };
  if (applicationPreviewComponents.includes(name)) return { component: name };
  if (directoryPreviewComponents.includes(name)) return { component: name };
  if (scenePreviewComponents.includes(name)) return { mode: name };
  return {};
}
