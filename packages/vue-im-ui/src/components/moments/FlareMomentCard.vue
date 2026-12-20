<script setup lang="ts">
/**
 * A single moment: the author row (a 35 avatar, the name over the time, a ··· key for the moment's options), the text
 * and images at the full width, the location, the always-visible 赞 / 评论 keys, and the likes and comments under them.
 *
 * People and comments are controls only when the host does something with them (`selectAuthor`, `selectLiker`,
 * `selectComment`). Like and comment follow the same rule: a host turns a feature off by not taking its intent, and
 * the card then does not offer it. The ··· key offers share, then delete or report by ownership.
 * The body opens a detail view independently of the image grid. For a photo-only post use the time.
 */
import { playMotion, stopMotion } from "../../composables/motion";
import { ref, computed, getCurrentInstance, watch, onBeforeUnmount } from "vue";
import { NIcon } from "naive-ui";
import { flareDesignTokens } from "@flareim/design-tokens";
import { EllipsisHorizontal, HeartOutline, LocationOutline } from "../../shared/icon-glyphs";
import { flareIcons } from "../../shared/icons";
import FlareAvatar from "../conversation/FlareAvatar.vue";
import FlareImageGrid from "../messages/FlareImageGrid.vue";
import FlareCommentThread from "./FlareCommentThread.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import type { FlareActionItem } from '../../shared/contracts/action-menu';
import type { FlareMoment, FlareMomentComment } from "../../shared/contracts";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";

/** The author's avatar (`component.listAvatarSize`, 35). */
const AVATAR_SIZE = parseFloat(flareDesignTokens.sizes.component.listAvatarSize);

const props = withDefaults(defineProps<{ moment: FlareMoment; likeRevision?: number; canDelete?: boolean; canComment?: boolean; canLike?: boolean; canReport?: boolean; appearance?: 'card' | 'feed' | 'detail'; focusCommentId?: string }>(), { appearance: 'card', canComment: undefined, canLike: undefined });
const emit = defineEmits<{
  (e: "like"): void;
  (e: "comment"): void;
  (e: "delete"): void;
  (e: "report"): void;
  (e: "share"): void;
  (e: "open"): void;
  (e: "openImage", index: number): void;
  (e: "selectAuthor", id: string): void;
  (e: "selectLiker", id: string): void;
  (e: "selectComment", comment: FlareMomentComment): void;
}>();

const menuOpen = ref(false);
const expanded = ref(false);
const likeLabel = ref<HTMLElement>();
watch([() => props.moment.id, () => props.likeRevision, () => props.moment.likedBySelf],
  ([id, revision], [oldId, previous]) => {
    if (!likeLabel.value) return;
    if (id === oldId && revision && revision !== previous) playMotion(likeLabel.value, "peer");
    else stopMotion(likeLabel.value);
  }, { flush: "post" });
onBeforeUnmount(() => { if (likeLabel.value) stopMotion(likeLabel.value); });
const longText = computed(() => (props.moment.text?.length ?? 0) > 280 || (props.moment.text?.split('\n').length ?? 0) > 6);
const likes = computed(() => props.moment.likes ?? []);
const comments = computed(() => props.moment.comments ?? []);
const hasEngagement = computed(() => likes.value.length > 0 || comments.value.length > 0);
const { t } = useFlareI18n();
const { isH5 } = useFlareAdaptiveSafe();
const instance = getCurrentInstance();
const handles = (listener: "onOpen" | "onShare" | "onSelectAuthor" | "onSelectLiker" | "onSelectComment" | "onLike" | "onComment"): boolean =>
  Boolean(instance?.vnode.props?.[listener]) &&
  (!(listener === "onComment" || listener === "onSelectComment") || props.canComment !== false) &&
  (listener !== "onLike" || props.canLike !== false);
// Read from the vnode at render time (like `handles` above), so a host that binds a listener later gets the action.
const hasOptions = (): boolean => handles("onShare") || Boolean(props.canDelete) || Boolean(props.canReport);
function threadListeners(): Record<string, (...args: never[]) => void> {
  const listeners: Record<string, (...args: never[]) => void> = {};
  if (handles("onSelectComment")) listeners.select = (comment: FlareMomentComment) => emit("selectComment", comment);
  if (handles("onSelectAuthor")) listeners.selectAuthor = (id: string) => emit("selectAuthor", id);
  return listeners;
}

