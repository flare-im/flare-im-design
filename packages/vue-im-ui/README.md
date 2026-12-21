# @flareim/design-vue

Vue 3 presentation components for the Flare IM design system. Components receive host-owned view state and emit typed UI intents. The package does not create sessions, perform network requests, own persistence, or route an application.

## Install

```bash
npm install @flareim/design-vue @flareim/design-tokens vue naive-ui
```

The package publishes Vue and TypeScript source so the host bundler compiles it with the application's Vue version and CSS pipeline. Vite and Nuxt support this directly; Webpack consumers must include the package in their Vue loader rule.

## Public Entries

| Path                           | Contents                                                                              |
| ------------------------------ | ------------------------------------------------------------------------------------- |
| `@flareim/design-vue`             | Complete public API                                                                   |
| `@flareim/design-vue/admin`       | Focused shared table, drawer, form and provider entry without the chat/composer graph |
| `@flareim/design-vue/admin.css`   | Tokens and admin control foundations without chat/timeline styles                     |
| `@flareim/design-vue/components`  | General, IM, and composition components                                               |
| `@flareim/design-vue/contracts`   | Host-facing view-state and interaction contracts                                      |
| `@flareim/design-vue/theme`       | Theme runtime and semantic token helpers                                              |
| `@flareim/design-vue/i18n`        | Built-in locales and locale registration                                              |
| `@flareim/design-vue/composables` | UI-only adaptive and interaction composables                                          |
| `@flareim/design-vue/utils`       | Presentation helpers                                                                  |
| `@flareim/design-vue/style.css`   | Generated tokens and component styles                                                 |

## Usage

```vue
<script setup lang="ts">
import {
  FlareConversationList,
  FlareConversationRow,
  FlareUiProvider,
} from "@flareim/design-vue/components";
import "@flareim/design-vue/style.css";
</script>

<template>
  <FlareUiProvider layout-mode="auto">
    <FlareConversationList :items="rows" active-id="c1">
      <template #item="{ item, active }">
        <FlareConversationRow
          :item="item"
          :active="active"
          @select="onSelect"
        />
      </template>
    </FlareConversationList>
  </FlareUiProvider>
</template>
```

## 动效与页面切换

在稳定的内容元素上使用 `v-flare-motion="{ key: selection, kind: 'peer' }"`，从 `@flareim/design-vue` 导入 `vFlareMotion`。只有语义键变化才播放。首次挂载保持静止，新打开的独立页面可用 `appear: true`。指令只绘制当前内容，不改变 Vue 的节点键、焦点或提交时机。不要把刷新次数、输入文字或未读数用作语义键。

- `FlareIMAppKit` 处理一级导航。`FlareAppLayout` 根据当前窗格处理前进、返回和详情。恢复已保存的窗口时传 `restoring`，已打开的详情按 `detailKey` 区分内容。紧凑布局复用同一内容栏打开子页面时传 `contentDepth`。
- `FlareConversationList` 的 `filterKey` 表示筛选组合。切换会话时，宿主等新时间线就绪后只在消息区应用 `thread`，保留输入和列表位置。
- `FlareMessageList` 的 `entry` 仅用于宿主能确认的本机单发。首次追加投影时传 `{ rowId: resolveMessageId(row), occurrence: {} }`，每次发送用新对象。初始装载、重试、历史、批量、异端与确认投影不传。不可见、滚动和禁动也消耗本次机会，列表不会为动效滚动。
- 手机编辑器与 `FlareIMAppKit` 共用系统键盘已经占用的高度。宿主不再追加键盘留白。切换表情、＋和提及面板时保留输入框与草稿。下载进度未知时省略 `progressPct`，有实际值时传 0 到 100。
- 引入 `@flareim/design-vue/style.css` 以使用生成的时间与曲线。系统开启减少动态效果后立刻显示最终布局，不需要额外设置。业务操作不等待动画结束。

## 消息与平台交互

