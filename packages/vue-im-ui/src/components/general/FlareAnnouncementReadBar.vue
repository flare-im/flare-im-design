<script setup lang="ts">
/**
 * 群公告已读条。
 *
 * 未确认时给确认按钮，确认后转为「x/y 已读」。
 *
 * **计数必须用服务端给的 readCount/memberCount。** 未读名单是截断的
 * （服务端最多返回前 200 个），拿它的长度反推未读数在大群里会显示错的
 * 数字 —— 而且这种错不会报错，只会一直显示错误值。
 */
import { computed, getCurrentInstance } from "vue";
import { NIcon } from "naive-ui";
import FlareButton from "./FlareButton.vue";
import { CheckmarkCircle, MegaphoneOutline } from "../../shared/icon-glyphs";
import { useFlareI18n } from "../../shared/i18n";

const props = defineProps<{
  readCount: number;
  memberCount: number;
  selfRead: boolean;
  /** 是否允许「查看未读」，一般仅管理员；宿主还要处理 viewUnread，入口才出现。 */
  canViewUnread?: boolean;
}>();

const emit = defineEmits<{
  (e: "confirm"): void;
  (e: "viewUnread"): void;
}>();

const { t } = useFlareI18n();
const instance = getCurrentInstance();
// A view-unread button nobody handles would do nothing, so it needs the permission and a listener.
const offersViewUnread = computed(() => props.canViewUnread === true && Boolean(instance?.vnode.props?.onViewUnread));

// 成员数为 0（数据未就绪）时不显示比例，避免闪现「0/0」。
const showCount = computed(() => props.memberCount > 0);
const allRead = computed(
  () => props.memberCount > 0 && props.readCount >= props.memberCount,
);
</script>

<template>
  <div class="flare-announcement-read-bar" :class="{ 'is-read': selfRead }">
    <NIcon aria-hidden="true" class="flare-announcement-read-bar__icon" :size="16">
      <CheckmarkCircle v-if="selfRead" />
      <MegaphoneOutline v-else />
    </NIcon>

    <span v-if="showCount" class="flare-announcement-read-bar__count">
      {{ t("announcement.readCount", { read: readCount, total: memberCount }) }}
    </span>

    <div class="flare-announcement-read-bar__actions">
      <FlareButton
        v-if="!selfRead"
        size="sm"
        appearance="text"
        @click="emit('confirm')"
      >
        {{ t("announcement.confirmRead") }}
      </FlareButton>
      <FlareButton
        v-if="offersViewUnread && !allRead"
        size="sm"
        variant="secondary"
        appearance="text"
        @click="emit('viewUnread')"
      >
        {{ t("announcement.viewUnread") }}
      </FlareButton>
    </div>
  </div>
</template>

<style scoped>
/* A caption under the announcement it counts, not a box of its own: no fill, the card's own inset, and text
   actions (a tinted pill beside "x/y read" read as a second status, not as an action). */
.flare-announcement-read-bar {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-xs) var(--flare-size-spacing-md);
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-text-secondary);
}

.flare-announcement-read-bar.is-read {
  color: var(--flare-color-text-tertiary);
}

.flare-announcement-read-bar__icon {
  flex: none;
}

.flare-announcement-read-bar__count {
  flex: 1;
  min-width: 0;
}

.flare-announcement-read-bar__actions {
  display: flex;
  gap: var(--flare-size-spacing-md);
  flex: none;
}
</style>
