<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from "vue";
import { useRouter } from "vitepress";
import {
  FlareBottomSheet,
  FlareButton,
  FlareConversationHeader,
  FlareMessageBatchToolbar,
  FlareUiProvider,
} from "@flareim/design-vue/components";
import { createWebPlatformAdapter } from "@flareim/design-vue";
import DemoStage from "./DemoStage.vue";

// 这个 demo 也是浏览器门禁的靶子(website/tests/batch-toolbar.spec.ts):
//  - 第一舞台将选择控件放在会话标题位置，第二舞台在浮动条内显示选择控件。
//  - 草稿和面板验证 Escape 的处理顺序。退出多选后恢复会话标题和返回按钮。
//  - historyBack 适配器让平台返回在网页里有实体(浏览器返回),门禁才能按 goBack 断言。
const messages = {
  m1: "唐果 · 周六一起去看日出吗？",
  m2: "我 · 好呀！还是上次那条路线？",
  m3: "周屿 · 我们几点集合？",
  m4: "唐果 · 六点半在东门集合。",
  m5: "我 · 我带热水。",
  m6: "周屿 · 山顶冷，记得带手套。",
  m7: "唐果 · 回来一起吃早餐吧。",
  m8: "我 · 好，周六见！",
};
const allIds = Object.keys(messages);
const ids = ref(allIds.slice(0, 3));
const batchHeader = ref(null);
const selecting = ref(true);
const busy = ref(false);
const capabilities = { forwardEach: true, forwardMerged: true, delete: true };
const last = ref("");
const backs = ref(0);
const sheetOpen = ref(false);
const note = ref("");
const reviewSummary = (id) => messages[id];
const remove = (id) => { ids.value = ids.value.filter((picked) => picked !== id); };
const identity = { id: "demo", title: "设计评审", kind: "group" };
const platform = { adapter: createWebPlatformAdapter({ historyBack: true }) };
// The adapter owns an extra entry with the same URL. VitePress otherwise
// reloads the demo on Back, discarding the draft and restarting selection.
const router = useRouter();
const beforeLoad = router.onBeforePageLoad;
onMounted(() => {
  const currentPage = location.href;
  router.onBeforePageLoad = (href) =>
    new URL(href, currentPage).href === currentPage ? false : beforeLoad?.(href);
});
onBeforeUnmount(() => { router.onBeforePageLoad = beforeLoad; });
const status = computed(() => {
  if (!selecting.value) return "已退出多选。";
  return last.value ? `最近一次操作:${last.value}` : "选择消息后在这里执行批量操作。";
});
</script>
<template>
  <DemoStage>
    <FlareUiProvider :platform="platform">
      <div class="demo">
        <div class="controls">
          <FlareButton variant="secondary" size="sm" :label="selecting ? '退出多选' : '进入多选'" @click="selecting = !selecting" />
          <FlareButton variant="secondary" size="sm" :label="busy ? '结束批量' : '模拟批量进行中'" @click="busy = !busy" />
          <FlareButton variant="secondary" size="sm" label="打开面板" @click="sheetOpen = true" />
          <span class="backs" data-demo-backs>返回次数 {{ backs }}</span>
        </div>

        <section class="stage stage--inline" aria-label="会话内多选">
          <div v-if="selecting" ref="batchHeader" />
          <FlareConversationHeader v-else :identity="identity" show-back @back="backs++" @action="() => undefined" />
          <textarea class="draft" aria-label="草稿" placeholder="在这里输入时,Escape 先归输入框" v-model="note" />
          <FlareMessageBatchToolbar
            v-if="selecting"
            :selected-ids="ids"
            :total="allIds.length"
            :header-target="batchHeader"
            :review-summary="reviewSummary"
            :capabilities="capabilities"
            :busy="busy"
            @action="(event) => (last = event.action)"
            @select-all="ids = allIds"
            @remove="remove"
            @clear-selection="ids = []"
            @exit="selecting = false"
          />
        </section>

        <section class="stage stage--floating" aria-label="浮动形态">
          <FlareMessageBatchToolbar
            v-if="selecting"
            floating
            :selected-ids="ids"
            :total="allIds.length"
            :review-summary="reviewSummary"
            :capabilities="capabilities"
            :busy="busy"
            @action="(event) => (last = event.action)"
            @select-all="ids = allIds"
            @remove="remove"
            @clear-selection="ids = []"
            @exit="selecting = false"
          />
        </section>

        <p class="note" data-demo-status>{{ status }}</p>
        <FlareBottomSheet :open="sheetOpen" title="面板在上" @close="sheetOpen = false">
          <p class="sheet-body">面板开着时,Escape 关的是面板,不是多选。</p>
        </FlareBottomSheet>
      </div>
    </FlareUiProvider>
  </DemoStage>
</template>

<style scoped>
.demo { width: 100%; max-width: 720px; display: flex; flex-direction: column; gap: 14px; }
.controls { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.backs { font-size: 13px; color: var(--flare-color-text-tertiary); }
.stage { position: relative; }
.stage--inline { display: flex; flex-direction: column; gap: 10px; }
.stage--floating { width: 360px; max-width: 100%; height: 140px; border-radius: 14px; background: var(--flare-color-bg-secondary); overflow: hidden; }
.draft { width: 100%; box-sizing: border-box; min-height: 56px; padding: 8px 10px; border: 1px solid var(--flare-color-border-primary); border-radius: 8px; background: var(--flare-color-bg-primary); color: var(--flare-color-text-primary); font: inherit; resize: vertical; }
.note { margin: 0; color: var(--flare-color-text-tertiary); font-size: 13px; }
.sheet-body { margin: 0; padding: 0 20px 20px; color: var(--flare-color-text-secondary); }
</style>