- `FlareMessageList` 显示宿主按当前窗口投影的 `quotePreview`。引用正文使用 `currentContent`，不会把原文摘要当作回复。原文已撤回、已删除或不可见时，宿主传入对应提示，列表禁用该原文的定位。
- 仅看一次与阅后即焚消息只传 `lifecycle.ephemeral` 和信封信息，正文、摘要、附件不进列表。联网可查看时提供 `openEphemeral`，每次明确打开挂载一个 `FlareEphemeralViewer`，由 `consume` 返回临时内容与服务端剩余毫秒数。关闭、失焦或到期释放，换号与失权由宿主卸载。文字使用独立的 `FlareEphemeralComposer`。单图预览可开启 `allowReadOnce`，收到 `readOnce` 时只允许无说明的内联发送。
- 普通会话打开最新消息时，宿主可给 `FlareMessageList` 传 `followInitialSync`，让列表从空页或仍有 `hasNewer` 缺口的缓存页跟随到最新消息。定位、未读锚点、手动翻页或滚动优先。历史窗口默认保留阅读位置。
- 读取更早消息时保留 `messages` 并置 `loadingOlder`。超时或失败后关闭加载状态并传入 `olderError`。在 `hasOlder` 且宿主监听 `load-older` 时，列表提供「重试」，等待用户操作再请求。
- `FlareComposer` 用 `replyId` 区分摘要相同的回复目标。选人或切换回复目标时，光标回到输入框。
- 在手机布局中，`FlareComposer` 将成员选择器停靠在表情面板的位置。点击或键入 `@` 后可独立搜索成员，关闭时保留已输入的 `@`。宽屏浮层继续支持在正文里输入名字筛选。宿主通过 `mentionCandidates` 提供成员，单聊将 `capabilities.mentions` 设为 `false`。
- 编辑富文本时，用 `@flareim/design-vue/utils` 的 `flareRichEditSource` 读取原始 Markdown 或 HTML。宿主独立保存草稿，向 `FlareComposer` 传 `editing`、`editId` 和原文。组件全选原文，提交后保留内容。宿主保存成功或用户取消时结束编辑并恢复草稿。
- 断线时给 `FlareComposer` 和 `FlareComposerMediaPreview` 传 `sendBlocked`。把 `media-panel` 插槽的 `sendBlocked`、`disabledReason` 分别绑定到 `FlareEmojiStickerPicker` 的 `disabled`、`disabledReason`。输入框会解释原因，禁用发图、贴纸和「＋」面板的联网操作。仍可编辑草稿、插入表情与提及、录音和试听。录音留在面板里，重连后手动发送。
- `FlareComposer` 的麦克风短按或「＋ → 语音」只给提示。按稳 280 ms 开始录音，松开发送。手机上滑超过 80 px、鼠标上移超过 48 px 后松开取消，移回可继续。按住时也可按 Esc 取消。键盘或读屏激活可免按录音，暂停后可试听、继续、发送或确认丢弃。录音不足 250 ms 不发送，满 65 秒尝试发送。仍使用 `sendVoiceHandler` 或 `send-voice`，宿主接收后由发送队列处理重试。
- 手机布局或触摸按住时，波形在聊天区水平居中，底部提示铺满聊天区。聊天区高度不超过 320 px 时隐藏麦克风圆标。桌面鼠标按住时，波形和提示一起显示在麦克风键上方。取消时保留当前波形，滑回后继续更新。
- 浏览器授权弹窗结束当前按压。失焦或切换 `conversationKey` 时暂停，回到原会话后手动处理。一个挂载中的输入栏最多保留 8 个会话的录音，满额后先处理已有录音。卸载或更换账号的 `draftSelections` 会清空本地录音。
- `FlareComposer` 拍照成功后通过 `files-drop` 打开宿主的附件确认流程。取消时无事件。权限或能力不可用时发出 `camera-error` 的 `unavailable`，拍摄或读取失败时发出 `failed`。宿主负责提示。
- `useVoiceRecorder` 在窗口失焦或页面隐藏时暂停录音，回到前台后要手动继续。`FlareMessageList` 内的语音共用播放速度，切换语音时停止上一条。
- 只有 `cardType` 为 `user` 且有 `id` 的名片才会触发 `cardOpen`。图片预览在原倍率下支持下拉关闭。视频播放失败时可重试，时间线重新向宿主解析地址。
- Web 分享适配器把 `files` 里的 DOM 文件交给系统分享面板。文件缺失或系统不支持文件分享时返回 `UNSUPPORTED`，取消时返回 `CANCELLED`。

