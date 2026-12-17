<script setup lang="ts">
import { computed } from "vue";
import { linkMismatch, safeExternalUrl } from "../../../../shared/contracts/url-safety";
import type { ContentElem } from "../../../../utils/contentElem";
import { pickNestedPayload } from "../../../../utils/contentElem";
import { readString } from "../../../../utils/contentData";
import { useFlareI18n } from "../../../../shared/i18n/useFlareI18n";
import { flareMeAppCopy } from "../../../../utils/meMenu";
import FlareBlockedLink from "../../standalone/FlareBlockedLink.vue";
import FlareLinkCardMessage from "../../standalone/FlareLinkCardMessage.vue";

// Timeline adapter: link_card payload → the contract body. Only http(s) links become anchors
// (javascript:/data: and unparsable URLs render as an inert card) — the security boundary stays here.
const props = defineProps<{ content: ContentElem; isSelf: boolean }>();
const { t, locale } = useFlareI18n();

const payload = computed(() => {
  const nested = pickNestedPayload(props.content, "link_card");
  return Object.keys(nested).length ? nested : (props.content as Record<string, unknown>);
});

const rawUrl = computed(() => readString(payload.value, "url"));
const description = computed(() => readString(payload.value, "description", "subtitle"));
const siteName = computed(() => readString(payload.value, "siteName", "site_name"));
const readingTime = computed(() => readString(payload.value, "readingTimeLabel"));
const thumbnailUrl = computed(() => readString(payload.value, "thumbnailUrl", "thumbnail_url"));

const safeHref = computed(() => safeExternalUrl(rawUrl.value));
const parsedUrl = computed(() => safeHref.value ? new URL(safeHref.value) : null);
const rawTitle = computed(() => readString(payload.value, "title"));
const mismatch = computed(() => linkMismatch(safeHref.value, siteName.value)
  ?? (/^https?:\/\//i.test(rawTitle.value) || !/\s/.test(rawTitle.value)
    ? linkMismatch(safeHref.value, rawTitle.value)
    : null));
const host = computed(() => parsedUrl.value?.hostname.replace(/^www\./i, "") ?? "");
const siteLabel = computed(() => mismatch.value?.source ?? siteName.value);
const title = computed(() => rawTitle.value || siteLabel.value || host.value || rawUrl.value || t("composer.link"));
const subtitle = computed(() => description.value || (siteLabel.value !== title.value ? siteLabel.value : ""));
const domain = computed(() => {
  if (mismatch.value) return t("linkCardViewAddress");
  if (parsedUrl.value && siteLabel.value) return [siteLabel.value, readingTime.value].filter(Boolean).join(" · ");
  if (!parsedUrl.value) return siteName.value || rawUrl.value.slice(0, 48);
  const path = parsedUrl.value.pathname === "/" ? "" : parsedUrl.value.pathname;
  const full = `${host.value}${path}${parsedUrl.value.search}`;
  return full.length > 54 ? `${full.slice(0, 52)}…` : full;
});
const linkAttrs = computed(() => {
  if (mismatch.value) return { mismatch: mismatch.value };
  if (safeHref.value) return { target: "_blank", rel: "noopener noreferrer", title: title.value };
  return { role: "group", "aria-label": [title.value, subtitle.value, rawUrl.value].filter(Boolean).join("，") };
});
</script>

<template>
  <component
    :is="mismatch ? FlareBlockedLink : safeHref ? 'a' : 'div'"
    class="im-link-card"
    :href="mismatch ? undefined : safeHref ?? undefined"
    v-bind="linkAttrs"
  >
    <FlareLinkCardMessage :title="title" :domain="domain" :thumb="mismatch ? undefined : thumbnailUrl" :description="subtitle"
      :source="mismatch ? flareMeAppCopy(locale, 'chat.linkSourceWarning') : siteLabel"
      :warning="!!mismatch" />
  </component>
</template>

<style scoped>
.im-link-card { display: inline-block; max-width: 100%; text-decoration: none; color: inherit; }
</style>
