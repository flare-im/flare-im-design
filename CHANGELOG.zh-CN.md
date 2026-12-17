# 更新日志

## 2.0.0（未发布，发布阻塞）

这是目标 Stable 版本，不是已发布版本。包元数据继续保留 2.0.0-rc.1，全部发布门禁和必要审核完成前禁止提升版本。

### 设计系统与跨端组件

- **NotificationDeliverySettings（Vue）**：新增可选属性 `launchAtLogin`（`boolean | null`），给桌面宿主用：显示「开机时自动启动」开关（行 key `launchAtLogin`，行内说明「电脑开机后在后台接收消息」），切换时发 `launchAtLogin`，带新的值；null（默认，Web）不显示这一行。`#section` 插槽同时给出 `toggle(item, on)`，执行这个开关并返回该行是否属于这一组。新增文案 `notificationDeliverySettings.launchAtLogin`、`notificationDeliverySettings.launchAtLoginHint`，以及桌面宿主托盘菜单用的 `desktopTray.open` / `desktopTray.quit`（Kit 不画托盘）。只增不改。

- **NotificationDiagnostics（Vue、Flutter）**：「消息提醒检测」页的主体。宿主传入 `diagnostics.reach` 的结果（`FlareReachDiagnosis`：`status`、`level`、`checks`（`FlareReachCheck` 的 `id` / `status` / `value` / `action`）、`lastAlertAtMs`、`catchUpAlerts`）、自己处理的动作 id（`actions`）、`failed`、`exporting` 与 `exportOutcome`，接收 `action(id)`、`export`、`retry`。顶部横幅按 level 说明新消息由谁提醒，语气随诊断的 status；每项检查一行设置行（状态图标、标题、说明，宿主处理时带动作）；最后一节是最近一次系统通知、补提醒次数与复制。规则在 `flareNotificationDiagnostics` 及其辅助函数（Vue `./utils`），两端共跑新增的 `spec/notification-diagnostics-vectors.json`。文案：Vue `notificationDiagnostics.*`，Flutter `notificationDiagnostics*`（链路几种状态复用 `connection*`；`notificationDiagnostics.entry` 是设置页入口行）。SwiftUI 与 Compose 暂缓，进原生待办。

- 四端会话摘要读插件卡的 `pv`（Core 按卡片文档每种语言写的一行，`""` 是声明原文）：读者的语言精确匹配优先，其次同一语言，再其次 `""`，都没有时照旧显示 `d`。`spec/message-preview-vectors.json` 新增对应的 stored 用例。

- 四端图标库新增统计图表 `chart` 和礼物 `gift`，在契约顺序中分别位于第 112 和 113 位。

- **Web IM 应用对齐 Flutter：Vue 应用原先自己画的部件进 Kit**（Vue Kit 与契约；Flutter 已有）。
  - 新增 `UnreadBadge`（Vue / Flutter `FlareUnreadBadge`：`count`、`dot`、`quiet`、`maxCount`，Vue 另有 `more`，文字走 `flareCountBadgeText`）与 `ActivityList`（Vue / Flutter `FlareActivityList` 与 `FlareActivityItem`：`items`、`emptyText`，绑定时才有 `select`，`footer` 插槽）。
  - Vue `useFlareLoadMoreWhenVisible(target, onVisible, { rootMargin = "400px", enabled, root })`：用 IntersectionObserver 实现 Flutter 的「离底 400px 读下一页」；没有 IntersectionObserver 时什么都不做。
  - Vue `MessageList`：打开文件卡片主体时发出 `openFile(messageId)`（下载键与文件夹键仍是 `mediaAction`）；触摸侧滑回复（`swipeReply`，`flareSwipeReplyGesture` 读 `spec/swipe-reply-vectors.json`，行带 `touch-action: pan-y`）；只绑定 `swipeReply` 时菜单的「回复」也发出它，与 Flutter 一致。
  - Vue `MomentCard` 只有绑定 `like` / `comment` 时才提供点赞与评论，「···」后面什么都没有时不画；`MomentActionPopover` 新增 `canLike` / `canComment`（默认 true）。
  - Vue `Composer` 自己处理 `camera` 意图：`pickImages({ camera: true })`（Web 适配器为 `capture="environment"`），照片经 `files-drop` 交给宿主。
  - Vue `ConversationListContainer`：触摸下拉刷新、指针设备有刷新键（`refresh`、`refreshing`）；契约里仅 Flutter 的 `onRefresh` prop 改为 Vue 与 Flutter 共有的 `refresh` 事件。
  - Vue `ProfilePanel` 用设置列表的分组样式把每个分组的 `title` 画在卡片上方（`footer` 画在下方），与 Flutter、Compose 一致；有标题的卡片是以标题命名的组。
  - Vue `Avatar` 在宿主绑定 `@click` 时是按钮（对应 Flutter 的 `onTap`）：以 `ariaLabel` 或这个人命名、键盘可达、命中区达到触达区；不绑定时不变。

- **消息列表：对方的消息在四端都和聊天底色分得开**（Token 与四端 Kit）。
  - 原生三端的时间线铺的是 `bg.secondary`（#F7F8FA），对方气泡（#F1F2F5）在上面只有 1.05:1，同一个人连发的几条连成一片。四端现在都铺 `bg.primary`，和 Vue 原本一样（`--flare-component-chat-window-bg`）；`message.incoming.background` 加深一档：亮色 #ECEEF2、暗色 #2E323C（在底色上 1.16:1 与 1.22:1）。`spec/message-surface-vectors.json` 的 `palette.canvas` 写明底色和下限 1.15:1，原生三端按每个品牌、两种模式检查，网页端的气泡门禁在页面里实测。
  - 对方气泡的阴影四端都引用小阴影 token（`shadows.sm`）；原先 SwiftUI 是手写的晕影、Compose 是 2dp 投影、Flutter 没有。
  - 输入区顶部的分隔线（`border.primary`）四端都画，和 Vue 原本一样：时间线和手机形态的输入条现在是同一种底色，没有这条线时输入框看起来像时间线的一部分。
  - Forest 与 Sunset 亮色：`primaryText` 和 `text.link` 各调深一档（#166534 与 #9A3412；链接悬停 #14532D 与 #7C2D12），对方气泡加深后，里面的链接和 @ 提及仍有 4.5:1。Forest 原来就只有 4.48:1。
  - 跨端视觉契约新增 `MessageList.canvas`、`MessageBubble.incomingShadow` 与 `Composer.topEdge`。

- **消息列表：从消息上开始拖也能滚动，不满一屏的窗口自己补页**（四端 Kit）。
  - SwiftUI：iOS 18 起，每行上的右滑回复手势会让滚动视图的拖动起不来，手指落在消息上时列表不动，刚进会话的几秒里尤其常见。iOS 18 及以上，右滑改为 UIKit 拖动手势，只在以横向为主的拖动上开始（`FlareSwipeReply.claims`，与规则同一个 1.25 倍判据），并与滚动同时识别。Flutter 与 Compose 没有这个冲突；两端的测试现在从消息行上开始竖向拖动，并检查列表确实滚动了。
  - 放得下一屏、或只比一屏多出不到 160 点翻页距离的窗口，滚不到能请求更早消息的位置（放得下的根本没有滚动事件），于是首屏约一屏时永远不再加载。四端现在在这种窗口布局之后自己请求，直到超出这段距离或没有更多，每个窗口一次，带不回新行的一页不会再请求（`spec/message-list-paging-vectors.json` 的 `fill`）。被替换的窗口仍等读者先动。
  - Compose：新页落进滚不动的列表后，为保持阅读位置的那次回滚没有消耗任何距离，列表随即不再读取布局，下一页再也不会请求；另外某一端「已请求」的标记由一个可能晚于新页布局才运行的副作用清除，请求因此被挡掉。标记改为在组合提交时清除。
  - SwiftUI：首行到顶部的距离被夹到 0，新页落地后仍放得下一屏的窗口上报值不变；现在某一端加载结束后列表会再判断一次。

- **输入框：只剩发送键时它留在行尾**（四端 Kit）。
  - 没有提供任何工具键时（输入框菜单失败关闭，或宿主关掉了全部工具），手机形态的工具行把发送键单独摆在中间（SwiftUI、Flutter、Compose）或行首（Vue）。现在它和有工具时一样留在行尾。

