<script setup lang="ts">
/**
 * 举报表单：对象摘要 + 理由单选 + 补充说明。只负责收集与校验，提交由上层调
 * `im.moderation.createReport`；成功 / 失败的提示也由上层决定放哪。
 * 不取数、不持网络，所以五端的原生实现只需照同一套字段与校验复刻。
 */
import { computed, ref } from "vue";
import type { CreateReportRequest, ReportReason, ReportTargetKind } from "@flare-im/im-typescript-sdk";

import { REPORT_REASON_ITEMS, validateReportDraft } from "../composables/report";

const props = withDefaults(
  defineProps<{
    open: boolean;
    targetKind: ReportTargetKind;
    targetId: string;
    /** 给用户看的对象摘要，如「消息：早上好」「用户：Alice」。 */
    targetLabel: string;
    conversationId?: string;
    /** 附带的证据（消息 id / 媒体 url），由上层按对象类型准备。 */
    evidence?: string[];
    submitting?: boolean;
    /** 提交失败时由上层回填的文案。 */
    error?: string;
  }>(),
  { conversationId: "", evidence: () => [], submitting: false, error: "" },
);

const emit = defineEmits<{
  (e: "submit", params: CreateReportRequest): void;
  (e: "cancel"): void;
}>();

const reason = ref<ReportReason | null>(null);
const description = ref("");

const validation = computed(() => validateReportDraft(reason.value, description.value));

function submit(): void {
  if (props.submitting || !validation.value.ok || reason.value === null) return;
  emit("submit", {
    targetKind: props.targetKind,
    targetId: props.targetId,
    conversationId: props.conversationId,
    reason: reason.value,
    description: description.value.trim(),
    evidence: props.evidence,
  });
}
</script>

<template>
  <div v-if="open" class="im-report" role="dialog" aria-modal="true" aria-label="举报">
    <div class="im-report__backdrop" @click="emit('cancel')" />
    <div class="im-report__panel">
      <header class="im-report__head">
        <strong>举报</strong>
        <span class="im-report__target">{{ targetLabel }}</span>
      </header>

      <fieldset class="im-report__reasons">
        <legend>原因</legend>
        <label v-for="item in REPORT_REASON_ITEMS" :key="item.value" class="im-report__reason">
          <input v-model="reason" type="radio" name="im-report-reason" :value="item.value" />
          <span>{{ item.label }}</span>
        </label>
      </fieldset>

      <label class="im-report__desc">
        <span>补充说明（选填，{{ description.length }} / 1000）</span>
        <textarea v-model="description" rows="3" maxlength="1000" placeholder="发生了什么？" />
      </label>

      <p v-if="validation.message" class="im-report__hint">{{ validation.message }}</p>
      <p v-if="error" class="im-report__error">{{ error }}</p>

      <footer class="im-report__actions">
        <button type="button" :disabled="submitting" @click="emit('cancel')">取消</button>
        <button type="button" class="is-danger" :disabled="submitting || !validation.ok" @click="submit">
          {{ submitting ? "提交中…" : "提交举报" }}
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.im-report { position: fixed; inset: 0; z-index: 60; display: grid; place-items: center; }
.im-report__backdrop { position: absolute; inset: 0; background: rgba(0, 0, 0, 0.35); }
.im-report__panel {
  position: relative; width: min(92vw, 420px); padding: 16px;
  border-radius: var(--flare-radius-lg, 12px);
  background: var(--flare-color-bg-elevated, #fff);
  color: var(--flare-color-text, #1f2329);
  box-shadow: var(--flare-shadow-lg, 0 12px 32px rgba(0, 0, 0, 0.18));
  display: grid; gap: 12px;
}
.im-report__head { display: grid; gap: 4px; }
.im-report__target { font-size: 13px; color: var(--flare-color-text-secondary, #646a73); word-break: break-all; }
.im-report__reasons { border: 0; padding: 0; margin: 0; display: grid; gap: 6px; }
.im-report__reasons legend { font-size: 13px; color: var(--flare-color-text-secondary, #646a73); margin-bottom: 4px; }
.im-report__reason { display: flex; align-items: center; gap: 8px; font-size: 14px; cursor: pointer; }
.im-report__desc { display: grid; gap: 6px; font-size: 13px; color: var(--flare-color-text-secondary, #646a73); }
.im-report__desc textarea {
  width: 100%; resize: vertical; padding: 8px 10px; font: inherit;
  border: 1px solid var(--flare-color-border, #dee0e3); border-radius: var(--flare-radius-md, 8px);
  background: var(--flare-color-bg, #fff); color: var(--flare-color-text, #1f2329);
}
.im-report__hint { margin: 0; font-size: 12px; color: var(--flare-color-text-tertiary, #8f959e); }
.im-report__error { margin: 0; font-size: 12px; color: var(--flare-color-danger, #f54a45); }
.im-report__actions { display: flex; justify-content: flex-end; gap: 8px; }
.im-report__actions button {
  padding: 6px 14px; font: inherit; border-radius: var(--flare-radius-md, 8px);
  border: 1px solid var(--flare-color-border, #dee0e3); background: var(--flare-color-bg, #fff); cursor: pointer;
}
.im-report__actions button.is-danger { background: var(--flare-color-danger, #f54a45); border-color: transparent; color: #fff; }
.im-report__actions button:disabled { opacity: 0.5; cursor: default; }
</style>
