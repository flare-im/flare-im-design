// Each example binds state and callbacks owned by the host screen.
export const applicationExamples = {
  ImagePreviewModal: [{
    title: { en: "Copy the image currently shown", zh: "复制当前查看的图片" },
    description: {
      en: "The host supplies the exact target for this page and handles the copy intent.",
      zh: "宿主提供当前页的精确目标并处理复制意图。",
    },
    vue: `<FlareImagePreview
  :show="viewerOpen"
  :image-src="resolvedImageUrl"
  :copy-action="{ target: currentImageTarget, state: imageCopyState }"
  @copy-image="copyImage"
/>`,
    flutter: `FlareImagePreview(
  show: viewerOpen,
  imageSrc: resolvedImageUrl,
  copyTarget: currentImageTarget,
  copySource: FlareImageCopySource(state: imageCopyStateFor, onCopyImage: copyImage),
)`,
  }],
  SyncIndicator: [{
    title: { en: "Inbox sync", zh: "会话同步" },
    description: {
      en: "Show the status while the inbox refreshes. Vue uses the screen header or a busy status strip.",
      zh: "刷新会话时显示同步状态。Vue 用页头的状态栏或忙碌提示条。"
    },
    flutter: "FlareSyncIndicator(label: syncingLabel, strip: true)",
    compose: "ConversationSyncStatus(text = syncingLabel, rail = true)",
    ios: "ConversationSyncStatus(syncingLabel)",
  }],
  ConversationScopeMenu: [{
    title: { en: "Filter the inbox", zh: "筛选会话" },
    description: {
      en: "The host applies the selected scope to the inbox. Vue uses an action menu with the current selection marked.",
      zh: "宿主根据选中的范围筛选会话列表。Vue 用操作菜单标记当前选择。"
    },
    compose: `ConversationScopeMenu(
  scope = scope, title = filterTitle,
  menuLabel = ::scopeLabel,
  activeLabel = if (scope == ConversationScope.All) null else scopeLabel(scope),
  onSelect = ::selectScope,
)`,
    ios: "ConversationScopeButton(selection: scope, onSelect: selectScope)",
  }],
  GlobalSearchOverlay: [{
    title: { en: "Dismiss a search", zh: "关闭搜索浮层" },
    description: {
      en: "Cancel any pending search when closing begins. Remove the overlay once it closes. Vue presents SearchPanel in a start-aligned Modal.",
      zh: "开始关闭时取消未完成的搜索，关闭后移除浮层。Vue 在起始侧对齐的 Modal 中展示 SearchPanel。"
    },
    compose: `GlobalSearchOverlay(
  title = searchTitle,
  onClosing = ::cancelSearch,
  onClose = ::dismissSearch,
  content = searchContent,
)`,
  }],
  GlobalSearchPanel: [{
    title: { en: "Search across conversations", zh: "跨会话搜索" },
    description: {
      en: "Keep the field and results in the host. Vue shows the recent chats and quick actions through SearchPanel’s idle groups.",
      zh: "宿主管理输入框和结果。Vue 通过 SearchPanel 的 idleGroups 展示最近会话与快捷操作。"
    },
    compose: `import com.flare.im.ui.GlobalSearchPanel

GlobalSearchPanel(
  value = fieldValue, snapshot = snapshot, filters = filters,
  recentConversations = recents, remote = remote, wide = wide,
  onValueChange = ::updateQuery, onFilter = ::selectFilter,
  onAction = ::handleSearchAction,
)`,
  }],
  RestoreScreen: [{
    title: { en: "Restoring an account", zh: "恢复账号" },
    description: {
      en: "Pass the current restore state and handle retry or sign-in in the host. Compose uses RestoreProgress for the waiting state.",
      zh: "传入当前恢复状态，由宿主处理重试或登录。Compose 使用 RestoreProgress 显示等待状态。"
    },
    vue: `<FlareRestoreScreenView
  :screen="screen" :product="product" :copy="restoreCopy"
  @action="handleRestoreAction"
/>`,
    flutter: "FlareRestoreScreenView(screen: screen, onAction: handleRestoreAction)",
    compose: "RestoreProgress(product = product, status = restoringLabel)",
    ios: "FlareRestoreScreenView(screen: screen, onAction: handleRestoreAction)",
  }],
};
