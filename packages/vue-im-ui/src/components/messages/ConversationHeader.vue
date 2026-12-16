<script setup lang="ts">
import {
  computed,
  getCurrentInstance,
  onBeforeUnmount,
  onMounted,
  ref,
} from "vue";
import {
  DefaultDirectConversationHeaderConfig,
  DefaultGroupConversationHeaderConfig,
  resolveConversationHeaderActions,
  type FlareConversationHeaderAction,
  type FlareConversationHeaderCapabilities,
  type FlareConversationHeaderConfiguration,
  type FlareConversationIdentity,
} from "../../shared/contracts/conversation-header";
import { flareIcons, type FlareIconName } from "../../shared/icons";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import FlareIcon from "../general/FlareIcon.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareConnectionLabel from "../shell/FlareConnectionLabel.vue";
import type { FlareConnectionStatus } from "../../utils/connectionNotice";
import type { FlareActionItem } from "../../shared/contracts/action-menu";
import { useFlareNativeBack } from "../../shared/platform/useFlareNativeBack";
import { dismissTopFlareContextualLayer } from "../../shared/useContextualLayer";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";

type HeaderAction = FlareConversationHeaderAction;

const props = defineProps<{
  identity: FlareConversationIdentity;
  capabilities?: FlareConversationHeaderCapabilities;
  configuration?: FlareConversationHeaderConfiguration;
  actions?: readonly HeaderAction[];
  showBack?: boolean;
  label?: string;
  /**
   * The latest `connection://status`: a FlareConnectionLabel in place of the note after the title (连接中… /
   * 等待网络… / 收取中… once an outage or a catch-up lasts 2 s). It never moves the header.
   */
  connection?: FlareConnectionStatus | null;
}>();

const emit = defineEmits<{
  (event: "back"): void;
  (event: "action", action: HeaderAction): void;
}>();

const { t } = useFlareI18n();
const { isH5 } = useFlareAdaptiveSafe();
const glyphSize = computed(() => isH5.value ? "lg" : "md");
const instance = getCurrentInstance();
const rootRef = ref<HTMLElement | null>(null);
// 返回先退这一页里最上面的上下文层(多选),第二下才离开会话 —— 主流 IM 选择态下头部的前导
// 控件就是「取消选择」。范围限定在页头所在的那个宿主里(页头与时间线是兄弟),详情栏里另一页的
// 返回不会来关这里的多选。busy 的层也算消费:批量进行中不能把人带出会话。
function back(): void {
  if (dismissTopFlareContextualLayer(rootRef.value?.parentElement ?? null)) return;
  emit("back");
}
// The platform back (Android, or a phone browser when the host opts in) does what the back control does.
// 它也先问上下文层:这样认领顺序(跨断点 resize 后页头重新认领、压到工具条上面)就不再要紧。
useFlareNativeBack(() => Boolean(props.showBack && instance?.vnode.props?.onBack), back);
const compact = ref(false);
let observer: ResizeObserver | null = null;

const preset = computed<FlareConversationHeaderConfiguration>(() => {
  const value = props.identity.kind === "group" || props.identity.kind === "channel"
    ? DefaultGroupConversationHeaderConfig
    : DefaultDirectConversationHeaderConfig;
  return {
    maxPrimaryActions: value.maxPrimaryActions,
    compactMaxPrimaryActions: value.compactMaxPrimaryActions,
  };
});

const mergedConfiguration = computed<FlareConversationHeaderConfiguration>(() => ({
  ...preset.value,
  ...props.configuration,
}));

const resolvedActions = computed(() =>
  resolveConversationHeaderActions({
    identity: props.identity,
    capabilities: props.capabilities,
    configuration: mergedConfiguration.value,
    actions: props.actions,
  }),
);
const identityAction = computed(() => {
  const action = props.identity.action;
  if (!action || action.visible === false || mergedConfiguration.value.removeActionIds?.includes(action.id)) return undefined;
  const available = props.capabilities?.availableActionIds;
  if (available && !available.includes(action.capability ?? action.id)) return undefined;
  return action;
});

const addActions = computed(() =>
  resolvedActions.value.filter((action) => action.placement === "add"),
);
const primaryCandidates = computed(() =>
  resolvedActions.value.filter((action) => (action.placement ?? "primary") === "primary"),
);
const maxPrimary = computed(() => Math.max(
  0,
  compact.value
    ? (mergedConfiguration.value.compactMaxPrimaryActions ?? 1)
    : (mergedConfiguration.value.maxPrimaryActions ?? 3),
));
const primaryActions = computed(() => primaryCandidates.value.slice(0, maxPrimary.value));
const overflowActions = computed(() => [
  ...primaryCandidates.value.slice(maxPrimary.value),
  ...resolvedActions.value.filter((action) => action.placement === "overflow"),
]);

