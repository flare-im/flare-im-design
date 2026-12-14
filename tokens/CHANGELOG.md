## 未发布

- 手机会话行的横向和纵向内边距由四端共用的 `sizes.component.conversationRowMobilePaddingX`（17）和 `conversationRowMobilePaddingY`（11）控制。

- 五端 UI 对齐：新增 `colors.message.canvas`（时间线底色）、`colors.tile.<green|blue|amber|orange|red|violet>.background` / `foreground`（图标块配色，浅色、深色各一组）、`radius.sheet`（22）、`opacity.sendDisabled`（0.38），`textRole` 新增 `screenTitleMobile`、`screenTitle`、`subPageTitleMobile`、`stateTitle`、`listRowMobile`、`listRow`、`messageMobile`，`sizes.component` 新增 `conversationAvatarMobileSize`、`listAvatarSize`、`listRowMinHeight`、`iconTileSize`、`quickTileSize`、`actionTileSize`、`headerNewSize`，`layout` 新增 `headerHeightMobile`。`controlHeightLg` 改为 44、`controlHeightMd` 改为 36；`colors.scrim` 变浅（`rgba(12, 14, 22, 0.32)`）；`radius.bubble` 改为 14。`globalSearchModalWidth` 改名为 `globalSearchPanelWidth`（568），旧名删除。

- 新增通话舞台色 `colors.call.*`（舞台、舞台上文字、控件、挂断、接听、说话光环、宫格、名牌、设备面板；浅色、深色同值）与插件体验尺寸 `sizes.component.*`：通话键 / 头像 / 悬浮条 / 窗口 / 来电横幅、`amountHeroFontSize`、`resultIconSize`、证件取景比例与拍摄位、`formColumnWidth`、`actionMinWidth`（见 `docs/plugin-experience.md` 第 9 节）。
- 新增媒体舞台色 `colors.media.stage`、`onStage`、`stageShade`（浅色、深色同值，始终是暗底）。证件拍摄取景区四端改用它们，不再写死黑白。
- 新增图表分类色 `colors.chart.series1`–`series6`（浅色、深色各一组，按固定顺序分配给系列）。插件 `chart` 块四端改用它们，不再借用 primary、info、success 等语义色。
- **许可证由 MIT 变更为 Apache-2.0。** 已发布的 1.0.5 及更早版本仍按 MIT 授权，
  本次变更仅对之后的版本生效。Apache-2.0 含显式专利授权条款。

## 1.0.5

- 修正 README 引入说明：改为从公共仓库/GitHub 引入，不再是 monorepo 本地路径。
- 修正 README 内指向仓库其他目录的相对链接（发布产物中为死链），改为 GitHub 绝对地址。

## 1.0.4

首个公开发布版本。

### 组件文案可覆盖
- 组件不再把界面语言写死：默认文案为中文，宿主可整体覆盖。
- Android 新增 `FlareStrings` 环境值，用 `CompositionLocalProvider` 一处覆盖；
  取值方式与 `flareColors()` 一致，组件内无需逐层传参。
- Flutter 沿用该端既有惯例（构造默认值 / `?? 回退` / `labels`），补齐尚未可覆盖的项。
- 两端日期组件的星期名与年月标题改用各自框架的区域数据，随宿主 locale 自动切换。