function menuItems(): FlareActionItem[] {
  return [
    { id: 'share', label: t('moment.share'), icon: 'share', visible: handles("onShare") },
    { id: 'delete', label: t('common.delete'), icon: 'delete', group: 'danger', visible: Boolean(props.canDelete), danger: true },
    { id: 'report', label: t('common.report'), icon: 'flag', visible: !props.canDelete && Boolean(props.canReport) },
  ];
}
function selectAction(id: string): void {
  if (id === 'share') emit('share');
  else if (id === 'delete') emit('delete');
  else if (id === 'report') emit('report');
}
</script>

<template>
  <article class="flare-moment" :class="[`flare-moment--${appearance}`, { 'is-phone': isH5 }]">
    <header class="flare-moment__heading">
      <!-- The avatar repeats the name button, so it stays out of the Tab sequence and away from screen readers. -->
      <button
        v-if="handles('onSelectAuthor')"
        type="button"
        class="flare-moment__avatar"
        tabindex="-1"
        aria-hidden="true"
        @click="emit('selectAuthor', moment.author.id)"
      >
        <FlareAvatar :user-id="moment.author.id" :display-name="moment.author.name" :avatar-url="moment.author.avatarUrl" :local-path="moment.author.avatarLocalPath" :size="AVATAR_SIZE" />
      </button>
      <div v-else class="flare-moment__avatar">
        <FlareAvatar :user-id="moment.author.id" :display-name="moment.author.name" :avatar-url="moment.author.avatarUrl" :local-path="moment.author.avatarLocalPath" :size="AVATAR_SIZE" />
      </div>
      <div class="flare-moment__who">
        <button v-if="handles('onSelectAuthor')" type="button" class="flare-moment__name is-interactive" @click="emit('selectAuthor', moment.author.id)">{{ moment.author.name }}</button>
        <div v-else class="flare-moment__name">{{ moment.author.name }}</div>
        <button v-if="handles('onOpen') && !moment.text" type="button" class="flare-moment__time" @click="emit('open')">{{ moment.time || t('moment.detailTitle') }}</button>
        <span v-else-if="moment.time" class="flare-moment__time">{{ moment.time }}</span>
      </div>
      <FlareActionMenu v-if="hasOptions()" v-model:open="menuOpen" :items="menuItems()" :label="t('moment.optionsTitle')" titled :navigates="false" @select="selectAction">
        <FlareIconButton
          class="flare-moment__more"
          :icon="EllipsisHorizontal"
          :custom-size="44"
          shape="square"
          variant="plain"
          tint="var(--flare-color-text-primary)"
          :ariaLabel="t('common.more')"
          :title="t('common.more')"
        />
      </FlareActionMenu>
    </header>
    <component
      :is="handles('onOpen') ? 'button' : 'p'" v-if="moment.text"
      :type="handles('onOpen') ? 'button' : undefined"
      class="flare-moment__text" :class="{ 'is-clamped': appearance !== 'detail' && longText && !expanded }"
      @click="handles('onOpen') && emit('open')"
    >{{ moment.text }}</component>
    <button v-if="longText && appearance !== 'detail'" type="button" class="flare-moment__expand" :aria-expanded="expanded" @click="expanded = !expanded">{{ t(expanded ? 'pluginView.collapse' : 'pluginView.expand') }}</button>

    <div v-if="moment.images && moment.images.length" class="flare-moment__media">
      <FlareImageGrid :images="moment.images" @open="(i) => emit('openImage', i)" />
    </div>

    <div v-if="moment.location" class="flare-moment__location">
      <n-icon aria-hidden="true" size="var(--flare-size-icon-size-sm)" :component="LocationOutline" />{{ moment.location }}
    </div>

    <!-- 赞 and 评论 are always on show under the post (prototype K12), each only when the host takes it. -->
    <div v-if="handles('onLike') || handles('onComment')" class="flare-moment__keys">
      <button v-if="handles('onLike')" type="button" class="flare-moment__key" :class="{ 'is-liked': moment.likedBySelf }"
        :aria-pressed="!!moment.likedBySelf" :title="moment.likedBySelf ? t('moment.unlike') : undefined" @click="emit('like')">
        <span ref="likeLabel" class="flare-moment__like-label">
          <n-icon aria-hidden="true" :component="flareIcons.heart" />{{ t(moment.likedBySelf ? 'moment.liked' : 'moment.like') }}
        </span>
      </button>
      <button v-if="handles('onComment')" type="button" class="flare-moment__key" @click="emit('comment')">
        <n-icon aria-hidden="true" :component="flareIcons.comment" />{{ t('common.comment') }}
      </button>
    </div>

    <div v-if="hasEngagement || appearance === 'detail'" class="flare-moment__engagement">
      <div v-if="likes.length" class="flare-moment__likes">
        <n-icon aria-hidden="true" size="var(--flare-size-icon-size-sm)" :component="HeartOutline" class="flare-moment__likes-ico" />
        <span class="flare-moment__likers" role="group" :aria-label="t('moment.likedBy')">
          <template v-for="(l, i) in likes" :key="l.id"
            ><button v-if="handles('onSelectLiker')" type="button" class="flare-moment__liker is-interactive" @click="emit('selectLiker', l.id)">{{ l.name }}</button
            ><span v-else class="flare-moment__liker">{{ l.name }}</span
            ><span v-if="i < likes.length - 1">, </span></template>
        </span>
      </div>
      <h3 v-if="appearance === 'detail'" class="flare-moment__comments-heading">{{ t('moment.commentsTitle') }} <span>{{ comments.length }}</span></h3>
      <p v-if="appearance === 'detail' && !comments.length" class="flare-moment__comments-empty">{{ t('moment.noComments') }}</p>
      <FlareCommentThread v-if="comments.length" :appearance="appearance === 'detail' ? 'detail' : 'inline'" :key="handles('onSelectComment') ? 'interactive' : 'static'" :comments="comments" :focus-comment-id="focusCommentId" v-on="threadListeners()" />
    </div>
  </article>