// The note after the title (prototype: "5 人" inline): typing, the host's subtitle or a group's member count.
const subtitle = computed(() => {
  if (props.identity.typingText?.trim()) return props.identity.typingText.trim();
  if (props.identity.subtitle?.trim()) return props.identity.subtitle.trim();
  if ((props.identity.kind === "group" || props.identity.kind === "channel") && props.identity.memberCount != null) {
    return t("conversationHeader.members", { count: props.identity.memberCount });
  }
  return "";
});

function localizedLabel(action: HeaderAction): string {
  const defaults: Record<string, string> = {
    search: t("chat.searchMessages"),
    audioCall: t("conversationHeader.audioCall"),
    videoCall: t("conversationHeader.videoCall"),
    addMember: t("conversationHeader.addMember"),
    share: t("conversationHeader.share"),
    details: t("chat.details"),
  };
  const defaultEnglish: Record<string, string> = {
    search: "Search messages",
    audioCall: "Start audio call",
    videoCall: "Start video call",
    addMember: "Add member",
    share: props.identity.kind === "single" ? "Share contact" : "Share conversation",
    details: "Conversation details",
  };
  return action.label === defaultEnglish[action.id] ? (defaults[action.id] ?? action.label) : action.label;
}

/** `aria-label` replaces a button's content, so a dot is said in the button's name. */
function withDot(description: string, dot: boolean | undefined): string {
  return dot ? `${description}, ${t("settingsRow.badge")}` : description;
}

function actionDescription(action: HeaderAction): string {
  if (action.enabled === false && action.disabledReason) {
    return withDot(`${localizedLabel(action)}: ${action.disabledReason}`, action.dot);
  }
  return withDot(action.accessibilityLabel ?? localizedLabel(action), action.dot);
}

/** The identity block names the conversation and what activating it does. */
const identityActionLabel = computed(() => {
  const action = identityAction.value;
  if (!action) return "";
  return action.accessibilityLabel ?? `${props.identity.title}, ${actionDescription(action)}`;
});

function iconName(action: HeaderAction): FlareIconName {
  const candidate = typeof action.icon === "string" ? action.icon : action.id;
  if (candidate === "task") return "check";
  return candidate in flareIcons ? candidate as FlareIconName : "more";
}

// Header actions reach their menus as the shared action descriptor: a pressed toggle is a
// checked item, an unavailable one keeps its reason.
function menuItems(actions: readonly HeaderAction[]): FlareActionItem[] {
  return actions.map((action) => ({
    id: action.id,
    label: localizedLabel(action),
    icon: iconName(action),
    group: action.group,
    enabled: action.enabled,
    disabledReason: action.disabledReason,
    badge: action.badge,
    dot: action.dot,
    accessibilityLabel: actionDescription(action),
    pressed: action.pressed,
  }));
}

const addItems = computed(() => menuItems(addActions.value));
const moreItems = computed(() => menuItems(overflowActions.value));
/** A More menu holding one action is a detour: that action takes the More button itself. */
const soleOverflowAction = computed(() => (overflowActions.value.length === 1 ? overflowActions.value[0] : null));
/** A dot on an action inside the More menu shows on the More button: otherwise nothing leads there. */
const moreMenuDot = computed(() => overflowActions.value.some((action) => action.dot));
const moreMenuLabel = computed(() => withDot(t("conversationHeader.moreActions"), moreMenuDot.value));

function selectAction(id: string | number, source: readonly HeaderAction[]): void {
  const action = source.find((item) => item.id === String(id));
  if (action && action.enabled !== false) emit("action", action);
}

function observeWidth(): void {
  if (!rootRef.value || typeof ResizeObserver === "undefined") return;
  observer = new ResizeObserver(([entry]) => {
    // Compact padding changes the content box, so only the outer width is stable.
    const width = entry.borderBoxSize?.[0]?.inlineSize ?? entry.target.getBoundingClientRect().width;
    compact.value = width < 560;
  });
  observer.observe(rootRef.value, { box: "border-box" });
}