- **SwiftUI：真机主线程栈不再溢出**（iOS Kit）。
  - `FlareStrings`（约一千个字段，约 16 KB）与 `FlareBrandTheme`（约 1.3 KB）被每个组件经 `@Environment` 读取，而 `@Environment` 按值内联存放：一屏嵌套的组件超过了真机 1 MB 的主线程栈（模拟器是 8 MB），Debug 构建在登录页和打开会话时闪退。
  - 两者改为引用存储、写时复制。`FlareStrings` 只占一个指针：字段在 `FlareStringsTable` 里，经动态成员读写，`strings.send`、`strings.send = "Send"` 与初始化写法都不变；在 `extension FlareStrings` 里引用字段要写 `self.send`。`FlareBrandTheme` 仍有 `name`、`light`、`dark`，两套色板放在引用后面。

- **通知送达：轻询问与送达设置**（契约与四端 Kit）。
  - `PermissionPrompt` 新增 `softAsk`：宿主在自选时机展示的非阻断询问。不画状态标签，关闭键为「以后再说」；通知类有自己的文案：系统还能询问时为「开启通知」，被关闭后为「前往设置」并说明在哪里打开。只在 undetermined 或 denied 时出现。
  - 权限状态新增 `granted`，提示什么都不画，宿主可原样绑定平台状态。`permissionActions` 对它不给关闭键；`permissionPromptShows(state, softAsk)` 判断是否绘制，原生三端另有 `defaultPermissionSoftAskCopy`。
  - 提示的面板形态：Vue 与 Compose 用 `presentation="sheet"`（Vue 另有 `open`），SwiftUI 用 `.flarePermissionPrompt(isPresented:kind:state:softAsk:…)`，Flutter 用 `FlarePermissionPrompt.show(context, …)`，结果为 `FlarePermissionChoice`。SwiftUI、Flutter 与 Compose 上按键后面板先关闭，面板消失后宿主才收到选择，系统权限弹窗独占屏幕；Compose 的面板提示自行关闭，仍在组合中也不再出现。Flutter 的 `dismissText` 改为可选，缺省取词表。
  - 新组件 `NotificationDeliverySettings`（Vue、Flutter `FlareNotificationDeliverySettings`，SwiftUI `NotificationDeliverySettingsView`，Compose `NotificationDeliverySettings`）：「新消息通知」行（已开启、已关闭、未开启；`statusAction`），传了 `background` 时还有「后台接收消息」行（不受限制、已优化、受限制），其引导在 kit 底部弹层里给出电池设置（`openBatterySettings`）和宿主提供的自启动入口（`vendorActions`，宿主不给文案时显示「自启动管理」）。
  - 分组形态把这一组放进本身就是一个列表的设置页（Vue `#section`，Flutter `sectionBuilder`，SwiftUI 与 Compose `sectionContent`）：设置页拿到作为一个设置分组的这一组和 `select`，后者执行这一组的行，设置页自己的行仍归它处理。
  - 设置分组新增 `footer`，四端都画在卡片下方。
  - 仅 Compose：`NotificationDeliverySettings` 新增常驻连接开关（`residentMode`、`onResidentModeChange`；行 `residentConnection`「后台保持连接」，说明在标题下方），开关打开且电池使用不是不受限制时还有「关闭电池优化」行（`residentBattery`，执行 `onOpenBatterySettings`）。宿主只在没有配置推送通道的构建里传 `residentMode`。分组形态的 `select` 会翻转这个开关，所以设置页的开关事件也先交给 `select`。Compose 的 `SettingsItem` 新增 `description`，画在标签下方。其他端都不需要：只有 Android 有常驻连接模式。
  - 文案进统一词表，中英都有。

- **应用内新消息横幅与个人通知偏好**（契约与四端 Kit）。
  - 新组件 `InAppNotificationBanner`（Vue、Flutter `FlareInAppNotificationBanner`，SwiftUI `InAppNotificationBannerView`，Compose `InAppNotificationBanner`）：应用开着、停在别的页面时到达新消息的顶部横幅。头像或首字、标题与单行省略的正文，多于一条时显示 Kit 的「[3条]」/「[3 messages]」，mentions（「[有人@我]」）与 urgent（「[加急]」）频道带标签和强调色。轻点上报 `open(conversationId, messageId)`；向上轻扫、关闭键或 Escape 上报 `dismiss`。辅助技术把它读作一个带关闭操作的按钮。
  - 新组件 `InAppNotificationHost`（Vue、Flutter `FlareInAppNotificationHost`，SwiftUI 与 Compose `InAppNotificationHost`）及其呈现器（Vue 为 `./composables` 的 `createFlareInAppNotifications()`，Flutter、SwiftUI、Compose 为 `FlareInAppNotifications`）。应用把引擎的 `notification.present`（surface 为 `inApp`）与 `notification.clear` 送进呈现器；宿主在顶部居中一次显示一条，合并键相同的原位替换，其他最多排三条（超出时先丢最早排队的），每条 4 秒后收起，按住（Web 上还有悬停与聚焦）时停止计时。每条横幅播报一次；减少动态效果时淡入淡出而不滑动。原生端读屏运行时横幅一直保留到被关闭（Compose 遵循系统推荐的无障碍超时）。
  - 新组件 `NotificationAlertSettings`（Vue、Flutter `FlareNotificationAlertSettings`，SwiftUI `NotificationAlertSettingsView`，Compose `NotificationAlertSettings`）：勿扰时段（开关、开始时间、不晚于开始时显示为次日的结束时间、重复、@我照常提醒）、通知预览（发送者和内容、仅发送者、不显示）与其他设备活跃时的提醒方式（稍后提醒、立即提醒、只更新角标），每组带说明。接收与协议同形的值（`FlareNotificationAlertPreferences`），经 `change` 报出完整的新值；`disabled` 让宿主保存时各行不接受操作，已经打开的选择面板照常完成。与 NotificationDeliverySettings 一样有分组形态（Vue `#sections`，Flutter `sectionsBuilder`，SwiftUI 与 Compose `sectionContent`），其 `select` 与 `toggle` 执行这一组的行。它是独立组件：NotificationPreferences 仍是宿主定义的开关列表。
  - 选择器取自 Kit：时间打开 TimePicker 的面板（Flutter 新增 `FlareTimePicker.show(context, value:, title:, minuteStep:)`；Vue、SwiftUI、Compose 在内部共用该面板），星期打开至少保留一天的开关面板，两个选项打开竖排 RadioGroup 的面板。
  - 规则在 `spec/in-app-notification-vectors.json` 与 `spec/notification-alert-vectors.json`，四端共跑。文案进统一词表，中英都有（`inAppNotificationCount` 与 `quietHoursNextDay` 为新增的函数字段）。

