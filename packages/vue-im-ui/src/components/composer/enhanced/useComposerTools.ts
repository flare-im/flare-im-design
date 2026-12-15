import { computed, type Component, type ComputedRef } from "vue";
import {
  FLARE_COMPOSER_ACTION_ICONS,
  FLARE_DEFAULT_COMPOSER_ACTION_IDS,
  composerToolAvailable,
  labelComposerActions,
  resolveComposerActions,
  type FlareComposerCapabilities,
  type FlareComposerToolId,
} from "../../../shared/contracts/composer";
import type { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import type { FlareComposerAttachAction } from "../EnhancedComposer.vue";

/** The toolbar tools and "+" actions the composer offers, from the host's capabilities and actions. */
export function useComposerTools(
  props: {
    readonly capabilities?: FlareComposerCapabilities;
    readonly actions?: FlareComposerAttachAction[];
    readonly actionsLoading?: boolean;
    readonly sendBlocked?: boolean;
    readonly richMode: boolean;
    readonly editing: boolean;
  },
  t: ReturnType<typeof useFlareI18n>["t"],
  voiceAvailable: ComputedRef<boolean>,
  disabledReason: ComputedRef<string | undefined>,
) {
  // ── Toolbar tools (host availability; omitted shows every tool) ─────────────
  function toolAvailable(tool: FlareComposerToolId): boolean {
    return composerToolAvailable(props.capabilities, tool);
  }
  const emojiToolAvailable = computed(() => toolAvailable("emoji"));
  /** 单聊不摆 @:由会话的能力位决定,不看名册空不空(群聊名册加载中也是空的)。 */
  const mentionToolAvailable = computed(() => props.capabilities?.mentions !== false && toolAvailable("mention"));
  const voiceToolAvailable = computed(() => voiceAvailable.value && toolAvailable("voice"));
  const imageToolAvailable = computed(() => toolAvailable("image"));
  // The draft's formatting is independent of the original source being edited.
  const richTextToolAvailable = computed(() => !props.editing && toolAvailable("richText"));
  const attachmentsToolAvailable = computed(() => toolAvailable("attachments"));
  /** Rich mode is the host's, but a composer without the rich-text tool does not present it. */
  const richActive = computed(() => props.richMode && richTextToolAvailable.value);

  // ── "+" actions: the built-in features of the panel, the same set and order on every platform ──
  // 视频 composer 自己就能拾取(PICKER_INTENTS.video,accept video/*),所以默认集里给得出这一格。
  const defaultAttachActions: FlareComposerAttachAction[] = FLARE_DEFAULT_COMPOSER_ACTION_IDS.map((id) => ({
    id, icon: FLARE_COMPOSER_ACTION_ICONS[id], kind: "feature",
  }));
  const moreActions = computed(() => {
    const actions = labelComposerActions<FlareComposerAttachAction>(resolveComposerActions<Component | string>({
      defaults: defaultAttachActions,
      capabilities: props.capabilities,
      actions: props.actions,
    }), t).filter((action) => voiceAvailable.value || (action.intent ?? action.id) !== "voice");
    const reason = disabledReason.value;
    return !reason ? actions : actions.map(action => {
      if (props.sendBlocked && voiceToolAvailable.value && (action.intent ?? action.id) === "voice") return action;
      return { ...action, enabled: false, disabledReason: action.disabledReason || reason };
    });
  });
  /** "+" is offered only while it has something to show: an emptied menu closes it and hides the key. */
  const moreAvailable = computed(() => attachmentsToolAvailable.value && (moreActions.value.length > 0 || props.actionsLoading === true));
  return {
    emojiToolAvailable, mentionToolAvailable, voiceToolAvailable, imageToolAvailable, richTextToolAvailable,
    richActive, moreActions, moreAvailable,
  };
}