onMounted(observeWidth);
onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <header
    ref="rootRef"
    class="flare-conversation-header"
    :class="{ 'flare-conversation-header--compact': compact, 'flare-conversation-header--phone': isH5 }"
    :aria-label="label || identity.accessibilityLabel || identity.title"
  >
    <button
      v-if="showBack"
      type="button"
      class="flare-conversation-header__icon-button"
      :title="t('common.back')"
      :aria-label="t('common.back')"
      @click="back"
    >
      <FlareIcon name="back" :size="glyphSize" />
    </button>

    <div class="flare-conversation-header__identity">
      <slot name="identity" :identity="identity">
        <button
          v-if="identityAction"
          type="button"
          class="flare-conversation-header__identity-action"
          :disabled="identityAction.enabled === false"
          :title="actionDescription(identityAction)"
          :aria-label="identityActionLabel"
          data-header-action="identity"
          @click="selectAction(identityAction.id, [identityAction])"
        >
          <span class="flare-conversation-header__copy">
            <span class="flare-conversation-header__title">{{ identity.title }}</span>
            <FlareConnectionLabel v-if="connection !== undefined" class="flare-conversation-header__subtitle" :status="connection">
              <span v-if="subtitle" :class="{ 'is-typing': Boolean(identity.typingText) }">{{ subtitle }}</span>
            </FlareConnectionLabel>
            <span
              v-else-if="subtitle"
              class="flare-conversation-header__subtitle"
              :class="{ 'is-typing': Boolean(identity.typingText) }"
            >{{ subtitle }}</span>
          </span>
        </button>
        <template v-else>
          <div class="flare-conversation-header__copy">
            <!-- The heading names the conversation; the member count or typing line sits beside it, not in it. -->
            <h2 class="flare-conversation-header__title">{{ identity.title }}</h2>
            <FlareConnectionLabel v-if="connection !== undefined" class="flare-conversation-header__subtitle" :status="connection">
              <span v-if="subtitle" :class="{ 'is-typing': Boolean(identity.typingText) }">{{ subtitle }}</span>
            </FlareConnectionLabel>
            <span
              v-else-if="subtitle"
              class="flare-conversation-header__subtitle"
              :class="{ 'is-typing': Boolean(identity.typingText) }"
            >{{ subtitle }}</span>
          </div>
        </template>
      </slot>
    </div>

    <nav class="flare-conversation-header__actions" :aria-label="t('conversationHeader.actions')">
      <slot name="actions" :actions="primaryActions" :compact="compact">
        <button
          v-for="action in primaryActions"
          :key="action.id"
          type="button"
          class="flare-conversation-header__icon-button"
          :class="{ 'is-pressed': action.pressed }"
          :disabled="action.enabled === false"
          :title="actionDescription(action)"
          :aria-label="actionDescription(action)"
          :aria-pressed="action.pressed === undefined ? undefined : action.pressed"
          :data-header-action="action.id"
          @click="selectAction(action.id, primaryActions)"
        >
          <slot name="action-icon" :action="action">
            <FlareIcon :name="iconName(action)" :size="glyphSize" />
          </slot>
          <span v-if="action.badge" class="flare-conversation-header__badge">{{ action.badge }}</span>
          <span v-else-if="action.dot" class="flare-conversation-header__dot" aria-hidden="true" />
        </button>
      </slot>

      <FlareActionMenu
        v-if="addActions.length"
        :items="addItems"
        :label="t('conversationHeader.addActions')"
        @select="(id) => selectAction(id, addActions)"
      >
        <button
          type="button"
          class="flare-conversation-header__icon-button"
          :title="t('conversationHeader.addActions')"
          :aria-label="t('conversationHeader.addActions')"
          data-header-menu="add"
        >
          <FlareIcon name="add" :size="glyphSize" />
        </button>
      </FlareActionMenu>

      <button
        v-if="soleOverflowAction"
        type="button"
        class="flare-conversation-header__icon-button"
        :class="{ 'is-pressed': soleOverflowAction.pressed }"
        :disabled="soleOverflowAction.enabled === false"
        :title="actionDescription(soleOverflowAction)"
        :aria-label="actionDescription(soleOverflowAction)"
        :aria-pressed="soleOverflowAction.pressed === undefined ? undefined : soleOverflowAction.pressed"
        :data-header-action="soleOverflowAction.id"
        @click="selectAction(soleOverflowAction.id, overflowActions)"
      >
        <FlareIcon name="more" :size="glyphSize" />
        <span v-if="soleOverflowAction.badge" class="flare-conversation-header__badge">{{ soleOverflowAction.badge }}</span>
        <span v-else-if="soleOverflowAction.dot" class="flare-conversation-header__dot" aria-hidden="true" />
      </button>
      <FlareActionMenu
        v-else-if="overflowActions.length"
        :items="moreItems"
        :label="t('conversationHeader.moreActions')"
        @select="(id) => selectAction(id, overflowActions)"
      >
        <button
          type="button"
          class="flare-conversation-header__icon-button"
          :title="moreMenuLabel"
          :aria-label="moreMenuLabel"
          data-header-menu="more"
        >
          <FlareIcon name="more" :size="glyphSize" />
          <span v-if="moreMenuDot" class="flare-conversation-header__dot" aria-hidden="true" />
        </button>
      </FlareActionMenu>

      <slot name="trailing" />
    </nav>
  </header>
</template>

<style scoped src="./conversation-header.css"></style>