- **FlarePluginBundleHost**（Vue）：插件 Web 包的宿主（设计 8.4 到 8.6）。iframe 只给 `sandbox="allow-scripts allow-forms"`，在 iframe（按 `event.source` 核对）与宿主桥之间搬信封并带上宿主自己记录的最近手势，绘制引擎交给宿主的 `ui.*` 请求（提示、确认、标题、高度、关闭、跳转、确认后打开 https 外链、写剪贴板），卸载或 `pagehide` 时结束会话。桥发来 `close` 时结束页面，容器回落到声明式变体。桥错误码与宿主提示有中英文案（`pluginBundle.*`）。规则与工具：`FLARE_PLUGIN_BUNDLE_SANDBOX`、`flarePluginBundleMessage`、`flarePluginBundleExternalUrl`、`flarePluginBridgeErrorKey`。
- **FlarePluginBundleHost**（Compose）与普通视图 **FlarePluginBundleView**（`PluginBundleHost.kt`，设计 8.4 到 8.8）：插件 Web 包在自己的源 `https://{pluginKey}.plugin.flare.invalid/` 上的 WebView 里运行。`shouldInterceptRequest` 只对 `plugin_bundle_open` 列出的文件的 GET 请求从引擎缓存出文件，带 CSP 与 `Access-Control-Allow-Origin: *`，其余一律 403。桥是只对本源生效的 `WebViewCompat.addWebMessageListener("flareBridge")`（不用 `addJavascriptInterface`）；关闭文件与内容访问、DOM 存储、第三方 Cookie、新窗口、权限请求、JS 对话框与下载。宿主用 Kit 组件画 `ui.*` 与 `clipboard.write`，把自己记录的最近触摸作为手势交给引擎；切后台暂停，30 秒后或收到内存警告销毁，回来时重新打开；渲染进程崩溃给出重新加载，第三次、打开失败或引擎关闭会话（`FlarePluginBundleEvents.dispatch`）时回落到声明式变体。`FlarePluginBundleRuntime.profile` 只在 Android System WebView 111+ 且支持消息监听时报 `bundleRuntime`（D-17）。新增依赖 `androidx.webkit:webkit:1.15.0`；Android 补上 SwiftUI 已有的 `pluginBundle*`、`pluginBridgeError*` 文案字段。
- **FlarePluginBundleHost**（SwiftUI）、控制器 **FlarePluginBundleHostController** 与 UIKit 的 **FlarePluginBundleHostViewController**（`PluginBundleHost.swift`，设计 8.4 到 8.8）：插件 Web 包在 `flare-plugin://{pluginKey}/` 上的 WKWebView 里运行。`WKURLSchemeHandler` 只按 `plugin_bundle_open` 列出的文件从引擎缓存出文件，带 CSP 与 `Access-Control-Allow-Origin: *`，其余一律 403；数据存储不持久化。桥是页面 content world 里的 `WKScriptMessageHandlerWithReply`「flareBridge」，拒绝其他框架与源；事件经 `window.__flareBridgeDeliver` 送入。离开入口的导航、新窗口、下载、媒体采集一律拒绝。宿主用 Kit 反馈画 `ui.*` 与 `clipboard.write`，把自己记录的触摸作为手势交给引擎；切后台 30 秒后或收到内存警告销毁，回来时重新打开；崩溃给出重新加载，第三次（`FlarePluginBundleCrashLedger`）、打开失败或引擎关闭会话（`FlarePluginBundleEvents.receive`）时回落。`FlarePluginBundleRuntime.current` 从 iOS 16 起报 `bundleRuntime`（D-17）。Flutter 插件的 iOS 平台视图嵌的就是这个 UIKit 控制器。
- **FlarePluginBundleHost**（Flutter），`packages/flutter-im-ui/packages/` 下的联邦插件 `flare_plugin_bundle_host`（设计 8.4 到 8.8，D-14）：以平台视图嵌入上面的 Android、iOS 原生宿主，不用 `webview_flutter`。`flare_plugin_bundle_host_android`（默认实现）嵌 `FlarePluginBundleView`；`flare_plugin_bundle_host_ios`（Swift Package Manager，iOS 16）嵌 `FlarePluginBundleHostViewController`，最低版本到 iOS 16 的应用自行加入。引擎调用经 `flare_plugin_bundle_host` 通道回到 Dart，由应用的核心 SDK 执行（`FlarePluginBundleBindings.install`，只放行六个 `plugin_bundle_*` 路由）；`FlarePluginBundleRuntime.profile` 只在有原生宿主且达到下限（Android 8 且 WebView 111+、iOS 16）时报 `bundleRuntime`（D-17）；`FlarePluginBundleEvents.dispatch` 转交事件 7004；`FlarePluginBundlePrefetch` 在 Wi-Fi 下空闲 10 秒后预取入口包。Android 上打开中、崩溃状态和宿主请求由 Dart 用 Flutter Kit 画（`FlareEmptyState`、`FlareToast`、`FlareDangerConfirm`），iOS 上由原生宿主画。Kit 的 `pubspec.yaml` 成为包含这三个包的 pub workspace；Flutter 补上 `pluginBundle*`、`pluginBridgeError*` 文案字段。
- **SwiftUI 全屏呈现器**（`docs/components/full-screen.md`）：`FullScreenView` 配 `.flareFullScreen(isPresented:)` 与 `.flareFullScreen(item:)`，用于相机、证件拍摄、媒体查看等占满整屏的任务。内容自带操作区；Kit 画底色（`.surface` 或媒体 `.stage`）、淡入淡出、命名图层、可关闭时响应 Escape，并像其他浮层一样进反馈栈。iOS 示例应用的证件拍摄改用它，不再直接用 `fullScreenCover`。
- **资源包折进四端 Kit**（更新中心的 L2 层）。
  - Vue `applyFlareResourceOverlay(packs)`（`./i18n`、包根）接收 `update.get_resources` 的结果：文案走 `registerFlareMessages`，颜色写 CSS 变量和 Naive 主题，表情进运行时目录。Flutter、SwiftUI、Compose 构造 `FlareResourceOverlay`，文案和颜色走现有的 scope、environment 或 CompositionLocal。
  - 规则在 `spec/resource-overlay-vectors.json`，四端共跑：文案和颜色必须已存在，占位符必须一致，只开放 `colors`、`dark`，表情只新增，图片地址必须 https。
  - Vue 翻译现在跟随 `registerFlareMessages`，首屏后才到的文案能换到已挂载的组件上。Flutter `FlareStrings.copyWith` 补上 `report`，原来会把它重置。Compose 表情和贴纸注册的 `staticPreviewBytes` 改为可选，和 SwiftUI 一致。
  - `strings/build.mjs` 同时写出原生三端的资源键。
  - 宿主自己的词表经 `stringValues` 按同一套规则取词条，原生三端都已公开。Flutter `FlareTheme` 新增 `darkColors`，资源包的颜色在子树自己换明暗时也跟着走。

- **更新中心的三个组件：UpdatePrompt、ProgressBar、VersionPanel**（契约与四端 Kit）。
  - 新组件 `UpdatePrompt`（Vue、Flutter `FlareUpdatePrompt`，SwiftUI `UpdatePromptView`，Compose `UpdatePrompt`）接收 `update://state` 的内容，三种形态分别是 kit 的底部弹层、模态框和铺满窗口的 Screen 页面。七个阶段：提供更新、计费网络确认、下载、校验、等待重启、安装、失败。强制时没有关闭按钮、稍后和跳过，`canContinueReadOnly` 为 true 时才有「继续浏览」；读屏 `polite`，强制时 `assertive`。Flutter 用 `FlareUpdatePromptPresenter`、SwiftUI 用 `.flareUpdatePrompt(isPresented:prompt:)` 显示。
  - 新组件 `ProgressBar`：通用线性进度条，`value`（0 到 1）、`indeterminate`、`tone`，向读屏提供百分比；减少动态效果时不确定状态静止显示。
  - 新组件 `VersionPanel`：「关于」页版本区，沿用设置列表的行：版本、构建号、渠道和检查更新行。
  - 组件不依赖 SDK，只收普通属性。规则在 `spec/update-prompt-vectors.json`，四端共跑；文案进统一词表，中英都有。
  - Vue `FlareModal` 新增 `fullscreen`，Flutter `FlareModal.show` 新增 `fullscreen`，SwiftUI `SettingsListView` 新增 `scrollable`。
  - `ConnectionNotice` 的 upgradeRequired 按钮由「去更新」改为「立即更新」（英文 Update now）。
  - 设置行新增红点：`FlareSettingsItem.badge` 为 `true` 时在箭头左侧画红点，读屏随行读出，开关行不画。Vue 的 `badge` 原来是数字计数角标，现在是 `boolean | number`，数字的含义不变；原生三端是布尔值，默认 false。
  - `UpdatePrompt` 新增 `reason`（`UpdateStatus.blockReason`）：强制提示的 offer 阶段用它代替固定文案，为空时保留固定文案。计费确认、等待重启和失败阶段保留各自文案，因为它们说明下一步怎么做。规则在同一张表里。
  - Vue 导出 `readStoredLocale()`，读取用户在 App 内选定的语言，宿主不再直接读 Kit 的存储键。
  - Vue `FlareIconButton`、`FlareActionItem` 新增 `dot`，默认 false，画法同设置行红点。
- `FlareCallDevicePicker`（Vue、Flutter）在没有选中设备的分组里重新画出 `placeholder`，未传时取词条；此前只声明没有读取。Flutter 回拨确认补上英文（`callRecordConfirmCallBack`），它此前不在 `strings/en.json` 里。
- **AccessDiagnostics：网络与线路诊断页**（契约与四端 Kit）。
  - 新组件 `AccessDiagnostics`（Vue `FlareAccessDiagnostics`、Flutter `FlareAccessDiagnostics`、SwiftUI `AccessDiagnosticsView`、Compose `AccessDiagnostics`）接收 `access.getStatus` 与 `access.listAccessPoints` 的结果，画出当前线路、按区域分组的线路列表与恢复工具（立即刷新、导入恢复链接、复制诊断）。
  - 三种状态：正常、恢复中（服务暂时不可用，恢复工具移到最上面）、有告警（accessPointMismatch、清单过期）。延迟按整数毫秒分级：低于 150 ms 良好，高于 400 ms 较差。
  - 组件不依赖 SDK，也不碰剪贴板：动作由宿主执行，结果的 `outcome` / `code` 回填后由 Kit 决定文案。规则在 `spec/access-diagnostics-vectors.json`，四端共跑。