</template>

<style scoped>
/* The prototype's moment (K5–K12): 20 / 18 padding, the author row, the text and images at the full width. */
.flare-moment {
  display: flex;
  flex-direction: column;
  min-width: 0;
  padding: var(--flare-size-spacing-xl) var(--flare-size-layout-control-pad-xmd);
  border-radius: var(--flare-size-radius-2xl);
  background: var(--flare-color-bg-elevated);
  box-shadow: var(--flare-shadow-card);
}
.flare-moment--feed { border-radius: 0; box-shadow: none; background: var(--flare-color-bg-primary); border-bottom: 1px solid var(--flare-color-border-primary); }
.flare-moment--detail { border-radius: 0; box-shadow: none; background: transparent; }
.flare-moment__heading { display: flex; align-items: center; gap: var(--flare-size-spacing-2sm); min-width: 0; }
.flare-moment__avatar { flex: none; border: none; background: none; padding: 0; font-family: inherit; line-height: 0; }
button.flare-moment__avatar { cursor: pointer; }
.flare-moment__who { flex: 1; min-width: 0; display: flex; flex-direction: column; align-items: flex-start; }
.flare-moment__name {
  display: block;
  min-width: 0;
  padding: 0;
  border: 0;
  background: none;
  font: inherit;
  font-size: var(--flare-text-list-row-font-size);
  line-height: var(--flare-text-list-row-line-height);
  font-weight: var(--flare-size-font-weight-semibold);
  text-align: start;
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}
.is-phone .flare-moment__name { font-size: var(--flare-text-list-row-mobile-font-size); }
.flare-moment__name.is-interactive { cursor: pointer; }
.flare-moment__name.is-interactive:hover { text-decoration: underline; }
.flare-moment__name:focus-visible,
.flare-moment__time:focus-visible,
.flare-moment__text:focus-visible,
.flare-moment__liker:focus-visible,
.flare-moment__key:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; border-radius: 2px; }
.flare-moment__time { font-size: var(--flare-size-font-size-md); line-height: var(--flare-text-list-row-line-height); color: var(--flare-color-text-secondary); overflow-wrap: anywhere; }
.flare-moment__more { flex: none; margin-inline-end: -12px; }
button.flare-moment__time, button.flare-moment__text { padding: 0; border: 0; background: none; text-align: start; font-family: inherit; cursor: pointer; }
/* Rhythm (prototype K10, R6): the text 14 under the author row and 13 above the images; the keys 8 under what is above
   them, 21 under the text (its 13 plus 8). */