## Ownership

Message timelines fill the chat pane: incoming messages align to its left edge and
outgoing messages to its right edge, with shared responsive gutters. Reading-width
limits apply to individual bubbles; system notices remain centred. Hosts should
not add a centred maximum width around the timeline.

Admin tables can set `fill` inside a height-bounded panel: only the rows scroll, while
the column toolbar and pagination remain reachable on narrow and short viewports.
Set `paginationDisabled` during a host-owned mutation to lock both page and page-size
controls without hiding the readable rows. Loading locks paging automatically.
Set `selectionDisabled` for a confirmed batch mutation: row/header checkboxes, clear,
exit and Escape cannot change its target set while the host owns the write. Loading
also locks selection; the host still checks permission and current-page membership.
Use `rowSelectable` when some rows cannot join a batch: both row checkboxes and
select-all respect the same predicate. Hosts remain responsible for validation and
for clearing selections when their source records or permissions change.
Use `FlareAdminBackButton` for a page-level return action. Pass the localized
destination as `label` and handle `click` in the host's existing navigation flow.
Cursor sources display only the actual count on this page and the page number: short
or filtered pages do not justify a global row offset or an estimated total.
Use `FlareAdminPageTabs` for a console's open-page bar. The host passes the tabs (`fixed`
for home, `pinned` for pinned pages), the active key and, per tab, its `FlareActionItem`
menu; the bar draws them, closes open tabs by ×, middle click or menu, and reports
`reorder` only inside a group (pinned among pinned, open among open). Routing, page
caching and saving the pinned order stay with the host.
Use `FlarePermissionTree selection-mode="independent"` when parents are real grants:
every code is toggled on its own, never by ancestor/descendant inference. The default
leaf-selection mode is for grouping-only trees. The host still owns authorization.

The package owns rendering, focus, selection affordances, responsive composition, accessibility semantics, theme resolution, and deterministic UI state projection. The host owns application routing, data acquisition, authoritative lifecycle state, permissions, commands, persistence, media transport, and business policy.

General UI and IM UI are logical layers inside one cohesive package. They are not separate placeholder packages and there are no compatibility entry points for the former repository layout.

## 消息链接与插件交互

- 链接卡片核对站点名，富文本核对同一链接的可见文字。文件名和框架名（如 `README.md`、`Node.js`）只有写成完整 URL 时才参与核对。来源不一致时，组件只展示双方主机与端口的提示，不提供可跳转的链接。
- `FlarePluginView` 和 `FlarePluginPage` 的单选投票在本地暂选。确认后继续执行插件声明的提醒和表单。取消或点回原项不产生请求。日程 `rsvp` 仍为单击回复，多选仍由提交按钮发送。
- 宿主在消息渲染器上层调用 `provideFlareContentOffline(() => offline.value)`。卡片断线时保留暂选，允许取消，恢复连接后仍需确认。自定义渲染器可用 `useFlareContentOffline()` 读取同一状态。插件页面通过 `offline` 属性传递连接状态。
- `FlareDangerConfirm` 的 `disabled` 只禁用确认，用户仍能取消和关闭。操作提交中用 `busy` 锁定全部控件。
- `FlarePluginPage` 和 `FlareAccountView` 的 `onRevealBalance` 每次显示前向宿主请求验证。未提供时禁用显示键。验证成功的展示数据只留在当前组件，失焦、隐藏、离线、换号或页面更新时清除，晚到结果失效。
- 宿主将已授权的卡片详情映射到本地页面时，`FlarePluginView` 的 `offlineDetail` 只允许离线查看详情。提交、选择、转发副本和忙碌锁的限制保持不变。
- `FlareTaskPage` 展示会话任务列表或 `taskId` 指向的详情。宿主按 `filter` 读取对应的 SDK 投影，按 `command` 提交变更。`offline` 保留筛选和详情导航，禁用写操作。`canCreate` 由会话输入栏菜单决定。`drawer` 用于桌面三态右侧抽屉（单栏详情、窄列表、宽双栏，不渲染近期更新和空详情占位），通过 `layoutChange` 报告单一布局状态（`detail` / `list` / `split`）供宿主驱动 `FlareDrawer` 宽度；`FlareCheckbox` 的 `round` 用于清单里的圆形勾选框。
- `FlarePluginDetailSheet` 通过 `offline` 禁止离线提交和翻页。读写过程中保留当前内容，等待操作完成。

