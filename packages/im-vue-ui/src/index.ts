/**
 * @flare-im/im-vue-ui：社交共享组件（通讯录/申请收件箱/资料卡/群目录/成员列表/搜索）。
 * 设计 token 复用 @flare-im/design-vue 的 `--flare-*` 变量（带回退值可独立使用）；
 * 菜单持有者与 SDK 错误文案映射同样在 composables 入口复用。
 * 数据一律来自 @flare-im/im-typescript-sdk（composables 封装取数+事件+乐观归并）。
 */

export * from "./components/index";
export * from "./composables/index";