.flare-moment__text {
  margin: var(--flare-size-spacing-2md) 0 0;
  font-size: var(--flare-size-font-size-2xl);
  line-height: 1.7;
  color: var(--flare-color-text-primary);
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}
.flare-moment__text.is-clamped { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 6; overflow: hidden; }
.flare-moment__expand { align-self: flex-start; min-height: var(--flare-size-layout-touch-target); border: 0; padding: 0; background: transparent; color: var(--flare-color-primary-text); font: inherit; cursor: pointer; }
.flare-moment__expand:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
.flare-moment__media { margin-top: 13px; }
.flare-moment__location {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  margin-top: var(--flare-size-spacing-sm);
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-primary-text);
}
/* 赞 / 评论 (K12, R6): 18 glyph, 16 / 500 secondary text, keys 44 high padded 0 10 (the glyph on x28), 6 apart. */
.flare-moment__keys { display: flex; flex-wrap: wrap; gap: var(--flare-size-spacing-2xs); margin-top: var(--flare-size-spacing-sm); }
.flare-moment__text + .flare-moment__keys { margin-top: 21px; }
.flare-moment__key {
  display: inline-flex; align-items: center; gap: var(--flare-size-spacing-2xs);
  min-height: var(--flare-size-layout-touch-target-min); padding: 0 var(--flare-size-spacing-2sm); border: 0; border-radius: var(--flare-size-radius-md); background: transparent;
  color: var(--flare-color-text-secondary); font: inherit; font-size: var(--flare-size-font-size-2xl); font-weight: var(--flare-size-font-weight-medium);
  cursor: pointer;
}
.flare-moment__like-label { display: inline-flex; align-items: center; gap: inherit; }
.flare-moment__key :deep(.n-icon) { font-size: 18px; }
.flare-moment__key.is-liked { color: var(--flare-color-primary-text); }
/* 互动区与正文之间要有分界，但一条线就够：卡片已经是这条动态的容器了，里面不需要第二个容器。 */
.flare-moment__engagement {
  display: grid;
  gap: var(--flare-size-spacing-xs);
  margin-top: var(--flare-size-spacing-2xs);
  padding-top: var(--flare-size-spacing-xs);
  border-top: 1px solid var(--flare-color-border-primary);
}
.flare-moment__comments-heading { display: flex; align-items: baseline; gap: var(--flare-size-spacing-xs); margin: var(--flare-size-spacing-sm) 0 0; font-size: var(--flare-size-font-size-md); font-weight: var(--flare-size-font-weight-semibold); }
.flare-moment__comments-heading span, .flare-moment__comments-empty { color: var(--flare-color-text-tertiary); font-size: var(--flare-size-font-size-sm); font-weight: var(--flare-size-font-weight-regular); }
.flare-moment__comments-empty { margin: var(--flare-size-spacing-sm) 0; }
.flare-moment__likes {
  display: flex;
  align-items: baseline;
  gap: 6px;
  font-size: var(--flare-size-font-size-md);
  line-height: 1.5;
}
.flare-moment__likes-ico { color: var(--flare-color-error-text); position: relative; top: 2px; flex: 0 0 auto; }
.flare-moment__likers { color: var(--flare-color-primary-text); }
.flare-moment__liker { padding: 0; border: 0; background: none; font: inherit; color: inherit; }
.flare-moment__liker.is-interactive { cursor: pointer; }
.flare-moment__liker.is-interactive:hover { text-decoration: underline; }
</style>
