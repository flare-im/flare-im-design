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

## 消息与平台交互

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

- `FlareMomentComposer` with `layout="page"` keeps the visibility action next to Publish. The host supplies the current visibility and responds to `pick-visibility` with its audience picker.
- `FlareNotificationDeliverySettings` accepts `status-label` for a platform-specific permission label. The host checks permission and handles changes to delivery preferences.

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