- **ConnectionNotice：由核心 SDK 连接状态驱动的统一连接横幅**（契约与四端 Kit；破坏性变更）。
  - 新组件 `ConnectionNotice`（Vue `FlareConnectionNotice`、Flutter `FlareConnectionNotice`、SwiftUI `ConnectionNoticeView`、Compose `ConnectionNotice`）接收 `status`（`connection://status` 事件：`phase` 取 idle、connecting、syncing、online、switching、reconnecting、waitingForNetwork、serviceUnavailable、actionRequired，以及 `quality`、`progress`、`nextRetryAt`、`attempt`、`reason`、`developmentMode`），上报 `retry`、`signIn`、`update`、`diagnose`；宿主处理对应动作时才画出按钮。
  - 何时显示什么由 Kit 决定：syncing 持续满 1 秒、switching 持续满 2 秒才显示（在此之前已显示的横幅保持原内容），重连横幅至少显示 1.5 秒并倒计时到下次尝试、提供「立即重试」，actionRequired 按原因提供「重新登录」（kicked、expired）或「立即更新」（upgradeRequired），开发模式在任何阶段都显示角标。`spec/connection-notice-vectors.json`（23 组时间脚本）由四端的 `FlareConnectionNoticeTracker` 共跑。
  - `reason` 按 SDK 上报的字符串原样接收（switching 也带原因：failure、drain、failback、manual、manifest），核心 SDK 的状态可以不经转换直接传入；Vue 的类型为 `FlareConnectionActionReason | (string & {})`。只有 actionRequired 读它：kicked、expired、upgradeRequired、appUnavailable 有对应文案，其它值或缺省按 expired。
  - 直接删除、不留别名：Vue `connectionNotice()` 与 `FlareConnectionNotice` / `FlareConnectionRecovery` 类型，Flutter 与 Compose 的 `flareConnectionNotice`，SwiftUI 的 `FlareConnectionNotice.resolve`，阶段 connected、offline、disconnected、kicked、expired，以及文案 `connectionOffline`、`connectionDisconnected`、`connectionDisconnectedReason`、`connectionReconnect`（Vue 的 `connection.offline`、`disconnected`、`disconnectedReason`、`reconnect`）。`FlareConnectionRefresh` 改读新阶段（`spec/reconnect-refresh-vectors.json`，19 组）：上线后除 online 以外的阶段都算中断，actionRequired 与会话之后的 idle 表示会话结束。
- **「+」面板在手机上分页、在桌面上滚动**（契约与四端 Kit）。
  - `ComposerActionPanel` 新增 `formFactor`（缺省 `mobile`，或 `desktop`）与 `rows`（手机 2、桌面 3）：手机横向分页，每页 rows × 列数，带页码点；桌面最多显示三行，其余在面板内滚动。Vue 的 `ComposerMoreSurface` 原来在所有设备上 8 个一页，列表一变就跳回第一页；分页现在由面板自己负责，Vue `EnhancedComposer` 新增 `formFactor`（缺省 `desktop`）。Flutter 的 composer 宽布局时传 `desktop`。
  - 新列表按 id 做差异更新：读者停在原来那一页（页数变少时夹到最后一页），新出现的项淡入 150 毫秒（减少动态效果时不做）。原生端的页码点只作指示，读屏通过分页容器翻页；Vue 的页码点是名为「第 N 页」的按钮。
  - 菜单为空时 composer 不显示「+」（原来画成禁用，Vue 还会打开一个「暂无可用内容」的空面板），打开着的面板在菜单变空时收起，草稿保留。
- Console 管理页（`./admin`）：`FlareAdminList` 新增 `layout="content"`，不是列表的页面沿用同一查询栏、提示和工具栏，正文走 `content` 插槽，没有列设置，工具栏为空时不画；新增 `FlareAdminFormGrid`，把表单项排成至多 2（或 1、3）列，容器变窄逐级退到一列，`data-flare-span="full"` 占满整行；`FlareAdminModal` 新增 `size`（`small` 480、`medium` 560 缺省、`large` 720、`wide` 920，显式 `width` 优先）；`FlareAdminForm` 里相邻的 `FlareAdminSection` 之间画分隔线（`docs/admin-naive-form.md`、`docs/admin-naive-list.md`）。
- `@flare-im/vue-ui/admin` 新增 `FlareAdminChecklist` 与 `FlareAdminHeatGrid`：只读的发布前检查清单，把通过、未通过和未知分开；按行列展示读数的表格，缺数据的格子显示「暂无数据」而不是 0。admin 入口同时导出 `FlareDescriptionList` 与 `FlareMetricTile`。
- **`FlareAdminSortableList`**（Vue，`@flare-im/vue-ui/admin`）：控制台的可排序列表，拖动行首手柄、在手柄上按 Alt+↑ / Alt+↓，或用行菜单（上移、下移、移到最前）调整顺序。每次移动发出整份列表（`update:items`）并播报新位置；`item`、`trailing` 插槽放行内容与行尾控件（`docs/admin-sortable-list.md`）。文案在 `sortableList.*`；图标 shim 新增 `ReorderTwoOutline` → Lucide `GripVertical` 作手柄。
- **四端消息列表都告诉宿主读者是否在底部**（契约与四端 Kit）。
  - Vue 已有 `atBottomChange`，三个原生 Kit 新增 `onAtBottomChange`（Compose `(Boolean) -> Unit`，SwiftUI `(Bool) -> Void`，Flutter `ValueChanged<bool>`，缺省不传），规则同一份：`spec/message-list-paging-vectors.json` 的 `atBottom`（18 例）。时间线末尾低于视口底部不超过 80 个逻辑像素（含等于）就算在底部；回答变化时回调，每个会话第一次布局后回调一次。说的是当前窗口的底部，不管窗口是否接在最新。
  - 宿主没经读者要求就整体换掉的窗口、定位，立即回答 false 并保持，直到读者自己移动列表、列表替读者回到最新一行（新消息键、读者自己的消息追加在末尾）、读者要的最新窗口到了或窗口被清空；列表把窗口摆在最新一行、定位落在末尾附近，都不算读者到了底部。Vue 原来在列表每次自己滚到底后都发出 true，包括围绕某条消息打开窗口时那一次；空列表一次也不发。
  - 三个原生 app 原来各自判断（Android 用 `!listState.canScrollForward`，Flutter 读滚动位置并照抄 Kit 的 80，iOS 恒为在底部，读者往上翻看历史时来的新消息照样标已读）；迁移说明 §4zb 写了改接回调的做法。
- **整体换掉的窗口是新窗口，定位让读者停在定位的那一行**（契约与四端 Kit）。
  - 四端消息列表新增 `windowId`（核心时间线视图的 `viewId`，缺省为空）。名字从一个换成另一个、读者要的最新窗口到了、或者没有共同的行，就是整体替换（`spec/message-list-paging-vectors.json` 的 `windows`，17 例）。新窗口在最新一行打开，作废旧窗口的前插锚点；读者自己移动之前，列表不自动请求，替换本身引起的滚动不算读者的。Vue 原来在点了引用、引用随旧行移除时，滚动位置被留在 0（Chromium 的焦点修正在旧行已删时给尺寸容器里的时间线做了一次布局），列表当成读者到了顶部，自动往旧。
  - 定位接管阅读位置：定位之前记下的锚点作废；读者移动之前，落下来的一页让定位的那一行留在中间，列表自己的动作（Vue 高度变化时贴底）不把读者带走。Vue 原来在滚动途中落下往旧的一页时，目标行带着高亮却在视口外，现在落在中间。Compose 的 `scrollToMessage` 在列表接管滚动时回答 true，不再抛出。
  - `locateAfterReplace`（8 例）由 Vue 组件测试（替换后滚动位置在 0 与在末尾各跑一遍）、Flutter 组件测试、Compose 与 SwiftUI 的阅读位置模型逐条核对，Compose 另在设备上跑。
- **计数角标能表达「还有更多」**（契约与四端 Kit）。
  - 导航的计数角标新增 `more`，筛选标签新增 `badgeMore`，缺省都为 false（Vue `FlareNavigationBadge.more`，Compose 与 SwiftUI `FlareApplicationNavigationBadge.more`，Flutter `FlareNavigationBadge.more`；四端 `FlareFilterTabOption.badgeMore`）；Vue 设置行新增 `FlareSettingsItem.badgeMore`。
  - `flareCountBadgeText(count, more)`：`more` 或超过 99 时写 99+，否则写数字；`flareCountBadgeDrawn(count, more)`：数字大于 0 或 `more`。筛选标签的角标超过 99 时也写 99+（原来写原数，100 及以上照写）；Vue 的筛选标签与设置行不再画 0 以下的数。宿主仍在 `more` 时交一个大于 99 的数的，照样显示 99+。
  - `spec/count-badge-vectors.json` 收录 14 例，四端都跑，Vue 另在三个组件上逐例核对。