## 名单与最近服务

- `FlareContactList` 按实测行高渲染视口附近的联系人。宿主分批替换 `items` 时，组件按首个可见联系人的 ID 保持位置。字母索引、键盘首尾跳转与 `focusContact(id)` 均可定位未挂载的行。
- 管理者查看他人群消息时，把同一个 `unreadOnly` 传给 `useFlareReadReceiptList` 的第三个参数和 `FlareReadReceiptSheet`。前者只请求未读栏，后者隐藏已读人数和名单。权限失效时宿主关闭名单。
- `FlareServiceCenter` 只从当前可见目录解析 `recentIds`，顺序由宿主提供。`clearRecent` 请求清除记录，`retryRecent` 请求重新读取。常用服务独立显示。

## Plugin administration lists

`FlarePluginAdminList` adapts a resolved `FlarePluginRowsBlock` to `FlareAdminList`.
It shares the ordinary query form, measured filter folding, action toolbar, column
chooser, native table and remote pagination. It preserves plugin cell time, identity,
badge, detail and row-action semantics. The default plugin table/list/card layouts
remain unchanged.

```vue
<FlarePluginView
  :view="view"
  embedded
  actions-placement="rows"
  content-layout="list"
  error-presentation="external"
  note-presentation="plain"
  :error="actionError"
  :form-errors="formErrors"
  :settle-token="settleToken"
  @action="runAuthorizedAction"
>
  <template #rows="{ shownBlock, strings, busy, busyActionId, busyRow, actions, run, runAction, openRow, loadMore }">
    <FlarePluginForm
      :inputs="filterInputs" :values="filters" :busy="busy" presentation="filters"
      @submit="applyFilters" @cancel="resetFilters"
    >
      <template #layout="{ fields, submit, reset, invalid }">
        <FlarePluginAdminList
          :block="shownBlock" :strings="strings" :label="view.title"
          :busy="busy" :busy-action-id="busyActionId" :busy-row="busyRow"
          :pagination="pagination" :error="readError" :filters-invalid="invalid"
          v-model:visible-column-keys="visibleColumnKeys"
          @search="submit" @reset="reset" @update:pagination="changePage"
          @row-action="run" @open-row="openRow" @load-more="loadMore"
        >
          <template #filters>
            <component v-for="field in fields" :is="field" :key="field.key" />
          </template>
          <template #actions>
            <FlareButton
              v-for="action in actions" :key="action.id" size="sm"
              :label="action.label" :disabled="busy" @click="runAction(action)"
            />
          </template>
        </FlarePluginAdminList>
      </template>
    </FlarePluginForm>
  </template>
</FlarePluginView>
```

Derive `filterInputs` with `flarePluginFilterInputs(view)` rather than using action
inputs as query fields. `fields` contains one native form item per input, so pass
each VNode directly into the list's `filters` slot; nesting the whole form there
would make it one measured field. The layout replaces the form shell and footer,
while retaining the same typed draft, validation, references and server errors.
`reset` discards unapplied edits back to controlled values and emits `cancel` so
the host can clear its applied query. `invalid` with `filters-invalid` reveals
advanced-field errors without replacing the inputs.

Override a control with `#field-inputId` or the fallback `#field`. The slot receives
`input`, `value`, `setValue`, `disabled`, `error`, `controlId`, `labelId` and
`describedBy`. Bind the supplied identity/accessibility values to the replacement
control; the kit keeps the label, required state, validation and feedback wrapper.
`setValue` respects the current busy/directory guard. Directory authorization and
option acquisition remain host responsibilities.

