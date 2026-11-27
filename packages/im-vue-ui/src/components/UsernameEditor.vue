<script setup lang="ts">
/**
 * 唯一句柄编辑（Telegram 式 @username）：本地即时校验格式，
 * 提交交由上层 sdk.user.setUsername（唯一冲突由服务端返回，UI 展示）。
 */
import { computed, ref, watch } from "vue";
import { validateUsername, formatHandle } from "../composables/username";

const props = withDefaults(
  defineProps<{
    /** 当前句柄（不含 @）。 */
    modelValue: string;
    /** 服务端返回的冲突/错误提示。 */
    serverError?: string | null;
    saving?: boolean;
  }>(),
  { serverError: null, saving: false },
);

const emit = defineEmits<{
  (e: "submit", normalized: string): void;
  (e: "clear"): void;
}>();

const draft = ref(props.modelValue);
watch(
  () => props.modelValue,
  (v) => {
    draft.value = v;
  },
);

const validation = computed(() =>
  draft.value.trim() === "" ? null : validateUsername(draft.value),
);

const preview = computed(() =>
  validation.value?.ok ? formatHandle(validation.value.normalized) : "",
);

const canSubmit = computed(
  () => validation.value?.ok === true && !props.saving,
);

function onSubmit(): void {
  if (!canSubmit.value || !validation.value) return;
  emit("submit", validation.value.normalized);
}
</script>

<template>
  <div class="im-username-editor">
    <label class="im-username-editor__label">用户名（唯一句柄）</label>
    <div class="im-username-editor__field">
      <span class="im-username-editor__prefix">@</span>
      <input
        v-model="draft"
        class="im-username-editor__input"
        type="text"
        maxlength="32"
        placeholder="设置一个唯一句柄"
        @keyup.enter="onSubmit"
      />
    </div>
    <p v-if="preview" class="im-username-editor__preview">
      预览：{{ preview }}
    </p>
    <p
      v-if="validation && !validation.ok"
      class="im-username-editor__error"
    >
      {{ validation.reason }}
    </p>
    <p v-else-if="serverError" class="im-username-editor__error">
      {{ serverError }}
    </p>
    <div class="im-username-editor__actions">
      <button
        type="button"
        class="im-username-editor__btn im-username-editor__btn--primary"
        :disabled="!canSubmit"
        @click="onSubmit"
      >
        {{ saving ? "保存中…" : "保存" }}
      </button>
      <button
        v-if="modelValue"
        type="button"
        class="im-username-editor__btn"
        :disabled="saving"
        @click="emit('clear')"
      >
        清除
      </button>
    </div>
  </div>
</template>

<style scoped>
.im-username-editor {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 16px;
}
.im-username-editor__label {
  font-size: 13px;
  color: var(--flare-color-text-secondary, #646a73);
}
.im-username-editor__field {
  display: flex;
  align-items: center;
  border: 1px solid var(--flare-color-border-primary, #d0d3d6);
  border-radius: 8px;
  padding: 0 10px;
}
.im-username-editor__prefix {
  color: var(--flare-color-text-tertiary, #8a919f);
}
.im-username-editor__input {
  flex: 1;
  border: 0;
  outline: none;
  padding: 8px 6px;
  font-size: 14px;
  background: transparent;
}
.im-username-editor__preview {
  margin: 0;
  font-size: 12px;
  color: var(--flare-color-text-link, #2f6bff);
}
.im-username-editor__error {
  margin: 0;
  font-size: 12px;
  color: #f04438;
}
.im-username-editor__actions {
  display: flex;
  gap: 8px;
}
.im-username-editor__btn {
  padding: 6px 16px;
  border: 1px solid var(--flare-color-border-primary, #d0d3d6);
  border-radius: 8px;
  background: var(--flare-color-bg-primary, #fff);
  font-size: 14px;
  cursor: pointer;
}
.im-username-editor__btn--primary {
  border-color: transparent;
  background: var(--flare-color-text-link, #2f6bff);
  color: #fff;
}
.im-username-editor__btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}
</style>