- **引用不再显示发送者的 id**（契约与四端 Kit）。
  - `flareQuoteSenderText`：引用带投影名字时写它，否则写名字，再否则写 id 对应的无名的人：「用户 9876」/ "User 9876"，没有 id 时「未知用户」/ "Unknown user"。原来 Vue 没有名字时显示 `quotedSenderId`，三个原生端不画发送者一行。
  - Vue 读引用的 `quotedSender`（`FlareDisplayName`）、`quotedSenderName`、`quotedSenderId`；原生 `FlareReplyTarget` 新增可选的 `senderId` 与 `sender`，气泡里的引用与输入框上方的回复条都读它们，Kit 自己的回复目标构造函数会填 `senderId`。
  - `spec/display-name-vectors.json` 新增 `quoteSender` 组 14 例，中英两种语言，四端都跑，Vue 另在 `QuoteView` 上逐例核对。
- **四端都能直接读IM SDK 的地点**：Vue `flareLocationPlaceFrom`，Compose `FlareLocationPlace.fromMap` / `fromJson`，SwiftUI `FlareLocationPlace(json:)`，Flutter `FlareLocationPlace.fromJson` 读 `GeoPlace` 的一行（`lat` / `lng`，或 `latitude` / `longitude`），坐标不合法时为空；`spec/location-vectors.json` 新增 `placeFrom` 组 19 例。
- **消息列表能往新翻页、能回到最新**（契约与四端 Kit）。
  - 四端消息列表新增 `hasNewer`、`loadingNewer`、`newerError` 与两个意图：往新加载（Vue `load-newer`，原生 `onLoadNewer`）、回到最新（Vue `jump-to-latest`，原生 `onJumpToLatest`）。全部缺省为关：一个都不传的列表不画往新的一端、从不请求往新，浮动键只有原来的新消息键。
  - 脱离最新的窗口（`hasNewer`，即围绕某条消息打开的窗口）在时间线下方画往新的一端，规则与往旧一端相同：加载中只显示转圈，否则显示错误与加载或重试按钮。它显示不带计数的 `ScrollToLatest`，点了发出回到最新；宿主换上的最新窗口打开在最新一条。往这个窗口里读进更新的一页时，读者留在正在读的行上，即使这一页以自己的消息结尾。
  - 四端都在距任一边 160 个逻辑像素以内自动请求下一页；原来 Compose 与 SwiftUI 只有加载更早的按钮，Vue 在 72 px 以内才请求。失败后只有重试按钮会请求。加载中一端只显示转圈；原来三个原生端还同时显示上一次的错误。
  - `spec/message-list-paging-vectors.json` 收录每一端画什么、什么时候请求、回到最新键什么时候出现与点了做什么，四端都跑。原生 `FlareStrings` 新增 `messageListLoadNewer`；Vue 新增 `chat.loadNewer`、`chat.loadingNewer`（`docs/message-list-paging.md`）。
- **定位可以围绕目标打开窗口**（契约与四端 Kit）。
  - `flareLocateMessageAround`（Vue、Flutter、Compose）与 `FlareLocate.runAround`（SwiftUI）先问列表，再调一次宿主的 `openAround(anchor)`——它回答列表画这条消息用的锚点键，或什么都不回答——然后让列表画一遍、用这个键再问，最多六次；列表自己滚到这一行并标记。`FlareLocateAnchor` 带消息 id，知道时也带 seq。
  - `spec/locate-orchestration-vectors.json` 新增 `around` 组，13 条脚本化 run，连宿主调用次数、问的次数与每次问的 id 一起对，四端都跑。逐页往上翻的 `flareLocateMessage` / `FlareLocate.run` 保留到五个 app 切到时间线视图之后。
- **投影出来的名字四端读成同一段文字**（契约与四端 Kit）。
  - `FlareDisplayName` 就是核心 SDK 的 `DisplayName`，wire 为 camelCase：`named`（`text`、`source`）、`members`（`names`、`total`）、`unnamed`（`entity`、`idTail`），配 `FlareDisplayNameSource` 与 `FlareDisplayNameEntity`。`flareDisplayNameText(name, strings)` 把它写成文字：有名字照原文；成员拼接（「张三、李四」），成员多于名字数加本人时加后缀，两种语言各按自己的读法计数：中文「等 N 人」的 N 是含本人的总数（「张三、李四、王五等 12 人」），英文「and N others」的 N 是名字以外、不含本人的其他成员（「and 8 others」，1 时为「and 1 other」）；无名的人「用户 9876」，没有 id 末四位时「未知用户」；未命名群「群聊」，系统会话「系统通知」，其余类型为 AI 助手、客服、频道、广播、临时会话。
  - 原生 `FlareStrings` 新增 `displayNameUser(idTail)`、`displayNameUnknownUser`、`displayNameGroup`、`displayNameSystem`、`displayNameAi`、`displayNameCustomer`、`displayNameChannel`、`displayNameBroadcast`、`displayNameTemp`、`displayNameSeparator`、`displayNameMembersMore(names, total, others)`，中文默认值与英文预设都有；Vue 在 zh-CN、en-US 新增 `displayName.*`。
  - 读 wire 遇到不认识的值不失败：不认识的 `entity` 按 `person` 读，不认识的 `kind`（或缺 `text` 的 `named`）读作「未知用户」/「Unknown user」。Vue 新增 `flareDisplayNameFrom(value)` 做同样的整理；SwiftUI 新增 `FlareDisplayName(json:)`，按 `Codable` 的规则读宿主已解码的 JSON（SDK 桥上的字典），只有没有值时为 nil。
  - `flareIdTail(id)`：id 去首尾空白后的末 4 个 Unicode 标量（不按 UTF-16 码元，也不按字形簇）。四端 `flarePluginFallbackName`（原生 `PluginViewFormat.fallbackName`）改为调用它，首尾有空白或以 emoji 结尾的 id 各端截出来不再不一样。
  - `spec/display-name-vectors.json` 收录 id 末四位与每种形态的中英文字，四端都跑。组件属性仍是字符串，宿主在接线处调用 `flareDisplayNameText`（`docs/display-names.md`）。
- **位置卡不再画空白行**（契约与四端 Kit）。
  - 地图下方按 `cardLines` 画：地点名 / 地址、地点名 / 坐标、地址 / 坐标、只有坐标、只有本地化的「位置」（`locationCardPlace`，Vue `location.place`）。原来没有地点名时四端都画一行空白粗体。纯函数为 `flareLocationCardLines`（Vue、Flutter）与 `FlareLocationFormat.cardLines`（SwiftUI、Compose）。
  - 坐标恰为 0, 0 视为没有坐标：没有链接、没有坐标行，选点器也不能发出它。`spec/location-vectors.json` 的 `links.integer-zero` 改为 null，与 `webMapUrl` 一致；`label` 新增 `label-zero-zero`。
  - 四端卡片地图区都是 264 × 132（`cardMap`），SwiftUI 与 Compose 原来画成 120 高。IM SDK 按两倍请求卡片静态图。
- **没有服务端文案的群系统消息四端都能说清**（契约与四端 Kit）。
  - 事件名以IM 服务端写的 `SystemContent.event_kind` 为准。新增 `group.profile_updated`（改群名，带事件参数里的新群名：群名称已改为「周末徒步群」，参数里没有名字时为「群名称已更新」）、`group.member_roles_changed`、`group.muted` 与 `group.unmuted`（开启、解除全员禁言）。群公告的事件名是 `group.announcement`，Kit 原来写成服务端从不发的 `group.announcement_updated`，没有文案的公告消息读成「[系统消息]」。去掉没人发的 `group.member_removed` 别名，服务端发的是 `group.member_kicked`。
  - 原生 `FlareStrings` 新增 `systemEventGroupProfileUpdated`、`systemEventGroupProfileUpdatedNamed(name)`、`systemEventGroupMemberRolesChanged`、`systemEventGroupMuted`、`systemEventGroupUnmuted`；Vue `systemEvent.group.*` 补齐同一组事件，`announcement_updated` / `member_removed` 改为 `announcement`，带名字的写法在 `systemEventNamed.group.profile_updated`。
  - `spec/message-preview-vectors.json` 的 `stored` 给每个新事件加带 `fb` 与不带 `fb` 两条用例，服务端文案仍然优先。四端都跑。
  - Vue 时间线的 `SystemView`、`NotificationView` 按读者语言读摘要 token；原来不管宿主是什么语言都读中文。