Pagination is controlled (`page`, `pageSize`, `total`, `pageSizes`); the adapter
never slices supplied rows or invents a server total. Without an authoritative
total use `hasNext` cursor pagination. `search`, `reset`, `update:pagination`,
`rowAction`, `openRow` and `loadMore` request host work only. Read failures render
as neutral actionable content, with an `error-actions` retry slot. Action failures
remain on `FlarePluginView` for its external-notification settlement contract.

The `rows` slot keeps its original `block`, `busy`, `run` arguments and adds the
formatted `shownBlock` and toolbar/detail helpers above. Row and page actions
both retain the view's single confirmation, form and failed-value pipeline.
With multiple row blocks only the first receives the page toolbar actions.
`content-layout="list"` fills a bounded flex parent only when the view has rows;
the admin rows presenter passes that space to `FlareAdminList` so its table body
scrolls and its pagination stays in the content footer. Notes and other static
blocks keep natural height. The default `flow` layout preserves cards and chat.

## Page actions and platform status

- Pass the SDK's service projection as the fifth argument to `flareMePage(menu, labels, summaries, locale, projection)`. Share its `services` between `FlareProfilePanel`, `FlareServiceCenter` and `FlareServiceManagement`. The profile emits `all-services` and `manage-services`. The center emits `open` and shows the device permissions row when `permissions` is bound.
- `FlareServiceManagement` emits `action` with the action name and service ID. The host supplies `busy`, `error` and the resulting projection. Use the arrow buttons or Alt+Up and Alt+Down in a pinned row to move it. Focus follows the row and switches to the opposite arrow at either end.
- `FlareMomentCard` emits `open` from the body or the time of a photo-only post, and `open-image` from a photo. Bind `share` to put Share first in the options sheet or popover. Set `can-delete` for the author's posts or `can-report` for other posts. The host confirms deletion.
- `FlareMomentComposer` with `layout="page"` shows a back button, title and Publish. The host supplies the current visibility and responds to `pick-visibility` below the location row with its audience picker.
- `FlareNotificationDeliverySettings` accepts `status-label` for a platform-specific permission label. Desktop hosts pass `launch-at-login` (null hides the row) and apply `@launch-at-login`; the tray menu words are `desktopTray.open` and `desktopTray.quit`. The host checks permission and handles changes to delivery preferences.

## File and image uploads

`FlareFileUpload` is available from the main, components and focused admin entries.
It composes `FlareImageUploadSlot` with a native single-file picker. Set `image`
to render a host-provided preview; ordinary files show their name and transfer
state. All labels are supplied by the host for localization.

The controlled `state` is `empty`, `selected`, `uploading`, `uploaded` or `failed`.
`progress` is a percentage; omit it for an indeterminate transfer. The component
emits `select(File)`, `upload`, `retry`, `cancel` and `remove` intents. It does not
read bytes, create preview URLs, upload, delete media or change the supplied state.
The host owns an uploaded file's durable media reference separately from temporary
preview/access URLs and releases any local object URL when its intent ends.

Pass `accept` from the authenticated backend policy. It is only a native picker
hint: the backend remains authoritative for type, content, size, app and owner
checks. There is no default size or MIME policy in the Kit. Permission changes,
application changes and form closure must cancel the host's pending transfer and
discard stale results. `disabled` closes all mutation controls.

`FlareImageUploadSlot` preserves its existing read-only completion behavior.
Its optional `replaceable`, `icon`, `progress` and `actions` slot support the
shared file uploader without adding transport or business rules.

## Development

```bash
npm test
npm run typecheck
npm run build
npm run pack
```


### 返回时保留当前位置

- `FlareAppLayout` 的 `retainContentUnderDetail` 在单栏详情下保留内容节点和滚动位置。回到列表时释放内容。
- `FlareSearchPanel` 可通过 `scrollOffset()` 读取结果区位置。点开结果之前调用 `flushPendingSearch()` 可立即提交尚在等待输入停顿的查询。再次打开时传回 `snapshot`、`initialScrollTop` 和 `selectedItem`，桌面面板标记选中行，回车打开该行。清空关键词时 `idle` 交回空查询的筛选条件。通过 `idleGroups` 传入最近会话和快捷入口，空查询也可按回车打开标记的行。
