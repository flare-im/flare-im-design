# 登录与注册

`FlareAuthShell` 让用户一次只处理一个任务。应用提供文案和表单，Kit 负责布局、插画、滚动与输入控件。四端都在外壳内应用认证样式，同一控件在普通页面继续使用页面的主题与尺寸。各端支持的参数与插槽见 [组件契约](../spec/components.json)。

## 布局

按容器可用宽度和文字缩放排版。改变窗口大小时保留表单实例和输入焦点。

| 窗口 | 品牌 | 任务 |
| --- | --- | --- |
| 手机 | 安全区顶部显示 40 的标识和产品名，左右留 20–24。登录的品牌间距上限 58，注册为 30 | 标题 28，说明约 16。注册通过 `registering` 收紧字段间距。操作随表单滚动 |
| 平板或分屏 | 标识位于标题上方 | 可用高度足够时垂直居中 |
| 常规字号下宽度至少 900 且能容纳两栏 | 左侧 44%，左上角标识 44，品牌标题 36。换行后的短句用主题强调色 | 右侧 56%，单表单宽度上限 420。高度不足时从顶端滚动 |
| 短窗、大字、键盘弹起 | 高度不足先隐藏插画，再隐藏品牌说明。字号使两栏放不下时回到单列 | 活动字段和反馈保持可见。极窄时验证码动作换到框内下一行 |

认证表单直接使用主题内容表面。产品名、品牌标题和说明来自 `auth.brand.product`、`auth.brand.headline` 和 `auth.brand.description`。IM 应用将可取消的扫码待办或创建成功提示放在说明下的 `notice`，把切换任务的文字和操作放在表单下方居中。Vue 使用 `footer` 插槽，Flutter 通过表单子树组合操作。SwiftUI 通过环境中的 `flareAuthLayout` 读取字段和按钮间距，用 `footer` 组合提示与切换操作。Compose 使用 `submit` 和 `switchAction` 插槽。

## 视觉与语义

尺寸由 [tokens.json](../tokens/tokens.json) 的 `fontSize.authTitle`、`fontSize.authHeadline`、`layout.authFormMaxWidth`、`layout.authBrandLogoSize`、`layout.authMobileLogoSize` 和 `layout.authArtworkWidth` 定义。认证色来自 `colors.auth`，主题主色和文字色随应用主题切换。

| 组件 | 认证页表现 |
| --- | --- |
| `FlareAuthShell` | `hero` 品牌底色和 `orbit` 椭圆轨道。320 × 200 的静态插画包含两条来信线、三点回复和两枚星光。插画不进入读屏顺序 |
| `FlareFormField` | 标签始终可见。必填通过读屏语义表达，选填标识紧邻标签。错误关联对应控件 |
| `FlareInput` | 起始高度 50，圆角 12，`outline` 一单位边界，聚焦时按[焦点规范](accessibility-contract.md#focus-indicator)使用两单位 `borderSelected` 描边。手机输入字号 17。显隐、扫码、发码动作位于输入框内，点击区至少 48。自定义操作在 Vue 走 `action` 插槽，在 SwiftUI 和 Flutter 走 `suffix`，在 Compose 走 `trailing` |
| `FlareInviteCodeField` | 只给归一化后 4–12 位的有效形状安排预检，停输 400 毫秒触发。输入改变后宿主作废旧结果。有效码配图标与 `success` 文字。预检不可用仍可提交 |
| `FlareButton` | 主操作通栏，最小高度 50。禁用时使用 `disabled` 与 `onDisabled`。等待时保留具体动作和进度环，减少动态时停止旋转 |
| `FlareStatusBanner` | 成功提示与可恢复错误用图标、短句和温和播报表达。验证码倒计时不逐秒播报 |

## 应用职责

- 读取应用的公开策略，分别决定开放注册、邀请模式和注册验证码。密码管理器使用 `username`、`current-password` 和 `new-password`。组词期间忽略 Enter，其余时候进入下一项或提交末项。
- 按账号和请求代次隔离发码、预检和验证结果。验证码有效期、重发时间取自发码结果。人机验证由宿主处理，取消或失败后返回当前任务。
- 切换任务保留账号，清除两个密码及显隐状态。创建成功只返回登录并聚焦密码。凭据错误清密码，连接失败保留输入并允许重试。表单不记录账号、口令、验证码、邀请链接或令牌。

## 验证

在 320 窄窗、短窗、宽窗及 200% 字号下检查两种主题、滚动、键盘顺序、反馈和焦点。分别验证表单与宿主的交互、真实人机验证、系统自动填充、读屏及会话保存。