- **群管理入口只跟宿主的权限答案走**（契约与四端 Kit）。
  - `FlareGroupDetailModel` 去掉 `canManage`、`isOwner`，改收 `capabilities`（`canManageInfo`、`canManageJoinSettings`、`canManageJoinRequests`、`canInvite`、`canDissolve`）与按成员 id 的 `memberActions`（`canRemove`、`canMute`、`canChangeRole`、`canTransferOwner`）。每个设置行、改名与公告编辑、添加成员格、解散都经 `groupManagementEntries` 对应到一项能力；成员面板只画该成员条目允许的动作（`groupDetailMemberActions`），没有条目的成员不打开面板。
  - 以前群主和所有管理员不看权限位，都能看到对除群主外每个成员的设管理员、禁言、移出，以及进群方式、入群申请、邀请链接；服务端对只有部分权限位的管理员会拒绝其中大部分，对管理员之间的操作一律拒绝。
  - `MemberRoleSheet` 去掉 `viewerRole` 与身份等级规则，改收该成员的 `actions`；`GroupPermissionMatrix` 用 `capabilities` 代替 `canManage`（进群方式看 `canManageJoinSettings`，四个开关看 `canManageInfo`）。Vue 与 Flutter 应用层未被使用的旧 `FlareGroupCapabilities` 删除，这个名字归本契约。
  - 共用用例在 `spec/group-management-vectors.json`，四端都跑。
- **没有可加载地址的图片、视频、语音如实说明**（四端 Kit）。
  - 宿主拿不到图片、视频或语音的地址时，时间线仍按这类消息画：它的图标加「图片暂时无法加载」等文字（原生 `FlareStrings` 的 `mediaUnavailableImage` / `Video` / `Audio`，Vue 的 `mediaMessage.unavailable*`），不可点击。原生宿主按媒体的线上类型传 `FlareGenericContent`；Vue 在地址解析为空时画。
  - 此前 SwiftUI 与 Flutter 把这类消息都画成「不支持的消息类型」，Compose 对语音如此、对图片和视频只画一个空框，Vue 画一个不能播放的播放器。
  - Flutter `FlareUnknownMessage` 的提示、标题与诊断标签在宿主不传时取 `FlareStrings`，原来是写死的中文。
- **核心存的消息摘要四端读法一致**（契约与四端 Kit）。
  - `spec/message-preview-vectors.json` 新增 `stored`：核心在会话行、引用和搜索结果上存的不是消息本身，而是摘要 token（`{"k":"im.preview.image"}`，flare-im-core-sdk `preview_storage.rs`）。表里每条 token 都与核心序列化的结果逐字一致，并给出中英文读法，四端共跑。
  - SwiftUI 与 Compose 新增 `flareStoredPreviewText(raw, strings, locale, systemEventText)`，规则与 Vue 的 `displayTextFromStoredPreview`、Flutter 的 `flareStoredPreviewText` 相同。宿主自己解 token 时只认 `fb` / `t` / `body` / `title` / `d`，图片、语音、文件、位置、表情及引用这些消息时，会话行是空的。
  - 没有自带文字的系统消息按事件键取 Kit 的文案（原生 `FlareStrings` 的 `systemEvent*`、Vue 的 `systemEvent.*`），宿主给了名称时先用宿主的。
  - Flutter 从错误的字段读表情 token 的包键，并把话题读成「消息」；Vue 遇到没有文字的 token（空正文、不认识的类型）会显示原始 JSON。两者都按表改正。Flutter `FlareStrings` 新增 `previewThread`。
- **打开着的指针菜单在宿主作废快照后自己重新预读**（契约、Flutter 与 SwiftUI）。
  - 宿主作废了打开着的右键菜单那条消息的快照（消息被置顶、撤回、发送有了结果、连接变化，或快照放久了）并重画列表时，菜单显示「正在读取…」，列表自己对这条消息调用 `prefetch`：快照回来前只请求一次，宿主期间重画多少次都不重复。此前 Flutter 的菜单会一直停在「正在读取…」，除非宿主自己再读一次。
  - 重新预读是 Kit 的职责，宿主只负责作废不再作数的快照并回应 `prefetch`。MessageList `menu` 契约、`FlareMessageMenuSource` 与消息操作 recipe 都写明了。
    - Flutter：`FlareMessageList` 在打开着的指针菜单没有条目时请求。
    - SwiftUI：macOS 上「正在读取…」在打开着的菜单里出现时本来就会请求，现在由托管窗口测试锁住。
    - Vue 没有「正在读取…」也没有 prefetch，快照为 null 时打开着的菜单按 Kit 自己的规则，现在有测试锁住；Compose 没有指针菜单。
- **通话记录卡片与通话页一致性**（契约与四端 Kit）。新增 `CallRecordCard`（Vue / Flutter `FlareCallRecordCard`、SwiftUI `CallRecordCardView`、Compose `CallRecordCard`）：媒体图标、一行按查看者视角的状态、媒体名称，以及「加入」（进行中的群通话，`canJoin`）或「回拨」（已结束的单聊，`canCallBack`）；`disabled` 去掉操作，`busy` 显示处理中。规则是新的共享向量 `spec/call-record-vectors.json`（状态、被叫未接的危险色、操作、mm:ss / h:mm:ss 时长），四端共跑；中英文案（Vue `callRecord.*`，原生 `FlareStrings` 的 `callRecord*` 与 `strings/en.json`）。1:1 `CallView` 在 Flutter、SwiftUI、Compose 上支持最小化（`onMinimize`，宿主传入才绘制）。**破坏性**：Flutter `FlareGroupCallView.state` 与 Compose `GroupCallView(state:)` 改为 `FlareCallState` 枚举，不再接受字符串。
- **已读名单分页状态、函数式文案的英文、「我」页内置项副标题与合并转发条目文字**（契约、Vue 与 Compose；SwiftUI 与 Flutter 按同一份表跟进）。`spec/read-receipt-list-vectors.json`：已读名单不带界面的分页状态——打开即两栏各取第一页，按栏翻页，整张名单的状态，换消息时丢弃在途结果（Vue `useFlareReadReceiptList`、Compose `rememberFlareReadReceiptListState`；宿主只给一个取页函数）。`strings/en-formats.json`：FlareStrings 每个函数式字段在给定参数下的中英文（含单复数），Compose 英文预设已全部覆盖。`flareMeMenuSections` 按项 id 给内置项副标题，与插件项相同（`spec/me-menu-vectors.json` builtin-summaries）。合并转发条目的 `plainText` 是核心给的可读文字，按正文摘要的读法画；抽屉里没有名字的发送者头像画「?」（`spec/message-forward-vectors.json` senderInitials）。
- **已读名单分页、渲染器拿到发送者、红包已退回、币种小数位、「我」页菜单、合并转发记录与复数**（契约、Vue 与 Compose；SwiftUI 与 Flutter 按同一份向量跟进）。`spec/read-receipt-vectors.json`：ReadReceiptSheet 标签数字只取宿主传的摘要人数（`readCount` / `unreadCount`），不取已取到的名单长度；整张名单的 `state`（读取中、失败可 `retry`、不可查看）；两栏各自分页（`readHasMore` / `unreadHasMore`、`loadingMore`、`loadMoreFailed`、`loadMore(column)`）；宽度随容器，放进 Kit 面板时不画外壳并声明自带标题，fill 模式下标题不重复。自定义渲染器拿到 `senderId` 与 `senderName`。RedPacketOpenSheet 新增 `refunded`；RedPacketComposer 新增 `currencyExponent`（0 / 2 / 3 位小数，`flareRedPacketAmountMinor` 用整数运算换算最小单位）。`flareMeMenuSections(menu, labels, summaries)` 把IM SDK 的 `features.meMenu` 变成设置分组（`spec/me-menu-vectors.json`）。图标注册表追加 `wallet`（109 个），不认识的图标名四端都画 `plugin` 字形，不再画问号（`flareIconNameOrFallback`）。Compose 画合并转发记录（`FlareForwardContent`，`spec/message-forward-vectors.json`，形态同 Vue ForwardView）。计数文案按 CLDR 复数取形态（`spec/plural-vectors.json`：Vue 消息值 `{one, other}` 由 `Intl.PluralRules` 选，原生 `<field>One` 字段按共享规则表选），英文写「1 vote」。choices 块不再画 total（它只是百分比的分母），「N 票」只用于选项。Compose 插件卡片的 ⋯ 键贴在标题行尾。Vue 导出 `useFlareContentSelection`。不兼容改动：Vue `flarePluginEntryGroupHeader` 的第二个参数改为 `(count) => string`。
- **消息表面、元信息位置、回执与分组成为共享契约；插件卡片脱离气泡；红包第五版与插件页面宿主**（契约与四端 Kit；Flutter 另有 `reply` 与桌面右键 `contextMenu(message, position)`，Compose 有 `avatarTap`，SwiftUI 的 MessageList 接收 `contextMenu` 菜单模型）。新增 `spec/message-surface-vectors.json`、`spec/message-meta-placement-vectors.json`、`spec/message-receipt-vectors.json`、`spec/message-grouping-vectors.json`，扩充 `spec/plugin-view-vectors.json`（⋯ 菜单、分组名单、七种不可用原因、只读副本）与 `spec/red-packet-vectors.json`（卡片不显示金额、角标与「给 某某」、已退回、浮层入口、按 `currencyExponent` 格式化金额、按 `viewerRole` 的详情）。新组件 `PluginPage`。不兼容改动（无别名）：渲染器登记 `bare` 改为 `surface`，`MessageStatusState` 删除 delivered 与 retrying，`FlareRedPacketCard` 删除 `amount` / `kindLabel`，`FlareRedPacketDetail` 改收 `details`。
- **插件页面读取数据并发出页面动作；徽标与多选上限**（契约与 Vue；原生三端按同一份向量跟进）。
  - `spec/plugin-view-vectors.json` 新增徽标、多选上限与插件页面的规则，以及 `maxSelections`、`pageViews`、`pageActions`、`pagePaging`、`pageFilters` 五段。
  - `PluginPage` 接收 `page: {pluginId, page}` 与带 `data` 的视图。页面里执行的每个动作都发出页面动作请求 `{page, data?, row?, selection?, formValues?}`，宿主原样交给 `invokePageAction`。
  - 页面上的 rows 四端都画成列表：徽标与第一格、其余单元格、动作键。同一个 key 只画一次，rows 随页面分页。
  - rows 块的 select 筛选画成 FilterTabs，`filters` 由宿主持有，选择时发出 `filter(values)`。
  - 不可用的页面显示原因，并保留宿主标题。
  - entries 与 rows 带 `badge {text, tone}`，用 Kit 标签画。
  - 带 `maxSelections` 的多选在草稿选满后禁用其余选项，并显示「最多选 {n} 项」。
  - 不兼容改动：删除 `PluginPage.openDetail`，因为页面视图没有详情。
  - 四端都已实现。刷新结束也会忘掉已请求的游标；只有发起动作的那一行转圈。
  - FilterTabs 四端新增 `enabled`；filled 胶囊保持画出来的尺寸，命中区补到 `layout.touchTarget`。Vue 越过胶囊而行不变高，原生给每个胶囊一个触达区大小的格子。
