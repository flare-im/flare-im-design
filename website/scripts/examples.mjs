// Curated, richer usage scenarios per component, merged into the generated
// docs by name. Kept out of the spec (which stays contract-only) and out of
// JSON (template literals avoid escaping). Add freely.
//
// Avoid `${` inside the code strings (would interpolate); use plain values.

import { applicationExamples } from "./application-examples.mjs";

export const curatedExamples = {
  ...applicationExamples,
  QRMatrix: [
    {
      title: { en: "A code image inside a host-sized panel", zh: "在宿主约束的区域内显示二维码" },
      description: { en: "Use a nonempty SDK-generated URL and a purpose label; do not cover or stretch the four-module quiet zone. QRMatrix has no loading, expiry, buttons or SDK connection. Use QRCard for the complete lifecycle card. Vue exposes exportSvg/exportPng; native save/share uses existing QR export helpers and host system effects. Flutter's size is optional; SwiftUI and Vue use container constraints, Compose uses Modifier. This documents existing public symbols and changes no implementation.", zh: "传入 SDK 生成的非空 URL 与用途名称；不要遮挡或拉伸四模块静区。QRMatrix 不持有加载、过期、按钮或 SDK 连接，完整生命周期卡片请使用 QRCard。Vue 暴露 exportSvg/exportPng；原生保存/分享复用现有 QR 导出工具与宿主系统效果。Flutter 可选 size；SwiftUI 与 Vue 使用容器约束，Compose 使用 Modifier。此项只登记既有公共符号，不改变实现。" },
      vue: `<FlareQrMatrix :payload="url" label="My contact code" />`,
      flutter: `FlareQrMatrix(payload: url, label: 'My contact code', size: 240)`,
      compose: `FlareQrMatrix(payload = url, label = "My contact code", modifier = Modifier.width(240.dp))`,
      ios: `FlareQrMatrix(payload: url, label: "My contact code")
    .frame(width: 240)`,
    },
  ],

  ConnectionNotice: [
    {
      title: { en: "App shell, fed by the SDK's connection status", zh: "应用外壳，接 SDK 的连接状态" },
      description: { en: "Pass every `connection://status` event through as `status`; the kit decides what shows when. Bind only the actions the app performs: retry calls `connection.reconnectNow`, signIn clears the session and returns to sign-in, update opens the update flow, diagnose opens the network diagnostics page.", zh: "把每个 `connection://status` 事件原样作为 `status` 传入，何时显示什么由 Kit 决定。只绑定应用真正执行的动作：retry 调 `connection.reconnectNow`，signIn 清会话回登录页，update 打开更新流程，diagnose 打开网络诊断页。" },
      vue: `<FlareConnectionNotice
  :status="connectionStatus"
  @retry="sdk.connection.reconnectNow()"
  @sign-in="signOutToLogin"
  @update="openUpdate"
  @diagnose="router.push('/settings/network')"
/>`,
      flutter: `FlareConnectionNotice(
  status: connectionStatus,
  onRetry: () => sdk.connection.reconnectNow(),
  onSignIn: signOutToLogin,
  onUpdate: openUpdate,
  onDiagnose: () => context.push('/settings/network'),
)`,
      compose: `ConnectionNotice(
  status = connectionStatus,
  onRetry = { sdk.connection.reconnectNow() },
  onSignIn = ::signOutToLogin,
  onUpdate = ::openUpdate,
  onDiagnose = { navController.navigate("settings/network") },
)`,
      ios: `ConnectionNoticeView(
  status: connectionStatus,
  onRetry: { sdk.connection.reconnectNow() },
  onSignIn: signOutToLogin,
  onUpdate: openUpdate,
  onDiagnose: { path.append(.networkDiagnostics) }
)`,
    },
  ],

  AccessDiagnostics: [
    {
      title: { en: "Network and lines page, fed by the access API", zh: "网络与线路页，接接入 API" },
      description: { en: "Read `access.getStatus` and `access.listAccessPoints` when the page opens and on `access://changed`, and pass the results through. Bind the actions the app performs and feed each result's `outcome` back; the words are the kit's. The host owns the clipboard: export calls `access.exportDiagnostics`, writes the text, then reports `copied` or `failed`.", zh: "页面打开时和收到 `access://changed` 时读 `access.getStatus` 与 `access.listAccessPoints`，把结果原样传入。绑定应用真正执行的动作，并把结果的 `outcome` 回填，文案由 Kit 决定。剪贴板归宿主：导出时调 `access.exportDiagnostics`，写入文本，再告知 `copied` 或 `failed`。" },
      vue: `<FlareAccessDiagnostics
  :status="status"
  :access-points="accessPoints"
  :refreshing="refreshing"
  :refresh-outcome="refreshOutcome"
  :importing="importing"
  :import-outcome="importResult?.outcome"
  :import-code="importResult?.code"
  :export-outcome="exportOutcome"
  @pin="(id) => sdk.access.pin({ accessPointId: id }).then(reload)"
  @unpin="sdk.access.unpin().then(reload)"
  @refresh="refresh"
  @import-recovery="importLink"
  @export-diagnostics="copyDiagnostics"
/>`,
      flutter: `FlareAccessDiagnostics(
  status: status,
  accessPoints: accessPoints,
  refreshing: refreshing,
  refreshOutcome: refreshOutcome,
  importing: importing,
  importOutcome: importResult?.outcome,
  importCode: importResult?.code,
  exportOutcome: exportOutcome,
  onPin: (id) => pin(id),
  onUnpin: unpin,
  onRefresh: refresh,
  onImportRecovery: importLink,
  onExportDiagnostics: copyDiagnostics,
)`,
      compose: `AccessDiagnostics(
  status = status,
  accessPoints = accessPoints,
  refreshing = refreshing,
  refreshOutcome = refreshOutcome,
  importing = importing,
  importOutcome = importResult?.outcome,
  importCode = importResult?.code,
  exportOutcome = exportOutcome,
  onPin = ::pin,
  onUnpin = ::unpin,
  onRefresh = ::refresh,
  onImportRecovery = ::importLink,
  onExportDiagnostics = ::copyDiagnostics,
)`,
      ios: `AccessDiagnosticsView(
  status: status,
  accessPoints: accessPoints,
  refreshing: refreshing,
  refreshOutcome: refreshOutcome,
  importing: importing,
  importOutcome: importResult?.outcome,
  importCode: importResult?.code,
  exportOutcome: exportOutcome,
  onPin: pin,
  onUnpin: unpin,
  onRefresh: refresh,
  onImportRecovery: importLink,
  onExportDiagnostics: copyDiagnostics
)`,
    },
  ],

  NotificationDiagnostics: [
    {
      title: { en: "Notification check page, fed by diagnostics.reach", zh: "消息提醒检测页，接 diagnostics.reach" },
      description: { en: "Run `diagnostics.reach` when the page opens, on return to the foreground and when a permission or the background state changes, and pass the result through. Name the action ids the app maps to a platform entry; rows with any other action are information only. The host owns the clipboard: export writes the result's `report`, then reports `copied` or `failed`.", zh: "页面打开、回到前台、权限或后台状态变化时调 `diagnostics.reach`，把结果原样传入。列出应用能映射到平台入口的动作 id，其它动作的行只作信息展示。剪贴板归宿主：导出时写入结果的 `report`，再告知 `copied` 或 `failed`。" },
      vue: `<FlareNotificationDiagnostics
  :diagnosis="diagnosis"
  :failed="failed"
  :actions="['requestNotificationPermission', 'openNotificationSettings', 'openConnectionDiagnostics']"
  :export-outcome="exportOutcome"
  @action="runAction"
  @export="copyReport"
  @retry="diagnose"
/>`,
      flutter: `FlareNotificationDiagnostics(
  diagnosis: diagnosis,
  failed: failed,
  actions: const {'requestNotificationPermission', 'openNotificationSettings', 'requestBatteryExemption', 'openBatterySettings', 'openAutoStartSettings', 'enableResidentLink', 'openConnectionDiagnostics'},
  exportOutcome: exportOutcome,
  onAction: runAction,
  onExport: copyReport,
  onRetry: diagnose,
)`,
    },
  ],

  UpdatePrompt: [
    {
      title: { en: "App shell, fed by the update status", zh: "应用外壳，接更新状态" },
      description: { en: "Pass `update://state` through and bind what the app performs. `prompt` picks the form and opens it; the phases, words and buttons are the kit's. The primary button on a metered network also calls update: that call passes `allowMetered`. The background button and the scrim call later, which is `update.defer`: while downloading or verifying the download carries on and only the prompt goes. Bind fallback only while `status.error.fallbackUrl` has an address, because the button is drawn only while the host handles it. Pass `status.blockReason` as `reason`: a forced offer says it in place of the fixed words.", zh: "把 `update://state` 原样传入，绑定应用真正执行的动作。`prompt` 决定形态与是否打开，阶段、文案和按钮由 Kit 决定。计费网络下的主按钮同样触发 update，这次调用要带 `allowMetered`。「后台下载」和点遮罩触发 later，也就是 `update.defer`：下载或校验中下载继续，只是提示消失。`status.error.fallbackUrl` 有地址时才绑定 fallback，因为宿主处理对应动作时才画出按钮。把 `status.blockReason` 传给 `reason`：强制提示用它代替固定文案。" },
      vue: `<FlareUpdatePrompt
  :open="shown"
  :form="status.prompt"
  :version="status.release?.version"
  :notes="status.release?.notes"
  :reason="status.blockReason"
  :size-bytes="status.release?.sizeBytes"
  :mandatory="status.release?.mandatory"
  :state="status.state"
  :progress="status.progress"
  :error-code="status.error?.code"
  :retryable="status.error?.retryable"
  :fallback-target="status.current.distribution === 'direct' ? 'website' : 'store'"
  :can-continue-read-only="!status.blockUi"
  @update="controller.update()"
  @later="controller.later()"
  @skip="controller.skip()"
  @retry="controller.update()"
  v-on="status.error?.fallbackUrl ? { fallback: openFallback } : {}"
  @continue-read-only="controller.continueReadOnly()"
/>`,
      flutter: `FlareUpdatePromptPresenter(
  open: shown,
  prompt: FlareUpdatePrompt(
    form: form,
    version: release.version,
    notes: release.notes,
    reason: status.blockReason,
    sizeBytes: release.sizeBytes,
    mandatory: release.mandatory,
    state: status.state,
    progress: progress,
    errorCode: status.error?.code,
    retryable: status.error?.retryable ?? true,
    canContinueReadOnly: !status.blockUi,
    onUpdate: controller.update,
    onLater: controller.later,
    onSkip: controller.skip,
    onRetry: controller.update,
    onFallback: status.error?.fallbackUrl == null ? null : openFallback,
    onContinueReadOnly: controller.continueReadOnly,
  ),
  child: page,
)`,
      compose: `if (shown) UpdatePrompt(
  form = form,
  version = release.version,
  notes = release.notes,
  reason = status.blockReason,
  sizeBytes = release.sizeBytes,
  mandatory = release.mandatory,
  state = status.state,
  progress = progress,
  errorCode = status.error?.code,
  retryable = status.error?.retryable ?: true,
  canContinueReadOnly = !status.blockUi,
  onUpdate = controller::update,
  onLater = controller::later,
  onSkip = controller::skip,
  onRetry = controller::update,
  onFallback = if (status.error?.fallbackUrl == null) null else ::openFallback,
  onContinueReadOnly = controller::continueReadOnly,
)`,
      ios: `page.flareUpdatePrompt(isPresented: $shown, prompt: UpdatePromptView(
  form: form,
  version: release.version,
  notes: release.notes,
  reason: status.blockReason,
  sizeBytes: release.sizeBytes,
  mandatory: release.mandatory,
  state: status.state,
  progress: progress,
  errorCode: status.error?.code,
  retryable: status.error?.retryable ?? true,
  canContinueReadOnly: !status.blockUi,
  onUpdate: controller.update,
  onLater: controller.later,
  onSkip: controller.skip,
  onRetry: controller.update,
  onFallback: status.error?.fallbackUrl == nil ? nil : openFallback,
  onContinueReadOnly: controller.continueReadOnly
))`,
    },
  ],

  ProgressBar: [
    {
      title: { en: "Determinate, indeterminate and toned", zh: "确定值、不确定与语气" },
      description: { en: "Give a value from 0 to 1, or `indeterminate` when the length of the work is not known. A value that is missing reads as indeterminate. `label` says what is progressing to a screen reader.", zh: "传 0 到 1 的值，长度未知时用 `indeterminate`。没有值也按不确定显示。`label` 告诉读屏进度属于什么。" },
      vue: `<FlareProgressBar :value="0.42" label="Download" />
<FlareProgressBar :value="1" tone="success" label="Done" />
<FlareProgressBar indeterminate label="Verifying" />`,
      flutter: `const FlareProgressBar(value: 0.42, label: 'Download')
const FlareProgressBar(value: 1, tone: FlareProgressBarTone.success, label: 'Done')
const FlareProgressBar(indeterminate: true, label: 'Verifying')`,
      compose: `ProgressBar(value = 0.42, label = "Download")
ProgressBar(value = 1.0, tone = FlareProgressBarTone.Success, label = "Done")
ProgressBar(indeterminate = true, label = "Verifying")`,
      ios: `ProgressBarView(value: 0.42, label: "Download")
ProgressBarView(value: 1, tone: .success, label: "Done")
ProgressBarView(indeterminate: true, label: "Verifying")`,
    },
  ],

  VersionPanel: [
    {
      title: { en: "About page, fed by the update status", zh: "关于页，接更新状态" },
      description: { en: "Pass `UpdateStatus.current` and `state` through. The last row's words and what it does are the kit's: check calls `update.check` with `manual`, update opens the update flow.", zh: "把 `UpdateStatus.current` 与 `state` 原样传入。最后一行的文案和动作由 Kit 决定：check 调 `update.check` 并带 `manual`，update 打开更新流程。" },
      vue: `<FlareVersionPanel
  :version="status.current.version"
  :build="status.current.build"
  :channel="status.current.channel"
  :update-state="status.state"
  @check="controller.check()"
  @update="controller.update()"
/>`,
      flutter: `FlareVersionPanel(
  version: current.version,
  build: current.build,
  channel: current.channel,
  updateState: status.state,
  onCheck: controller.check,
  onUpdate: controller.update,
)`,
      compose: `VersionPanel(
  version = current.version,
  build = current.build,
  channel = current.channel,
  updateState = status.state,
  onCheck = controller::check,
  onUpdate = controller::update,
)`,
      ios: `VersionPanelView(
  version: current.version,
  build: current.build,
  channel: current.channel,
  updateState: status.state,
  onCheck: controller.check,
  onUpdate: controller.update
)`,
    },
  ],

  InviteCodeField: [
    {
      title: { en: "Registration form, host-run pre-check", zh: "注册表单，宿主执行预检" },
      description: { en: "The app's invite mode decides whether the field exists. The field normalizes input and emits `check` once for a complete code; the host runs the request and feeds `checking` / `checkResult` back. A stale result is cleared by the host when the code changes.", zh: "应用邀请模式决定字段是否存在。字段归一化输入，码完整后只触发一次 `check`；宿主发请求并把 `checking` / `checkResult` 回填。码变化时宿主清掉旧结果。" },
      vue: `<FlareInviteCodeField
  v-model="inviteCode"
  :mode="features.inviteMode"
  :prefill="validatedInvite"
  :scannable="scanEnabled"
  @scan="scanInvite"
  @submit="focusNext"
  :checking="checking"
  :check-result="checkResult"
  :error="errors.inviteCode"
  @update:model-value="checkResult = null"
  @check="preCheck"
/>`,
      flutter: `FlareInviteCodeField(
  controller: inviteCode,
  mode: features.inviteMode,
  prefill: deepLinkCode,
  onScan: scanEnabled ? scanInvite : null,
  textInputAction: TextInputAction.next,
  checking: checking,
  checkResult: checkResult,
  error: errors.inviteCode,
  onChanged: (_) => setState(() => checkResult = null),
  onCheck: preCheck,
)`,
      compose: `InviteCodeField(
  value = inviteCode,
  onValueChange = { inviteCode = it; checkResult = null },
  mode = features.inviteMode,
  prefill = deepLinkCode,
  checking = checking,
  checkResult = checkResult,
  error = errors.inviteCode,
  onCheck = ::preCheck,
)`,
      ios: `InviteCodeFieldView(
  text: $inviteCode,
  mode: features.inviteMode,
  prefill: deepLinkCode,
  checking: checking,
  checkResult: checkResult,
  error: errors.inviteCode,
  onCheck: preCheck
)`,
    },
  ],

  MyInvitePanel: [
    {
      title: { en: "My invite page", zh: "「我的邀请」页" },
      description: { en: "The host loads the invitation summary and first page. Expanding a row calls onLoadChildren for the next level. `maxDepthShown` and `showProfiles` come from the app's referral visibility.", zh: "宿主加载邀请概况和首批用户，展开用户时通过 onLoadChildren 加载下一层。`maxDepthShown` 与 `showProfiles` 来自应用的推荐可见性配置。" },
      vue: `<FlareMyInvitePanel
  :code="invite.code"
  :share-url="invite.shareUrl"
  :stats="stats"
  :max-depth-shown="visibility.depth"
  :invitees="invitees"
  :show-profiles="visibility.showProfiles"
  :has-more="hasMore"
  :on-load-children="loadChildren"
  @copy="copyToClipboard"
  @load-more="loadMore"
  @select="openProfile"
/>`,
      flutter: `FlareMyInvitePanel(
  code: invite.code,
  shareUrl: invite.shareUrl,
  stats: stats,
  maxDepthShown: visibility.depth,
  invitees: invitees,
  showProfiles: visibility.showProfiles,
  hasMore: hasMore,
  onCopy: copyToClipboard,
  onLoadMore: loadMore,
  onSelect: openProfile,
  onLoadChildren: loadChildren,
)`,
      compose: `MyInvitePanel(
  code = invite.code,
  shareUrl = invite.shareUrl,
  stats = stats,
  maxDepthShown = visibility.depth,
  invitees = invitees,
  showProfiles = visibility.showProfiles,
  hasMore = hasMore,
  onCopy = ::copyToClipboard,
  onLoadMore = ::loadMore,
  onSelect = ::openProfile,
  onLoadChildren = ::loadChildren,
)`,
      ios: `MyInvitePanelView(
  code: invite.code,
  shareURL: invite.shareURL,
  stats: stats,
  maxDepthShown: visibility.depth,
  invitees: invitees,
  showProfiles: visibility.showProfiles,
  hasMore: hasMore,
  onCopy: copyToClipboard,
  onLoadMore: loadMore,
  onSelect: openProfile,
  onLoadChildren: loadChildren
)`,
    },
  ],
  Avatar: [
    {
      title: { en: "Size & presence", zh: "尺寸与在线状态" },
      description: { en: "The avatar derives its fallback color from userId and its initials from displayName; presence shows a bottom-right dot.", zh: "头像自动从 userId 生成兜底底色，displayName 生成首字母；presence 显示右下角圆点。" },
      vue: `<FlareAvatar user-id="u1" display-name="Henry Ford" :size="48" presence="online" />`,
      flutter: `FlareAvatar(userId: 'u1', displayName: 'Henry Ford', size: 48, presence: FlarePresence.online)`,
      ios: `AvatarView(userId: "u1", displayName: "Henry Ford", size: 48, presence: .online)`,
      compose: `Avatar(userId = "u1", displayName = "Henry Ford", size = 48.dp, presence = FlarePresence.Online)`,
    },
  ],

  ConversationHeader: [
    {
      title: { en: "Basic", zh: "基础" },
      description: { en: "Identity alone gives a useful header. The host receives semantic action intents and keeps all SDK work outside the component.", zh: "只传身份即可得到可用头部；宿主接收语义动作意图，所有 SDK 工作都留在组件之外。" },
      vue: `<FlareConversationHeader
  :identity="{ id: 'ivy', title: 'Ivy Chen', kind: 'direct', presence: 'online' }"
  @action="handleHeaderAction"
/>`,
      flutter: `FlareConversationHeader(
  identity: const FlareConversationIdentity(
    id: 'ivy', title: 'Ivy Chen', presence: FlarePresence.online,
  ),
  onAction: handleHeaderAction,
)`,
      compose: `ConversationHeader(
  identity = ConversationIdentity(
    id = "ivy", title = "Ivy Chen", presence = FlarePresence.Online,
  ),
  onAction = ::handleHeaderAction,
)`,
      ios: `ConversationHeaderView(
  identity: ConversationIdentity(
    id: "ivy", title: "Ivy Chen", presence: .online
  ),
  onAction: handleHeaderAction
)`,
    },
    {
      title: { en: "Direct Chat", zh: "单聊" },
      description: { en: "The direct preset shows the peer avatar and a single secondary status line, then resolves search/calls/share/details through capabilities.", zh: "单聊预设显示对方头像和一行次级状态，再通过 capabilities 解析搜索、通话、分享和详情。" },
    },
    {
      title: { en: "Group Chat", zh: "群聊" },
      description: { en: "The group preset accepts a host group avatar and member count, and adds member/share intents to the dedicated Plus menu.", zh: "群聊预设接收宿主群头像和成员数，并把添加成员/分享意图放入独立 Plus 菜单。" },
    },
    {
      title: { en: "Custom Actions", zh: "自定义动作" },
      description: { en: "Host actions merge by stable id, so a product can add a primary action without rebuilding the header.", zh: "宿主动作按稳定 id 合并，产品无需重建头部即可增加主动作。" },
    },
    {
      title: { en: "Custom Plus Menu", zh: "自定义 Plus 菜单" },
      description: { en: "Add Member, Create Task, and Order share one SDK-agnostic action model. Groups, ordering, disabled reasons, and intents remain host configuration.", zh: "添加成员、创建任务和订单共用一个 SDK 无关动作模型；分组、顺序、禁用原因和 intent 都由宿主配置。" },
      vue: `<FlareConversationHeader
  :identity="groupIdentity"
  :actions="[
    { id: 'task', label: 'Create task', icon: 'check', placement: 'add', group: 'work', order: 60 },
    { id: 'order', label: 'Order', icon: 'bookmark', placement: 'add', group: 'work', order: 70, intent: 'order.create' },
  ]"
  @action="dispatchIntent"
/>`,
      flutter: `FlareConversationHeader(
  identity: groupIdentity,
  actions: const [
    FlareConversationHeaderAction(
      id: 'task', label: 'Create task', icon: 'task',
      placement: FlareConversationHeaderActionPlacement.add, order: 60,
    ),
    FlareConversationHeaderAction(
      id: 'order', label: 'Order', icon: 'order',
      placement: FlareConversationHeaderActionPlacement.add,
      order: 70, intent: 'order.create',
    ),
  ],
  onAction: dispatchIntent,
)`,
      compose: `ConversationHeader(
  identity = groupIdentity,
  actions = listOf(
    ConversationHeaderAction(
      id = "task", label = "Create task", icon = "task",
      placement = ConversationHeaderActionPlacement.Add, order = 60,
    ),
    ConversationHeaderAction(
      id = "order", label = "Order", icon = "order",
      placement = ConversationHeaderActionPlacement.Add,
      order = 70, intent = "order.create",
    ),
  ),
  onAction = ::dispatchIntent,
)`,
      ios: `ConversationHeaderView(
  identity: groupIdentity,
  actions: [
    ConversationHeaderAction(
      id: "task", label: "Create task", icon: "checkmark",
      placement: .add, order: 60
    ),
    ConversationHeaderAction(
      id: "order", label: "Order", icon: "shippingbox",
      placement: .add, order: 70, intent: "order.create"
    ),
  ],
  onAction: dispatchIntent
)`,
    },
    {
      title: { en: "Minimal Header", zh: "极简头部" },
      description: { en: "replaceDefaults plus an empty action list leaves identity and back navigation only.", zh: "replaceDefaults 配合空动作列表，仅保留身份和返回导航。" },
    },
    {
      title: { en: "Read Only / Limited Capabilities", zh: "只读 / 有限能力" },
      description: { en: "Capability filtering removes unavailable actions; enabled=false retains a visible action with a localized disabled reason.", zh: "能力过滤移除不可用动作；enabled=false 则保留可见动作并提供本地化禁用原因。" },
    },
  ],

  ChatWorkspace: [
    {
      title: { en: "Complete active-chat surface", zh: "完整当前聊天表面" },
      description: { en: "Context is optional and outside the header. Timeline is the only flexible scrolling region; the composer remains attached to the bottom safe area.", zh: "Context 可选且位于 Header 外；Timeline 是唯一弹性滚动区域，Composer 贴合底部安全区。" },
      vue: `<FlareChatWorkspace label="Product room">
  <template #context><FlareStatusBanner v-bind="connection" /></template>
  <template #header><FlareConversationHeader :identity="identity" @action="act" /></template>
  <template #timeline><FlareMessageTimeline v-bind="timeline" /></template>
  <template #composer><FlareComposer v-model="draft" @send="send" /></template>
</FlareChatWorkspace>`,
      flutter: `FlareChatWorkspace(
  contextBanner: FlareStatusBanner(message: connectionText),
  header: FlareConversationHeader(identity: identity, onAction: act),
  timeline: FlareMessageList(messages: messages, currentUserId: me.id),
  composer: FlareComposer(controller: draft, onSend: send),
)`,
      compose: `ChatWorkspace(
  contextBanner = { StatusBanner(message = connectionText) },
  header = { ConversationHeader(identity = identity, onAction = ::act) },
  timeline = { MessageList(messages = messages, currentUserId = me.id) },
  composer = { Composer(onSend = ::send) },
)`,
      ios: `ChatWorkspaceView {
  ConversationHeaderView(identity: identity, onAction: act)
} context: {
  StatusBannerView(message: connectionText)
} timeline: {
  MessageListView(messages: messages, currentUserId: me.id)
} composer: {
  ComposerView(text: $draft, onSend: send)
}`,
    },
    {
      title: { en: "Without Context", zh: "无 Context" },
      description: { en: "Normal conversations omit the context region entirely; no blank band or placeholder remains.", zh: "普通会话可完全省略 Context 区域，不留下空白带或占位。" },
    },
  ],

  MessageList: [
    {
      title: { en: "Wiring up a timeline", zh: "接入一个会话时间线" },
      description: { en: "messages come from core's timeline view; long-press actions, media taps and resend are handled by the host — the component only renders and virtualises.", zh: "messages 来自 core 的时间线视图；长按弹出操作、点击媒体、失败重发都由宿主处理，组件只做展示与虚拟化。" },
      vue: `<FlareMessageList
  :messages="messages"
  :current-user-id="me.id"
  conversation-kind="group"
  @message-long-press="showActions"
  @media-action="openMedia"
  @resend="resend"
/>`,
      flutter: `FlareMessageList(
  messages: timeline,                 // List<FlareMessageData>
  currentUserId: me.id,
  conversationKind: FlareConversationKind.group,
  mediaDownloadStates: mediaStates,
  onMessageLongPress: showActions,
  onMediaAction: (m, content) => openMedia(content),
  onResend: (m) => resend(m.id),
)`,
      ios: `MessageListView(
  messages: timeline,
  currentUserId: me.id,
  conversationKind: .group,
  onMessageLongPress: showActions,
  onResend: resend
)`,
      compose: `MessageList(
  messages = timeline,
  currentUserId = me.id,
  conversationKind = FlareConversationKind.Group,
  onMessageLongPress = ::showActions,
  onResend = ::resend,
)`,
    },
    {
      title: { en: "Opening files and swiping to reply", zh: "打开文件与侧滑回复" },
      description: { en: "Bind `open-file` and the body of a file card becomes a key that hands the host the message id (the download and folder keys stay `media-action`). Bind `swipe-reply` and a touch drag towards the trailing edge past 56 starts a reply, with the same rule as the native kits (spec/swipe-reply-vectors.json); the menu's Reply raises the same intent. Leave a listener out and the gesture or the key does not exist.", zh: "绑定 `open-file` 后，文件卡片主体成为一个键，把消息 ID 交给宿主（下载键与文件夹键仍是 `media-action`）。绑定 `swipe-reply` 后，触摸向尾边拖过 56 开始回复，规则与原生三端相同（spec/swipe-reply-vectors.json）；消息菜单的「回复」是同一个意图。不绑定监听，就没有这个手势或这个键。" },
      vue: `<FlareMessageList
  :messages="messages"
  :current-user-id="me.id"
  @open-file="(id) => openFile(messageById(id))"
  @media-action="saveOrReveal"
  @swipe-reply="startReply"
  @reply="startReply"
/>`,
      flutter: `FlareMessageList(
  messages: timeline,
  currentUserId: me.id,
  onOpenFile: (message, file) => openFile(file),
  onSwipeReply: (message) => startReply(message.id),
)`,
    },
    { title: { en: "Direct Chat", zh: "单聊" }, description: { en: "Incoming identity is supplied by the conversation context; repeated sender labels stay hidden.", zh: "接收方身份由会话上下文提供，不重复显示发送者名称。" } },
    { title: { en: "Group Chat", zh: "群聊" }, description: { en: "The first incoming row in a run shows sender identity; outgoing rows remain compact by default.", zh: "连续消息组的首条接收消息显示发送者身份；发送方默认保持紧凑。" } },
    { title: { en: "Grouped Messages", zh: "连续消息" }, description: { en: "Sender, five-minute gap, message type, and system boundaries derive single/first/middle/last once in the timeline.", zh: "时间线统一根据发送者、五分钟间隔、消息类型和系统边界计算 single/first/middle/last。" } },
    { title: { en: "Reaction", zh: "Reaction" }, description: { en: "Reactions remain visually attached to their bubble with a quieter selected surface and count hierarchy.", zh: "Reaction 通过更克制的选中表面和数量层级依附于所属气泡。" } },
    { title: { en: "Failed", zh: "失败" }, description: { en: "A failed outgoing message keeps its place and exposes retry without changing the timeline geometry.", zh: "失败的发送消息保留原位并提供重试，不改变时间线几何。" } },
    { title: { en: "Long Content", zh: "长内容" }, description: { en: "Long text wraps inside the bubble max width while the timeline column remains constrained on large desktops.", zh: "长文本在气泡最大宽度内换行，时间线列在大桌面上保持约束。" } },
  ],

  MessageContentView: [
    {
      title: { en: "Each type is its own component", zh: "每个类型都是独立组件" },
      description: { en: "MessageContentView just dispatches by type — but every per-type body is exported as a standalone component with clean props, so you can drop any single one into your own layout.", zh: "MessageContentView 只按类型分派 —— 但每种消息体都作为独立组件导出（props 简洁），你可以把任意一个单独放进自己的布局里自由组合。" },
      vue: `<!-- use any single message body on its own -->
<FlareFileMessage name="设计规范 v2.pdf" size="2.4 MB" ext="PDF" />
<FlareVoteMessage title="周会时间投票" :options="[{ text: '周四 15:00', pct: 62 }]" />
<FlareLocationMessage title="三里屯" address="北京市朝阳区" />

<!-- or let the dispatcher pick by content.type -->
<FlareMessageContentView :content="message.content" :self="isSelf" />`,
      flutter: `// each body is a widget; the dispatcher picks by type
FlareFileMessage(name: '设计规范 v2.pdf', size: '2.4 MB', ext: 'PDF');
FlareVoteMessage(title: '周会时间投票', options: options);
// or:
FlareMessageContentView(content: message.content, self: isSelf);`,
      ios: `FileMessageView(name: "设计规范 v2.pdf", size: "2.4 MB", ext: "PDF")
VoteMessageView(title: "周会时间投票", options: options)
// or: MessageContentView(content: message.content, isSelf: isSelf)`,
      compose: `FileMessage(name = "设计规范 v2.pdf", size = "2.4 MB", ext = "PDF")
VoteMessage(title = "周会时间投票", options = options)
// or: MessageContentView(content = message.content, self = isSelf)`,
    },
    {
      title: { en: "Registering a custom content type", zh: "注册自定义内容类型" },
      description: { en: "17 content types are built in; register your own (vote/task/…) in the content registry and MessageBubble / MessageContentView dispatch to it automatically.", zh: "内建 17 种内容类型；产品把 vote / task 等注册到内容注册表，MessageBubble 与 MessageContentView 会自动分派。" },
      vue: `registerContentType("vote", VotePanel);`,
      flutter: `FlareContentRegistry.register("vote", (ctx, content, c) => VotePanel(content));`,
      ios: `FlareContentRegistry.register("vote") { content, ctx in AnyView(VotePanel(content)) }`,
      compose: `FlareContentRegistry.register("vote") { content, ctx -> VotePanel(content) }`,
    },
  ],

  VoteMessage: [
    {
      title: { en: "Options as { text, pct }", zh: "选项即 { text, pct }" },
      description: { en: "Each option is a text label and a percentage; the bar width tracks pct. The option type is `FlareVoteOption` on every platform.", zh: "每个选项是文案 + 百分比，进度条宽度跟随 pct。选项类型在各端都是 `FlareVoteOption`。" },
      vue: `<FlareVoteMessage
  title="周会时间投票"
  :options="[{ text: '周四 15:00', pct: 62 }, { text: '周五 10:00', pct: 38 }]"
/>`,
      flutter: `FlareVoteMessage(
  title: '周会时间投票',
  options: const [
    FlareVoteOption('周四 15:00', 62),
    FlareVoteOption('周五 10:00', 38),
  ],
)`,
      ios: `VoteMessageView(title: "周会时间投票", options: [
  FlareVoteOption("周四 15:00", 62),
  FlareVoteOption("周五 10:00", 38),
])`,
      compose: `VoteMessage(
  title = "周会时间投票",
  options = listOf(
    FlareVoteOption("周四 15:00", 62),
    FlareVoteOption("周五 10:00", 38),
  ),
)`,
    },
  ],

  Composer: [
    {
      title: { en: "Default", zh: "默认" },
      description: { en: "A draft binding and send callback are enough. The calm default toolbar keeps Emoji, Plus, and Send visible; Plus opens Image, Camera, Video, File, Voice, Location, and Contact card, followed by the host's plugin entries (a poll comes from the poll plugin).", zh: "只需草稿绑定和发送回调即可使用；克制的默认工具栏常驻表情、Plus 与发送，Plus 打开图片、拍摄、视频、文件、语音、位置和名片，宿主的插件入口排在后面（投票来自投票插件）。" },
      vue: "<FlareComposer v-model=\"draft\" @send=\"sendMessage\" @build=\"handleAction\" />",
      flutter: "FlareComposer(controller: controller, onSend: sendMessage, onAction: handleAction)",
      compose: "Composer(onSend = ::sendMessage, onAction = ::handleAction)",
      ios: "ComposerView(text: $draft, onSend: sendMessage, onAction: handleAction)",
    },
    {
      title: { en: "Expanded shortcuts", zh: "扩展快捷栏" },
      description: { en: "Choose the expanded presentation only when direct mention, voice, image, rich-text, and resize shortcuts are genuinely frequent.", zh: "仅在提及、语音、图片、富文本与扩展确属高频能力时选择 expanded 呈现。" },
      vue: "<FlareComposer v-model=\"draft\" toolbar-presentation=\"expanded\" @send=\"sendMessage\" />",
    },
    {
      title: { en: "Custom Actions", zh: "自定义动作" },
      description: { en: "An explicit actions list fully replaces defaults and may provide custom icons, labels, groups, badges, and intents.", zh: "显式 actions 列表完整替换默认值，并可提供自定义图标、文案、分组、badge 和 intent。" },
    },
    {
      title: { en: "Hide Actions", zh: "隐藏动作" },
      description: { en: "Set visible to false for temporary policy filtering, or omit the item to remove it permanently.", zh: "临时策略过滤使用 visible=false；永久移除则不把该项放入宿主列表。" },
    },
    {
      title: { en: "Reorder Actions", zh: "动作重排" },
      description: { en: "Use order for stable product priority; equal values retain host list order.", zh: "使用 order 表达稳定业务优先级；相同值保持宿主数组顺序。" },
    },
    {
      title: { en: "Disabled Action", zh: "禁用动作" },
      description: { en: "enabled=false keeps context visible and exposes disabledReason to assistive technology.", zh: "enabled=false 保留上下文，并把 disabledReason 暴露给辅助技术。" },
    },
    {
      title: { en: "Custom Business Action", zh: "自定义业务动作" },
      description: { en: "Order is a host ID and intent. The component library does not know or execute the business flow.", zh: "Order 只是宿主 ID 和 intent；组件库不认识也不执行业务流程。" },
    },
    {
      title: { en: "Reply", zh: "回复" },
      description: { en: "replyTo adds a compact preview strip and cancel intent without changing send ownership.", zh: "replyTo 增加紧凑预览条和取消意图，不改变发送状态归属。" },
    },
    {
      title: { en: "Editing", zh: "编辑" },
      description: { en: "Editing state preserves the draft and makes the active task explicit.", zh: "编辑状态保留草稿，并明确当前任务。" },
    },
    {
      title: { en: "Offline", zh: "离线" },
      description: { en: "The draft remains editable while send is blocked and recovery guidance stays visible.", zh: "草稿保持可编辑，发送被阻断，同时显示恢复说明。" },
    },
    {
      title: { en: "Uploading", zh: "上传中" },
      description: { en: "Transfer progress is composed above the input without locking unrelated conversation actions.", zh: "传输进度组合在输入区上方，不锁死无关会话操作。" },
    },
    {
      title: { en: "Optimistic send + reply", zh: "乐观发送 + 回复" },
      description: { en: "onSend fires immediately (local echo next frame, < 16 ms); the host writes to core asynchronously. replyTo shows the reply strip.", zh: "onSend 立即触发（下一帧本地回显，< 16ms），宿主再异步写入 core；replyTo 显示回复条。" },
      vue: `<FlareComposer :rich="false" :reply-to="replyTo" @send="sendOptimistic" @attach="openSheet" @cancel-reply="clearReply" />`,
      flutter: `FlareComposer(
  rich: false,
  replyTo: replyTo,
  onSend: (text) => sendOptimistic(text),
  onAttach: () => FlareMessageActionSheet.show(context),
)`,
      ios: `ComposerView(rich: false, replyTo: replyTo) { text in sendOptimistic(text) }`,
      compose: `Composer(rich = false, replyTo = replyTo, onSend = ::sendOptimistic)`,
    },
    {
      title: { en: "Voice + action panel (complete, ready to use)", zh: "语音 + 下方功能区（完整可直接用）" },
      description: { en: "enableVoice adds the hold-to-talk toggle; passing actions makes + expand an inline action grid (image/file/card/vote/…) that resolves through onAction. The host just wires the voice/action callbacks.", zh: "开启 enableVoice 显示「按住说话」切换；传 actions 时「＋」展开内联功能区网格（图片/文件/名片/投票…），选择回 onAction。宿主拿到语音/动作回调即可。" },
      vue: `<!-- Vue 完整 composer 见 FlareComposer；语音/功能区为独立可组合 parts -->
<FlareVoiceHoldButton @start="startRec" @end="sendVoice" @cancel="cancelRec" />
<FlareComposerActionPanel @action="build($event.key)" />`,
      flutter: `FlareComposer(
  enableVoice: true,
  actions: FlareMessageActionSheet.defaultActions,   // 下方功能区
  onSend: sendOptimistic,
  onAction: (a) => build(a.key),
  onVoiceStart: startRec, onVoiceEnd: sendVoice, onVoiceCancel: cancelRec,
)`,
      ios: `ComposerView(
  enableVoice: true,
  actions: MessageActionSheetView.defaultActions,
  onSend: sendOptimistic,
  onAction: { build($0.id) },
  onVoiceStart: startRec, onVoiceEnd: sendVoice
)`,
      compose: `Composer(
  enableVoice = true,
  actions = defaultComposerActions,
  onSend = ::sendOptimistic,
  onAction = { build(it.key) },
  onVoiceStart = ::startRec, onVoiceEnd = ::sendVoice,
)`,
    },
    {
      title: { en: "Free composition: build your own composer", zh: "自由组合：用 parts 自己拼输入栏" },
      description: { en: "Every part is exported on its own — voice button, icon button, send button, reply strip, action panel — so you can assemble a composer to fit your product instead of using the complete default.", zh: "所有小组件都单独导出——语音按钮、图标按钮、发送按钮、回复条、下方功能区——产品可自由组合出自己的输入栏，而不用完整默认装配。" },
      vue: `<FlareComposerActionPanel :actions="myActions" @action="pick" />
<FlareVoiceHoldButton @end="sendVoice" />`,
      flutter: `Row(children: [
  FlareComposerIconButton(icon: 'mic', label: FlareStrings.of(context).composerVoiceInput, onTap: toggleVoice),
  Expanded(child: myTextField),
  FlareComposerSendButton(active: canSend, onTap: send),
]);
// 需要时展开：FlareComposerActionPanel(actions: myActions, onAction: pick)`,
      ios: `HStack {
  FlareComposerActionPanel(actions: myActions) { pick($0) }
}
FlareVoiceHoldButton(onEnd: sendVoice)`,
      compose: `Row {
  FlareVoiceHoldButton(onEnd = ::sendVoice)
}
FlareComposerActionPanel(actions = myActions, onAction = ::pick)`,
    },
  ],

  ConversationList: [
    {
      title: { en: "The inbox", zh: "收件箱" },
      description: { en: "items come from client.views.openConversationList(), reordering and updating unread live; the active conversation is highlighted.", zh: "items 来自 client.views.openConversationList()，实时重排与未读更新；活动会话高亮。" },
      vue: `<FlareConversationList :items="rows" :active-id="openId" @select="open" @long-press="rowMenu" />`,
      flutter: `FlareConversationList(items: rows, activeId: openId, onSelect: (r) => open(r.id), onLongPress: rowMenu)`,
      ios: `ConversationListView(items: rows, activeId: openId) { row in open(row.id) }`,
      compose: `ConversationList(items = rows, activeId = openId, onSelect = { open(it.id) })`,
    },
  ],

  ContactList: [
    {
      title: { en: "Address book (A–Z index)", zh: "通讯录（A-Z 索引）" },
      description: { en: "Grouped by pinyin/letter with a tappable side index; an empty list shows a placeholder automatically.", zh: "按拼音/字母分组，侧边索引条点击跳转；空列表自动显示占位。" },
      vue: `<FlareContactList :items="contacts" indexed @select="openContact" />`,
      flutter: `FlareContactList(items: contacts, indexed: true, onSelect: openContact)`,
      ios: `ContactListView(items: contacts, indexed: true) { openContact($0) }`,
      compose: `ContactList(items = contacts, indexed = true, onSelect = ::openContact)`,
    },
  ],

  CallView: [
    {
      title: { en: "In an active call", zh: "音视频通话中" },
      description: { en: "The video surface is host-injected (video slot / AnyView / videoContent); the control bar is built in and driven by RTC session state and duration.", zh: "视频画面由宿主注入（video 插槽 / AnyView / videoContent）；控制条内建，状态与时长由 RTC 会话驱动。" },
      vue: `<FlareCallView peer-name="Henry" mode="video" state="connected" duration-label="02:14" @hangup="hangup" @toggle-mute="toggleMute">
  <template #video><RtcRenderer :track="remoteTrack" /></template>
</FlareCallView>`,
      flutter: `FlareCallView(
  peerName: 'Henry', mode: FlareCallMode.video, state: FlareCallState.connected,
  durationLabel: '02:14', videoContent: RtcRenderer(track: remoteTrack),
  onHangup: hangup, onToggleMute: toggleMute,
)`,
      ios: `CallView(peerName: "Henry", mode: .video, state: .connected, durationLabel: "02:14",
        video: AnyView(RtcRenderer(track: remoteTrack)), onHangup: hangup)`,
      compose: `CallView(peerName = "Henry", mode = FlareCallMode.Video, state = FlareCallState.Connected,
     durationLabel = "02:14", videoContent = { RtcRenderer(remoteTrack) }, onHangup = ::hangup)`,
    },
  ],

  ProfilePanel: [
    {
      title: { en: "Personal center", zh: "个人中心" },
      description: { en: "Avatar / name / Flare ID + entry list (entries are customizable); tap the header to edit.", zh: "头像/名称/Flare ID + 入口列表（可自定义 entries）；点头部进编辑。" },
      vue: `<FlareProfilePanel :user="me" @edit="editProfile" @action="openEntry" />`,
      flutter: `FlareProfilePanel(user: me, onEdit: editProfile, onEntry: openEntry)`,
      ios: `ProfilePanelView(user: me, onEdit: editProfile, onEntry: openEntry)`,
      compose: `ProfilePanel(user = me, onEdit = ::editProfile, onEntry = ::openEntry)`,
    },
  ],

  Input: [
    {
      title: { en: "Multi-line + length limit", zh: "多行 + 字数限制" },
      description: { en: "A general input: single/multi-line, a maxLength counter, and one-tap clearable.", zh: "通用输入框：单/多行、maxLength 计数、clearable 一键清除。" },
      vue: `<FlareInput v-model="text" placeholder="介绍一下自己" multiline :max-length="60" />`,
      flutter: `FlareInput(controller: controller, placeholder: '介绍一下自己', multiline: true, maxLength: 60)`,
      ios: `InputView(text: $text, placeholder: "介绍一下自己", multiline: true, maxLength: 60)`,
      compose: `Input(value = text, onValueChange = { text = it }, placeholder = "介绍一下自己", multiline = true, maxLength = 60)`,
    },
  ],

  ResponsiveLayout: [
    {
      title: { en: "Responsive three-pane", zh: "自适应三栏" },
      description: { en: "Three columns on desktop (list+chat+detail), two on tablet, one on mobile — switching by activePane with a back affordance.", zh: "PC 三栏（列表+聊天+详情），平板双栏，手机单栏按 activePane 切换并显示返回。" },
      vue: `<FlareResponsiveLayout :has-detail="true" :active-pane="pane" @pane-change="p => pane = p">
  <template #list><FlareConversationList :items="rows" /></template>
  <template #chat><FlareMessageList v-bind="thread" /></template>
  <template #detail><FlareConversationDetails :conversation="conv" /></template>
</FlareResponsiveLayout>`,
      flutter: `FlareResponsiveLayout(
  activePane: pane,
  onPaneChange: (p) => setState(() => pane = p),
  list: FlareConversationList(items: rows),
  chat: FlareMessageList(messages: timeline, currentUserId: me.id),
  detail: FlareConversationDetails(conversation: conv),
)`,
      ios: `ResponsiveLayoutView(
  activePane: pane, onPaneChange: { pane = $0 },
  list: AnyView(ConversationListView(items: rows)),
  chat: AnyView(MessageListView(messages: timeline, currentUserId: me.id)),
  detail: AnyView(ConversationDetailsView(conversation: conv))
)`,
      compose: `ResponsiveLayout(
  activePane = pane,
  onPaneChange = { pane = it },
  list = { ConversationList(items = rows) },
  chat = { MessageList(messages = timeline, currentUserId = me.id) },
  detail = { ConversationDetails(conversation = conv) },
)`,
    },
  ],

  MetricTile: [
    {
      title: { en: "A row of dashboard numbers", zh: "仪表盘上的一排数字" },
      description: { en: "One tile per number, in a grid. The host passes the reading and the change since the last period, and says which direction is good news; a reading that was not collected is `null`, never 0.", zh: "一个数字一张卡，放进网格。宿主传读数和与上期相比的变化，并说明哪个方向是好消息；没采集到的读数传 `null`，不要传 0。" },
      vue: `<div class="overview">
  <FlareMetricTile :label="t('users.total')" :value="stats.users" :caption="quotaText" :delta="stats.usersDeltaPct" delta-unit="%" polarity="higher-is-better" />
  <FlareMetricTile :label="t('users.frozen')" :value="stats.frozen" :delta="stats.frozenDelta" polarity="lower-is-better" />
  <FlareMetricTile :label="t('messages.today')" :value="stats.messagesToday ?? null" :loading="pending" compact />
</div>`,
    },
  ],

  DataTable: [
    {
      title: { en: "A server-paged list with selection and a column chooser", zh: "服务端分页的列表，带多选与列设置" },
      description: { en: "The host owns the page: it fetches on every `update:pagination` / `update:sort`, passes the rows of that page back, keeps the selection across pages and persists the chosen columns. Cells render through `cell-<key>` slots; `batch` sits in the toolbar that appears with a selection.", zh: "页由宿主持有：每次 `update:pagination` / `update:sort` 都去取数，把那一页的行传回来，跨页保留选中项，并持久化选中的列。单元格用 `cell-<key>` 插槽渲染；`batch` 放进选中后出现的工具条。" },
      vue: `<FlareDataTable
  :label="t('users.title')"
  :columns="columns"
  :rows="page.rows"
  :loading="pending"
  :pagination="page.pagination"
  :sort="query.sort"
  selectable
  column-chooser
  v-model:selected-keys="selected"
  v-model:visible-columns="prefs.userColumns"
  @update:pagination="(next) => load({ ...query, page: next.page, pageSize: next.pageSize })"
  @update:sort="(sort) => load({ ...query, sort, page: 1 })"
  @row-click="(row) => router.push({ name: 'user', params: { id: row.id } })"
>
  <template #toolbar><FlareSearchBar v-model="keyword" @search="load" /></template>
  <template #cell-status="{ value }">{{ t(\`users.status.\${value}\`) }}</template>
  <template #row-actions="{ row }"><FlareButton variant="text" size="sm" :label="t('users.edit')" @click="edit(row)" /></template>
  <template #batch="{ selectedKeys, clear }"><FlareButton variant="danger" size="sm" :label="t('users.freeze')" @click="freeze(selectedKeys).then(clear)" /></template>
</FlareDataTable>`,
    },
    {
      title: { en: "A cursor-paged source that cannot count", zh: "游标分页、无法计数的数据源" },
      description: { en: "Leave out `total` and pass the server's `has_more` as `hasNext`. The table asks for page n ± 1; the host keeps the cursor of every page it visited, so going back needs no second query plan.", zh: "不传 `total`，把服务端的 `has_more` 作为 `hasNext`。表格只会请求第 n ± 1 页；宿主记住访问过的每一页的游标，返回上一页无需另一套查询。" },
      vue: `<FlareDataTable
  :label="t('messages.title')"
  :columns="columns"
  :rows="page.messages"
  :loading="pending"
  :pagination="{ page: cursors.length + 1, pageSize: 20, hasNext: page.has_more }"
  @update:pagination="(next) => (next.page > cursors.length + 1 ? forward(page.next_cursor) : back())"
/>`,
    },
  ],

  FilterBar: [
    {
      title: { en: "The query bar of a message search", zh: "消息检索的查询栏" },
      description: { en: "Every value lives in the host; the bar reports `search` (the key, or Enter in a one-line field) and `reset`. Rarely used conditions go in `more`; `moreActiveCount` tells the person how many of them hold a value while they are folded.", zh: "所有字段值都在宿主里；查询栏只上报 `search`（按键，或在单行文本框里回车）与 `reset`。不常用的条件放进 `more`；收起时 `moreActiveCount` 告诉对方其中几项已填。" },
      vue: `<FlareFilterBar
  :hint="t('messages.hint')"
  :loading="pending"
  :more-active-count="[query.senderId, query.channelId].filter(Boolean).length"
  v-model:expanded="moreOpen"
  @search="runSearch"
  @reset="resetQuery"
>
  <FlareFormField :label="t('messages.conversation')"><FlareInput v-model="query.conversationId" monospace clearable /></FlareFormField>
  <FlareFormField :label="t('messages.messageId')"><FlareInput v-model="query.messageId" monospace clearable /></FlareFormField>
  <template #more>
    <FlareFormField :label="t('messages.sender')"><FlareInput v-model="query.senderId" monospace clearable /></FlareFormField>
    <FlareFormField :label="t('messages.channel')"><FlareInput v-model="query.channelId" monospace clearable /></FlareFormField>
  </template>
  <template #actions><FlareButton variant="secondary" :label="t('common.export')" @click="exportRows" /></template>
</FlareFilterBar>`,
    },
  ],

  SchemaForm: [
    {
      title: { en: "A plugin's settings page", zh: "插件配置页" },
      description: { en: "The plugin declares the schema; the host owns the values and saves them. Every edit emits a new object, so the host can compare it with what it loaded and enable Save only when something changed.", zh: "插件声明 schema；值由宿主持有并负责保存。每次修改发出新对象，宿主可以与加载时的值比较，有改动才启用保存。" },
      vue: `<FlareSchemaForm
  v-model="settings"
  :schema="plugin.settingsSchema"
  :disabled="saving"
/>
<FlareButton :label="t('common.save')" :loading="saving" :disabled="!changed" @click="save" />`,
    },
  ],

  AuthShell: [
    {
      title: { en: "Sign-in page", zh: "登录页" },
      description: { en: "The shell provides the brand, outlined controls and spacing. Use the shared sign-in copy and bind the submit action to the host.", zh: "认证外壳提供品牌区、描边输入框和表单间距。登录页使用共享文案，提交由宿主处理。" },
      vue: `<FlareAuthShell
  :product="t('app.auth.brand.product')"
  :headline="t('app.auth.brand.headline')"
  :description="t('app.auth.brand.description')"
  :title="t('app.auth.title.login')"
  :subtitle="t('app.auth.subtitle.login')"
>
  <form @submit.prevent="submit">
    <FlareFormField :label="t('app.auth.account.label')" required>
      <FlareInput v-model="account" autocomplete="username" :placeholder="t('app.auth.account.placeholder')" enterkeyhint="next" @submit="focusPassword" />
    </FlareFormField>
    <FlareFormField :label="t('app.auth.password.label')" required>
      <FlareInput v-model="password" secure revealable autocomplete="current-password" :placeholder="t('app.auth.passwordPlaceholder')" @submit="submit" />
    </FlareFormField>
    <FlareButton type="submit" block :label="t('app.auth.submit.login')" :loading="busy" :disabled="!canSubmit" />
  </form>
  <template #footer>
    <span>{{ t('app.auth.createAccountPrompt') }}</span>
    <FlareButton variant="text" :label="t('app.auth.createAccount')" :disabled="busy" @click="openRegister" />
  </template>
</FlareAuthShell>`,
      flutter: `FlareAuthShell(
  product: strings.authBrandProduct,
  title: strings.authTitleLogin,
  subtitle: strings.authSubtitleLogin,
  headline: strings.authBrandHeadline,
  description: strings.authBrandDescription,
  child: SignInForm(onSubmit: submit),
)`,
      ios: `FlareAuthShell(
    product: strings.authBrandProduct,
    title: strings.authTitleLogin,
    subtitle: strings.authSubtitleLogin,
    headline: strings.authBrandHeadline,
    description: strings.authBrandDescription
) {
    SignInForm(onSubmit: submit)
}`,
      compose: `FlareAuthShell(
    product = strings.authBrandProduct,
    title = strings.authTitleLogin,
    subtitle = strings.authSubtitleLogin,
    headline = strings.authBrandHeadline,
    description = strings.authBrandDescription,
) {
    SignInForm(onSubmit = ::submit)
}`,
    },
  ],

  DescriptionList: [
    {
      title: { en: "A message's facts in a detail drawer", zh: "详情抽屉里一条消息的各项事实" },
      description: { en: "The host formats each value (dates, enums) and leaves an unknown one empty — the list says \"not set\". Identifiers copy; the host toasts the result. A line that is more than text renders through its `item-<key>` slot.", zh: "宿主格式化每个值（日期、枚举），未知的留空 —— 列表会显示「未设置」。标识符可复制，结果提示由宿主给。不只是文字的行用 `item-<key>` 插槽渲染。" },
      vue: `<FlareDrawer :open="Boolean(detail)" :title="t('messages.detail')" width="min(760px, 100vw)" @close="detail = null">
  <FlareDescriptionList
    :items="[
      { key: 'serverId', label: t('messages.serverId'), value: detail.server_id, monospace: true, copyable: true },
      { key: 'conversation', label: t('messages.conversation'), value: detail.conversation_id, monospace: true, copyable: true },
      { key: 'seq', label: t('messages.seq'), value: detail.conversation_seq },
      { key: 'sender', label: t('messages.sender'), value: detail.sender_name },
      { key: 'kind', label: t('messages.kind'), value: detail.content_kind },
      { key: 'createdAt', label: t('messages.createdAt'), value: dateTime(detail.created_at) },
    ]"
    @copy="(key, copied) => toast(copied ? t('common.copied') : t('common.copyFailed'))"
  >
    <template #item-kind="{ value }"><FlareTag :label="String(value)" /></template>
  </FlareDescriptionList>
</FlareDrawer>`,
    },
  ],

  CodeBlock: [
    {
      title: { en: "A raw payload, and the quick-start snippet", zh: "原始报文，以及快速开始代码" },
      description: { en: "The host formats the text and decides what may be shown; the block keeps it exactly as written, scrolls inside its own box and copies the whole text.", zh: "文本由宿主格式化，能展示什么也由宿主决定；代码块原样保留文本、在自己的框里滚动，并复制全文。" },
      vue: `<FlareCodeBlock language="JSON" :code="JSON.stringify(detail, null, 2)" @copy="(copied) => toast(copied ? t('common.copied') : t('common.copyFailed'))" />
<FlareCodeBlock language="TypeScript" :label="t('quickStart.init')" :code="initSnippet" wrap />`,
    },
  ],

  UnreadBadge: [
    {
      title: { en: "A tab's unread count, a muted row, a new-item dot", zh: "标签的未读数、免打扰的行、新内容圆点" },
      description: { en: "Pass the count the host keeps; above 99 it reads 99+ like every other count badge in the kit. `more` says the server counted only one page (Vue). `quiet` is the silenced conversation's look; `dot` marks something new with no number while the count is 0.", zh: "传入宿主持有的计数；超过 99 写 99+，与 Kit 里其他角标一致。`more` 表示服务端只数了一页（Vue）。`quiet` 是免打扰会话的样式；`dot` 在计数为 0 时用不带数字的圆点表示有新内容。" },
      vue: `<FlareUnreadBadge :count="moments.unreadTotal" :more="moments.unreadMore" />
<FlareUnreadBadge :count="row.unread" quiet />
<FlareUnreadBadge :count="0" dot />`,
      flutter: `FlareUnreadBadge(count: moments.unreadTotal)
FlareUnreadBadge(count: row.unread, quiet: true)
const FlareUnreadBadge(count: 0, dot: true)`,
    },
  ],

  ActivityList: [
    {
      title: { en: "Moments notifications, with paging in the footer", zh: "圈子互动通知，页脚里翻页" },
      description: { en: "Map the SDK's activity page to rows; the list keeps no read state. Bind `select` to open what a row is about (and mark it read); without it the rows are text. The footer holds a sentinel that `useFlareLoadMoreWhenVisible` watches, so the next page is asked for 400px before the end.", zh: "把 SDK 返回的互动通知页映射成行；列表不记已读。绑定 `select` 打开该行对应的内容（并标记已读）；不绑定时行只是文字。页脚放一个哨兵，由 `useFlareLoadMoreWhenVisible` 监视，离底部 400px 时请求下一页。" },
      vue: `<FlareActivityList :items="rows" :empty-text="t('moments.activityEmpty')" @select="openActivity">
  <template #footer><div ref="sentinel" /></template>
</FlareActivityList>

// script setup
const sentinel = ref(null);
useFlareLoadMoreWhenVisible(sentinel, loadNextPage, { enabled: () => hasMore.value && !loading.value });`,
      flutter: `FlareActivityList(
  items: rows,
  emptyText: strings.activityEmpty,
  onSelect: openActivity,
  footer: hasMore ? const FlareSkeleton() : null,
)`,
    },
  ],

  Tag: [
    {
      title: { en: "A status the host maps to a tone", zh: "宿主把状态映射成色调" },
      description: { en: "The words carry the meaning; the tone only repeats it. Map each server state to one tone in the host, and keep identifiers in the monospaced face.", zh: "含义由文字承载，色调只是重复它。在宿主里把每个服务端状态映射到一个色调；标识符用等宽字体。" },
      vue: `<FlareTag :label="t('users.status.' + user.status)" :tone="{ active: 'success', frozen: 'danger', pending: 'warning' }[user.status] ?? 'neutral'" />
<FlareTag :label="t('apps.online')" tone="success" dot />
<FlareTag :label="app.version" monospace />`,
    },
  ],

  DangerConfirm: [
    {
      title: { en: "A recorded console write: audit reason and typed name", zh: "被审计的控制台写操作：审计原因与输入名称" },
      description: { en: "`reason` holds the confirm key until a reason is given (within the server's UTF-8 limit); `confirmPhrase` until the target's code is typed. The presenter hands the reason to `action` and keeps it if the write fails.", zh: "`reason` 在填好原因（不超过服务端的 UTF-8 上限）之前锁住确认键；`confirmPhrase` 在输入目标代码之前锁住确认键。呈现器把原因交给 `action`，写入失败时保留已填内容。" },
      vue: `const confirm = useFlareConfirm();
await confirm({
  title: t('apps.delete.title'),
  description: t('apps.delete.consequence'),
  target: app.name,
  confirmText: t('apps.delete.action'),
  reason: { label: t('audit.reason'), placeholder: t('audit.reasonPlaceholder'), maxBytes: 512 },
  confirmPhrase: app.code,
  action: ({ reason }) => deleteApp(app.id, { auditReason: reason }),
});`,
    },
  ],

  PermissionPrompt: [
    {
      title: { en: "Asking for notifications at a moment the app picks", zh: "在应用自选的时机询问通知权限" },
      description: { en: "`softAsk` is the non-blocking invitation: notification copy of its own, no state chip, and Not now. Bind the push module's status as it is: `granted` draws nothing, `undetermined` offers Turn on notifications, `denied` offers Open Settings. The app remembers Not now per account; the kit never asks the system itself.", zh: "`softAsk` 是非阻断的轻询问：通知类有自己的文案，不画状态标签，关闭键为「以后再说」。推送模块的状态原样绑定：`granted` 不画，`undetermined` 给「开启通知」，`denied` 给「前往设置」。「以后再说」由应用按账号记住；Kit 从不自己向系统申请。" },
      vue: `<FlarePermissionPrompt
  kind="notifications"
  :state="push.permission"
  soft-ask
  compact
  @request="push.requestPermission()"
  @open-settings="push.openNotificationSettings()"
  @dismiss="rememberNotNow(account)"
/>`,
      flutter: `final choice = await FlarePermissionPrompt.show(
  context,
  kind: FlarePermissionKind.notifications,
  state: permissionState,
  softAsk: true,
);
switch (choice) {
  case FlarePermissionChoice.request:
    await push.requestPermission();
  case FlarePermissionChoice.openSettings:
    await push.openNotificationSettings();
  case FlarePermissionChoice.dismiss:
    await rememberNotNow(account);
  case null:
    break;
}`,
      compose: `PermissionPrompt(
  kind = FlarePermissionKind.Notifications,
  state = permissionState,
  softAsk = true,
  compact = true,
  onRequest = { notifications.request() },
  onOpenSettings = { notifications.openSettings() },
  onDismiss = { rememberNotNow(account) },
)`,
      ios: `PermissionPromptView(
  kind: .notifications,
  state: notifications.promptState,
  softAsk: true,
  compact: true,
  onRequest: { Task { await notifications.requestPermission() } },
  onOpenSettings: { notifications.openSettings() },
  onDismiss: { notifications.rememberNotNow() }
)`,
    },
  ],

  NotificationDeliverySettings: [
    {
      title: { en: "The notification section of a settings page", zh: "设置页里的通知分组" },
      description: { en: "Feed the push module's status and, on Android, the battery setting. The status row's action is the app's call: ask while the system can, otherwise open the system settings. The background row opens the kit's guide with the battery settings and any auto-start pages the app knows for this phone; a page without a label reads the kit's \"Auto-start settings\".", zh: "传入推送模块的状态，Android 上再传电池设置。状态行的动作由应用决定：系统还能询问就申请，否则打开系统设置。后台行打开 Kit 的引导，内有电池设置以及应用为这台手机准备的自启动入口；不传文案时显示 Kit 的「自启动管理」。" },
      vue: `<FlareNotificationDeliverySettings
  :status="push.status"
  @status-action="push.enableOrOpenSettings()"
/>`,
      flutter: `FlareNotificationDeliverySettings(
  status: notificationStatus,
  background: Platform.isAndroid ? backgroundDelivery : null,
  vendorActions: [
    if (hasAutoStart) FlareNotificationGuideAction(onSelect: push.openAutoStart),
  ],
  onStatusAction: push.enableOrOpenSettings,
  onOpenBatterySettings: push.openBatterySettings,
)`,
      compose: `NotificationDeliverySettings(
  status = access.status,
  background = access.background,
  vendorActions = if (access.vendorAutoStart) listOf(FlareNotificationGuideAction { notifications.openAutoStartSettings() }) else emptyList(),
  onStatusAction = { notifications.enable() },
  onOpenBatterySettings = { notifications.openBatterySettings() },
)`,
      ios: `NotificationDeliverySettingsView(
  status: notifications.status,
  onStatusAction: { Task { await notifications.openFromSettings() } }
)`,
    },
    {
      title: { en: "One settings list with the notification group inside", zh: "通知分组放进同一个设置列表" },
      description: { en: "A settings page drawn as one list takes the section form: the group arrives as one settings section with `select`, which runs the group's rows (the status action, or the background guide the component still presents) and returns false for every other row, so the page handles only its own.", zh: "整页是一个设置列表时用分组形态：这一组作为一个设置分组连同 `select` 交给页面，`select` 执行这一组的行（状态动作，或仍由组件呈现的后台引导），其它行返回 false，页面只处理自己的行。" },
      vue: `<FlareNotificationDeliverySettings :status="push.status" @status-action="push.enableOrOpenSettings()">
  <template #section="{ section, select }">
    <FlareSettingsList
      :sections="[general, section, about]"
      @select="(item) => select(item) || openPage(item)"
    />
  </template>
</FlareNotificationDeliverySettings>`,
      flutter: `FlareNotificationDeliverySettings(
  status: notificationStatus,
  background: Platform.isAndroid ? backgroundDelivery : null,
  onStatusAction: push.enableOrOpenSettings,
  onOpenBatterySettings: push.openBatterySettings,
  sectionBuilder: (context, notifications, select) => FlareSettingsList(
    sections: [general, notifications, about],
    onSelect: (item) {
      if (!select(item)) openPage(item);
    },
  ),
)`,
      compose: `NotificationDeliverySettings(
  status = access.status,
  background = access.background,
  onStatusAction = { notifications.enable() },
  onOpenBatterySettings = { notifications.openBatterySettings() },
) { section, select ->
  SettingsList(
    sections = listOf(general, section, about),
    onSelect = { if (!select(it)) openPage(it) },
  )
}`,
      ios: `NotificationDeliverySettingsView(
  status: notifications.status,
  onStatusAction: { Task { await notifications.openFromSettings() } }
) { section, select in
  SettingsListView(sections: [general, section, about], onSelect: { if !select($0) { openPage($0) } })
}`,
    },
  ],

  InAppNotificationHost: [
    {
      title: { en: "Banners for messages that arrive on another screen", zh: "停在别的页面时到达的消息横幅" },
      description: { en: "The app owns one presenter and feeds it from the engine: `notification.present` events whose surface is `inApp` become banners, `notification.clear` takes them away. The host shows one at a time at the top, replaces a banner of the same conversation in place, queues up to three others and dismisses each after 4 s (paused while it is pressed). The engine already decided whether the message alerts; the app only routes `open`.", zh: "应用持有一个呈现器，用引擎事件喂入：surface 为 `inApp` 的 `notification.present` 变成横幅，`notification.clear` 把它移走。宿主在顶部一次显示一条，同一会话的新横幅原位替换，其他会话最多排三条，每条 4 秒后收起（按住时暂停）。是否提醒已由引擎决定，应用只负责 `open` 的跳转。" },
      vue: `<script setup lang="ts">
const inApp = createFlareInAppNotifications();
sdk.on("notification.present", (n) => {
  if (n.surface === "inApp") inApp.present({ ...n, avatarUrl: avatars.of(n.conversationId) });
});
sdk.on("notification.clear", (c) => (c.all ? inApp.clearAll() : inApp.clear(c.collapseIds)));
</script>

<template>
  <FlareInAppNotificationHost :notifications="inApp" @open="(conversationId, messageId) => router.openChat(conversationId, messageId)" />
  <RouterView />
</template>`,
      flutter: `final inApp = FlareInAppNotifications();
sdk.notificationPresents
    .where((n) => n.surface == 'inApp')
    .listen((n) => inApp.present(FlareInAppNotification(
          collapseId: n.collapseId,
          conversationId: n.conversationId,
          messageId: n.messageId,
          title: n.title,
          body: n.body,
          count: n.count,
          channel: FlareInAppNotificationChannel.values.byName(n.channel),
        )));

MaterialApp(
  builder: (context, child) => FlareInAppNotificationHost(
    notifications: inApp,
    onOpen: (conversationId, messageId) => router.openChat(conversationId, messageId),
    child: child!,
  ),
)`,
      compose: `val inApp = remember { FlareInAppNotifications() }
LaunchedEffect(Unit) {
  sdk.notificationPresents.filter { it.surface == "inApp" }.collect { inApp.present(it.toBanner()) }
}
InAppNotificationHost(inApp, onOpen = { conversationId, messageId -> nav.openChat(conversationId, messageId) }) {
  AppNavHost()
}`,
      ios: `@StateObject private var inApp = FlareInAppNotifications()

var body: some View {
  InAppNotificationHost(notifications: inApp, onOpen: { conversationId, messageId in
    router.openChat(conversationId, messageId: messageId)
  }) {
    RootView()
  }
  .task { for await n in sdk.inAppPresentations { inApp.present(n.banner) } }
}`,
    },
  ],

  InAppNotificationBanner: [
    {
      title: { en: "One banner on its own", zh: "单独绘制一条横幅" },
      description: { en: "Hosts normally let InAppNotificationHost place the banner. Drawing it directly suits a preview or a custom container: `count` above one shows the kit's [3条], the mentions and urgent channels add their tag.", zh: "宿主通常交给 InAppNotificationHost 摆放横幅。预览或自定义容器里可以直接绘制：`count` 大于一时显示 Kit 的「[3条]」，mentions 与 urgent 频道带上自己的标签。" },
      vue: `<FlareInAppNotificationBanner
  :notification="{ collapseId: 'c:design', conversationId: 'design', title: '设计评审群', body: '李四：@你 确认一下配色', count: 3, channel: 'mentions' }"
  @open="(conversationId, messageId) => openChat(conversationId, messageId)"
  @dismiss="hide()"
/>`,
      flutter: `FlareInAppNotificationBanner(
  notification: const FlareInAppNotification(
    collapseId: 'c:design',
    conversationId: 'design',
    title: '设计评审群',
    body: '李四：@你 确认一下配色',
    count: 3,
    channel: FlareInAppNotificationChannel.mentions,
  ),
  onOpen: (conversationId, messageId) => openChat(conversationId),
  onDismiss: hide,
)`,
      compose: `InAppNotificationBanner(
  notification = FlareInAppNotification(
    collapseId = "c:design", conversationId = "design", title = "设计评审群",
    body = "李四：@你 确认一下配色", count = 3, channel = FlareInAppNotificationChannel.Mentions,
  ),
  onOpen = { conversationId, _ -> openChat(conversationId) },
  onDismiss = { hide() },
)`,
      ios: `InAppNotificationBannerView(
  notification: FlareInAppNotification(collapseId: "c:design", conversationId: "design", title: "设计评审群",
                                       body: "李四：@你 确认一下配色", count: 3, channel: .mentions),
  onOpen: { conversationId, _ in openChat(conversationId) },
  onDismiss: { hide() }
)`,
    },
  ],

  NotificationAlertSettings: [
    {
      title: { en: "Quiet hours, preview and other devices", zh: "勿扰时段、通知预览与多设备" },
      description: { en: "Bind the user notification settings the core SDK returns and write back what `change` reports. The value is the protocol's shape: minutes after midnight and weekday bits (0 every day). While the write is in flight, `disabled` keeps the rows still.", zh: "绑定核心 SDK 返回的用户级通知设置，把 `change` 报出的值写回。值与协议同形：零点后的分钟数与星期位（0 为每天）。写入进行中时用 `disabled` 让各行不接受操作。" },
      vue: `<FlareNotificationAlertSettings
  :value="prefs"
  :disabled="saving"
  @change="(next) => notifications.updateSettings(next)"
/>`,
      flutter: `FlareNotificationAlertSettings(
  value: prefs,
  disabled: saving,
  onChange: notifications.updateSettings,
)`,
      compose: `NotificationAlertSettings(
  value = prefs,
  disabled = saving,
  onChange = { notifications.updateSettings(it) },
)`,
      ios: `NotificationAlertSettingsView(
  value: prefs,
  disabled: saving,
  onChange: { next in Task { await notifications.updateSettings(next) } }
)`,
    },
    {
      title: { en: "In the same settings list as the delivery group", zh: "与送达分组放进同一个设置列表" },
      description: { en: "A settings page drawn as one list takes the section form: the three sections arrive with `select` and `toggle`, which run the group's rows and return false for every other row. It composes with NotificationDeliverySettings' section form, so one list holds both groups.", zh: "整页是一个设置列表时用分组形态：三个分组连同 `select` 与 `toggle` 交给页面，二者执行这一组的行，其它行返回 false。它与 NotificationDeliverySettings 的分组形态组合，一个列表放下两组。" },
      vue: `<FlareNotificationDeliverySettings :status="push.status" @status-action="push.enableOrOpenSettings()">
  <template #section="{ section: delivery, select: selectDelivery }">
    <FlareNotificationAlertSettings :value="prefs" @change="save">
      <template #sections="{ sections, select, toggle }">
        <FlareSettingsList
          :sections="[delivery, ...sections, about]"
          @select="(item) => selectDelivery(item) || select(item) || openPage(item)"
          @toggle="(item, on) => toggle(item, on) || setOwn(item, on)"
        />
      </template>
    </FlareNotificationAlertSettings>
  </template>
</FlareNotificationDeliverySettings>`,
      flutter: `FlareNotificationAlertSettings(
  value: prefs,
  onChange: save,
  sectionsBuilder: (context, alerts, select, toggle) => FlareSettingsList(
    sections: [general, ...alerts, about],
    onSelect: (item) {
      if (!select(item)) openPage(item);
    },
    onToggle: (item, on) {
      if (!toggle(item, on)) setOwn(item, on);
    },
  ),
)`,
      compose: `NotificationAlertSettings(value = prefs, onChange = { save(it) }) { alerts, select, toggle ->
  SettingsList(
    sections = listOf(general) + alerts + listOf(about),
    onSelect = { if (!select(it)) openPage(it) },
    onToggle = { item, on -> if (!toggle(item, on)) setOwn(item, on) },
  )
}`,
      ios: `NotificationAlertSettingsView(value: prefs, onChange: { save($0) }) { alerts, select, toggle in
  SettingsListView(sections: [general] + alerts + [about],
                   onToggle: { if !toggle($0, $1) { setOwn($0, $1) } },
                   onSelect: { if !select($0) { openPage($0) } })
}`,
    },
  ],

  PermissionTree: [
    {
      title: { en: "Editing a role's permissions", zh: "编辑一个角色的权限" },
      description: { en: "The catalogue comes from the host; the model is the leaf codes only — parents are derived — so what the tree holds is exactly what the role grants. Codes the current person may not grant are `disabledCodes`; a viewer gets `readonly`.", zh: "权限目录来自宿主；模型只有叶子权限码（父节点推导），树里的就是角色真正授予的。当前人无权授予的权限码放 `disabledCodes`；只读查看传 `readonly`。" },
      vue: `<FlarePermissionTree
  :label="t('roles.permissions')"
  :nodes="catalogue"
  v-model:checked-codes="draft.permissions"
  :disabled-codes="notGrantable"
  :readonly="!canEdit"
/>`,
    },
  ],

  ChartCard: [
    {
      title: { en: "Daily usage, bars or a line", zh: "每日用量，柱状或折线" },
      description: { en: "Map the host's rows to `{ label, value }` (format the dates yourself; a day that failed to collect is `null`, a gap). Controls go in `extra`, a note in `footer`; the plot's height is `--flare-chart-card-plot-height`.", zh: "把宿主的数据行映射成 `{ label, value }`（日期自己格式化；采集失败的那天传 `null`，画成缺口）。控件放 `extra`，说明放 `footer`；图表高度用 `--flare-chart-card-plot-height` 调。" },
      vue: `<FlareChartCard
  :title="t('usage.newUsers')"
  :description="t('usage.lastDays', { days: 30 })"
  :points="usage.series.map((row) => ({ label: shortDate(row.day), value: row.new_users }))"
  :kind="kind"
  :loading="pending"
>
  <template #extra><FlareSegmentedControl v-model="kindIndex" :options="kindLabels" /></template>
  <template #footer>{{ t('usage.collectedAt') }} {{ collectedAt }}</template>
</FlareChartCard>`,
    },
  ],
  PluginPage: [
    {
      title: { en: "A plugin's page (the wallet)", zh: "插件页面（钱包）" },
      description: { en: "The host reads the page with the core SDK (session.page) and passes its view, data included; loadMore asks for the merged next page and filter re-reads the first page. Every action arrives as the page action request, so it goes straight to invokePageAction.", zh: "宿主用核心 SDK 读页面（session.page），把带 data 的视图传进来；loadMore 请求合并好的下一页，filter 重读第一页。每个动作到达时就是页面动作请求，直接交给 invokePageAction。" },
      vue: `<FlarePluginPage
  :page="{ pluginId: 'flare.redpacket', page: 'flare.redpacket.wallet' }"
  :title="t('me.wallet')"
  back
  :view="page.view"
  :filters="page.filters"
  :loading="page.loading"
  :error="page.error"
  :refreshing="page.refreshing"
  :loading-more="page.loadingMore"
  :busy-action-id="page.busyActionId"
  :resolve-user="directory.user"
  :viewer-id="me.id"
  @back="router.back()"
  @refresh="page.reload()"
  @retry="page.reload()"
  @load-more="(cursor) => page.next(cursor)"
  @filter="(values) => page.reload(values)"
  @action="(id, request) => session.invokePageAction(request.page.pluginId, request.page.page, id, { ...request, userGesture: true })"
/>`,
    },
  ],
  PluginUpgradeNotice: [
    {
      title: { en: "A card this build cannot draw", zh: "当前版本画不了的卡片" },
      description: { en: "The host asks the engine whether a build at least minBuild is offered to this device and opens the update flow from the key. PluginView and PluginPage draw the card and page variants themselves; a \"+\" or Me entry shows the entry mark.", zh: "宿主向引擎查询本设备是否有不低于 minBuild 的版本，并从按钮打开更新流程。卡片与整页形态由 PluginView、PluginPage 自己画；「+」菜单与「我」页入口显示入口标记。" },
      vue: `<FlarePluginUpgradeNotice
  variant="page"
  :title="placeholder.title"
  :status="await sdk.invoke('update.plugin_upgrade_status', { minBuild: placeholder.minBuild })"
  :on-update="() => sdk.invoke('update.open_flow', {})"
/>`,
      flutter: `FlarePluginUpgradeNotice(
  variant: FlarePluginUpgradeVariant.page,
  title: placeholder.title,
  status: status, // update.plugin_upgrade_status({minBuild})
  onUpdate: () => sdk.invoke('update.open_flow', {}),
)`,
    },
  ],
};