- `FlareAuthShell`（四端）与 `FlareSchemaForm`（Vue）补上契约（`spec/components.json` 的 AuthShell、SchemaForm），并有文档页与预览；两者早已导出，五个 flare-im 应用的登录页都在用 `FlareAuthShell`，API 不变。删除 Flutter `FlareStaticAssetImage`：`FlareStaticImage` 接管选择器卡片与行内表情后它就没有使用者，冻结素材首帧改用 `FlareStaticImage(image: AssetImage(path, package: …))`。Flutter 位置消息的默认地图链接经平台模块（`flareTargetPlatform`）取平台，Compose 浮层窗口的状态栏调用移进 `FlarePlatform.kt`，组件不再自己读平台或 API 级别。
- 新增 `FlareFilterBar`（查询条件栏）、`FlareDescriptionList`（描述列表）、`FlareCodeBlock`（代码块）与 `FlareTag`（标签），`FlareDataTable` 支持游标分页，`FlareDangerConfirm` 支持审计原因与输入确认，`FlareStatusBanner` 支持可关闭的通知（仅 Vue，原生端 N/A：没有原生 App 提供管理控制台，契约 `notes` 里写明）。补齐控制台剩余的 kit 缺口（SaaS v4 R5-3）：查询栏、详情抽屉、原始报文、状态列、Core 游标检索与需审计的写操作都能用 kit 组合。查询条件栏把带标签的字段放进按自身宽度换行的网格，查询 / 重置在最后一行末尾，不常用的字段收进「更多条件」并在键上写出其中几项已填（`moreActiveCount`、`v-model:expanded`）；单行文本框里回车上报 `search`，自己处理回车的控件（展开的组合框、输入法组字、多行文本框、按钮）保留它；它是具名 `search` 地标而不是 `<form>`，`actions` 里宿主的键不会误提交。描述列表是真正的 `<dl>`，1–4 列按自身宽度收拢（标签在旁或在上），空值显示「未设置」（屏幕上是横线，0 是值），可用 `item-<key>` 自绘某一行，标识符可复制（`copy(key, copied)`）。代码块把报文或代码原样放进限高、具名、可聚焦的滚动框，带复制键（`copy(copied)`），不做语法高亮。标签沿用 `FlareTone` 语义色调，文字色写在该色调 6% 的底上，单测按浏览器实际绘制的整数通道值计算，各品牌明暗模式都 ≥4.5:1（最低 4.64:1；8% 时浅色警告标签实绘只有 4.49:1，由 axe 扫描发现）。`FlareDataTablePagination.total` 改为可选：不传即游标分页 —— 只显示页码，上一页 / 下一页每次一页，下一页由新增的 `hasNext` 决定，`aria-rowcount="-1"`。`FlareDangerConfirm` 与 `useFlareConfirm` 新增 `reason`（`FlareConfirmReason`：label、placeholder、hint、`maxLength`、按 UTF-8 计的 `maxBytes`、`optional`）与 `confirmPhrase`；两者满足前确认键不可用，`confirm` 上报 `{ reason }`（`FlareConfirmInput`），呈现器把它交给 `action`，失败时保留已输入内容；每个确认请求带 `id`，被替换的对话框从空白开始。`FlareStatusBanner` 新增 `title`（正文上方加粗的主题）与 `dismissible`（48 px 关闭键，名称取组件库的「关闭」，上报 `dismiss`），控制台按级别显示的平台公告即可用状态条；不传时渲染不变。`FlareNavigationItem` 新增 `href`：`FlareAdaptiveNavigation` 把它画成真正的链接，普通点击仍上报 `navigate`（并拦下默认跳转），Cmd / Ctrl / Shift 或中键点击交给浏览器，控制台保留「在新标签页打开」；禁用项仍是按钮；`href` 先过新增的 `safeNavigationHref`（`./contracts`：同源路径、`#…`、`?…` 原样保留，其余必须是 `safeExternalUrl` 接受的显式 http/https，`//host`、`/\host` 与裸词一律拒绝并退回按钮），并登记在 `spec/security-boundary.json` 的自跳转组件里。新增组件令牌 `--flare-component-description-list-label-width`、`--flare-component-filter-bar-field-min-width`、`--flare-component-code-block-max-height`；Vue 词条 `filterBar.*`、`descriptionList.*`、`codeBlock.*`、`dataTable.pageOnly` / `rangeOpen`、`dangerConfirm.reasonTooLong` / `phraseLabel`。新组件都有文档页与在线 demo，DangerConfirm demo 增加了审计确认。
- 新增 `FlareDataTable`（数据表格）与 `FlarePermissionTree`（权限树）（仅 Vue，原生端 N/A：没有原生 App 提供管理控制台，契约 `notes` 里写明）。表格把宿主的行放进真正的 `<table>`（显式 table 角色）并只上报意图：可排序表头依次升序、降序、回到宿主顺序（`update:sort`）；上下页与每页条数发 `update:pagination`；表头三态复选框选中本页并保留其他页的 key（`selectedKeys`），选中不为空时出现批量工具条，它是一个上下文层（Escape、平台返回与组件库返回控件都会清空），宿主的动作放 `batch` 插槽；列设置（指针设备上是浮层、手机上是底部面板）把 `visibleColumns` 交给宿主持久化，且不会隐藏最后一列；单元格用 `cell-<key>` 插槽、`row-actions` 加操作列、`toolbar` 是栏的前部、`empty` 替换空态；`density` 分舒适 / 紧凑，`stickyHeader` 把表头钉在表格自己的滚动盒里。容器窄于 600px 时行堆叠成带标签的行，表头留给辅助技术，排序移到菜单。权限树只接叶子权限码（`checkedCodes`），父节点推导为全选 / 半选 / 未选；切换分组会勾选或清空其未禁用的叶子（`disabledCodes` 保持原样）；搜索保留匹配项的祖先（强制展开）与后代；是单一 tab 停留点的 WAI-ARIA 树（方向键遍历与折叠，空格 / 回车切换），`readonly` 显示仅可查看提示，一千个节点每次变化仍只遍历一次。新增类型 `FlareDataTableColumn`、`FlareDataTablePagination`、`FlareDataTableSort`、`FlarePermissionNode`；新增组件令牌 `--flare-component-data-table-row-height` / `-row-height-compact` / `-max-height` 与 `--flare-component-permission-tree-row-height`；Vue 词条 `dataTable.*` / `permissionTree.*`。两者都有文档页与在线 demo。
- 新增 `FlareMetricTile`（指标卡）与 `FlareChartCard`（图表卡片）（仅 Vue，原生端 N/A：没有原生 App 提供数据看板，契约 `notes` 里写明）。纯 SVG、只用组件库 token，不依赖图表库；空数据、单点、全零、缺数据（`null` 画成缺口或横线，不是 0）都写进契约；图表是 `role="img"`，名称是数值摘要，每个读数另有只给读屏的数据表；序列用各语气的文字色，因为填充色在暗色卡片上对比度只有 1.80–2.66:1。
- 图片、视频、文件下载后，下载键变成「在文件夹中显示」（四端）：保存状态 idle / failed → 下载键，downloading → 进度，已保存 → 文件夹键；宿主发现文件被删后传回 idle，键回到下载，再下载又是文件夹。文件卡片右侧固定这个键，图片预览、图库与视频播放器右上角的键跟随列表实时状态。Vue 宿主用 `useMessageMediaSaves` 接整条流程。
- 收发两侧的消息时间都显示在右侧（四端）：媒体下方贴右边缘，气泡内在右下角；正文仍在发送方一侧。
- 原生视频消息：时长未知时不再显示「00:00」，播放键改为半透明圆盘，默认 240×135。
- **浮层收为三件套：BottomSheet、Modal、Drawer**（四端）。短任务用 BottomSheet，`presentation` 默认 `auto`：手机形态是底部面板，其它形态把同一份内容交给新组件 **Modal**，打开时判定一次；长驻的次级内容（详情、设置栈、资料编辑）宽布局用新组件 **Drawer**、手机上是页面；全局搜索手机上是整页、其它形态是定高的 Modal。符号：Vue `FlareModal` / `FlareDrawer`（及 `FlareDrawerPlacement`）、Flutter `FlareModal` / `FlareDrawer`（`show`、`showAdaptive`）、iOS `ModalView` + `.flareModal` / `DrawerView` + `.flareDrawer`、Compose `Modal` / `Drawer`。形态判据由 kit 给出：Flutter `flareCapabilitiesOf(context)`、iOS `EnvironmentValues.flareCompactOverlays`、Compose `flareCompactOverlays()`。每个浮层都是有名称的模态对话框（标题 → `label` → 新增的 `drawerLabel` / `modalLabel` 兜底），忙碌时锁住关闭，遮罩用新令牌 `colors.scrim`。
- **破坏性（枚举）：`FlareSheetPresentation` 删除 `dialog` 与 `drawer`**（四端），只剩 `auto | sheet`。居中框用 Modal，侧边面板用 Drawer。Vue 的 `.flare-sheet--dialog` / `--drawer` 样式删除；三种面都是 `role="dialog"`，带 `data-flare-presentation` 与共用遮罩类 `flare-overlay-scrim`。
- **破坏性：Flutter 公开的对话框类并入 `FlareModal`**（无别名）：`actions` → `footer`、`content` → `child`、`maxWidth` → `width`、`title` 改为字符串、`contentScrollable` → `scrollable`；原 `show` → `FlareModal.show(framed:)`，原 `prompt` → `FlareBottomSheet.prompt`。`FlareBottomSheet.show` 新增 `titleHidden`、`dismissible`、`busy`、`maxHeight`，默认 auto（宽度 600 及以上是 Modal）；`FlareDangerConfirm.show` 遵循 auto，按钮文案取 FlareStrings；`FlareSearchPanel` 新增 `autofocus` 与 `layout`。
- iOS `flareBottomSheet` 新增 `isPresented:` 重载与 `titleHidden`、`presentation`、`dismissible`、`size`（`.fitted` / `.large`）、`maxHeight`；`FlareLayerDismissDisabledKey` / `.flareLayerDismissDisabled(_:)` 在忙碌时锁住浮层；`FlareFeedback` 的确认与提示输入、`FormSheetView` 遵循 auto，不再固定 medium 档位；`FlareGroupDetailView` 的子步骤改为 kit 面板，不再用系统 alert 与 confirmationDialog。Modal 与 Drawer 在 iOS 16.4+ 是透明全屏覆盖层加 kit 遮罩，更低版本与 macOS 回退为系统面板。
- Compose `BottomSheet` 新增 `titleHidden`、`maxHeight`、`presentation`（默认 Auto），内容拿到有界约束并自己负责滚动；`FormDialog` 新增 `presentation`；`DangerConfirm` 改由 `BottomSheet(Auto)` 承载，不再是 Material3 `AlertDialog`；浮层窗口关闭窗口 dim、改画 `colors.scrim`；toast 画在最上层浮层窗口里；`CommandPalette` 宽度按令牌夹紧；`FlareGroupDetail` 的 Material3 面板与 alert 改为 kit 浮层。
- Vue 浮层焦点：初始焦点跳过标头控件（`data-flare-overlay-chrome`）落在内容里，焦点在面外时正向 Tab 拉回面内，关闭与卸载时焦点还给打开它的元素。底部面板的离场动画恢复播放，减少动态效果时遮罩也不淡入淡出，顶部圆角改为 `radius-2xl`、最大宽度改为气泡最大宽度令牌；命令面板背景改读 `colors.scrim`；合并转发查看器改用 `FlareDrawer`；`responsive.css` 里按窗口改写 sheet-width / sheet-height 的两处死代码删除（`--flare-component-sheet-dialog-width` 仍生效，现由 FlareModal 读取）。

- Vue、Flutter、Compose、SwiftUI 通过契约和生成链路共享语义 Token、六套品牌主题及明暗模式。
- 可选 AppKit、Workspace 和响应式布局消费公开组件，不绑定具体 SDK。
- 原生消息分发器统一调用公开消息体；文本、语音、文件内容不再创建第二层气泡。
- Vue 运行时文本与投票复用公开消息体。文本链接使用禁用原始 HTML 的统一 Markdown 渲染器，修复属性拼接注入风险。
- 原生投票、任务、日程、小程序、公告、链接保留类型化字段；未知投票结果不再伪造为 0%。
- Swift 远程贴纸支持 GIF/WebP 解码，并尊重减少动态效果设置。
- Flutter Core 示例移除仅浅色有效的主题别名，读取当前语义主题；删除无调用的旧回复条与任务状态配色。

### 无障碍与响应式

- Swift 消息正文支持动态字体；名片、投票、任务、位置消息不再强制过大的最小宽度。
- 文件打开与下载按钮不再互相嵌套；只读投票不显示可选择的伪操作。
- 保留媒体元信息、输入框表面、H5 图片预览、键盘、主题及多尺寸回归。

### 发布流程

- 新增 release:check，串行执行检查并保留单项日志、部分结果、包内容检查及消费者验证。
- 诊断筛选运行不能认证发布；缺少自动化证据与真正的硬件审核分开记录。
- 补充公开 API 审查表、五端功能矩阵、迁移指南和 Stable 就绪报告。

### 破坏性变更与迁移

- 浮层三件套（2026-09-28）：`FlareSheetPresentation` 的 `dialog` / `drawer` 删除、Flutter 对话框类并入 `FlareModal`、iOS `flareBottomSheet` 签名扩展。逐端迁移见 docs/release/migration/2.0-rc-to-2.0.md §4r。
- 消息内容组件不再负责气泡表面，应通过 MessageBubble 与 MessageMeta 组合。
- VoteOption.pct 改为可选或空值，未知结果不能用零替代。
- 只使用公开包入口和语义主题 Provider。详见 docs/migration-to-2.0.md。

### 已知限制

- 原生残留展示所有权、内置消息完整映射、媒体动作接入、运行时与无障碍证据，以及真机审核仍阻塞 Stable。
- 组件目录与签名覆盖不等于运行时完全一致，禁止据此宣称 Stable。

## 2.0.0-rc.1

- 建立四端生命周期、MessageStatus、MessageMeta、能力、消息内容、动作和表单键盘契约。
- 增加共享场景、视觉门禁、无障碍设备矩阵、性能计划、兼容性矩阵及语义状态 Token。
- 使用分层导出与依赖边界约束 General UI、IM UI 和宿主产品职责。
