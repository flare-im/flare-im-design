<script setup lang="ts">
/** Composes compiled-in Kit components over inert, already-resolved props. No SDK or target interpretation. */
// The compiled-in renderers: redPacket.card (the envelope) and redPacket.review (the send confirmation, §4.3 of
// docs/plugin-experience.md).
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { computed } from "vue";
import FlareRedPacketCard from "../FlareRedPacketCard.vue";
import FlareRedPacketReview from "../FlareRedPacketReview.vue";
import type { FlarePluginViewModel } from "../../../shared/contracts/plugin-ui";
import { flareRedPacketCardState, type FlareRedPacketKind, type FlareRedPacketStatus } from "../../../shared/contracts/red-packet";
const props=defineProps<{view:FlarePluginViewModel;busy?:boolean}>();
const emit=defineEmits<{request:[id:string]}>();
const p=computed(()=>props.view.presentation!.props);
const bound=(key:string)=>{const id=props.view.presentation?.actions[key];return props.view.actions.find(a=>a.id===id);};
const object=(v:unknown):Record<string,unknown> => v!==null&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:{};
const text=(v:unknown)=>typeof v==='string'?v:'';
const journalUnknown=computed(()=>object(p.value.journal).known===false);
const { t } = useFlareI18nOptional();
const cardProgress = computed(() => {
  const { owner, status, claimedCount, shareCount } = p.value;
  if (status === 'closing') return t("redPacket.closing");
  if (status !== 'open' || owner !== true || !bound('open') || !Number.isSafeInteger(claimedCount) || !Number.isSafeInteger(shareCount)) return;
  return t("redPacket.progress", { claimed: Number(claimedCount), shares: Number(shareCount) });
});
const cardState=computed(()=>flareRedPacketCardState({status:text(p.value.status) as FlareRedPacketStatus,claimedByMe:p.value.claimedByMe===true,tapAction:p.value.canClaim===false?'details':'open'}));
function requestOpen(){const a=bound('open');if(a&&!props.busy&&!journalUnknown.value)emit('request',a.id);}
function requestSubmit(){const a=bound('submit');if(a&&!props.busy&&!journalUnknown.value)emit('request',a.id);}
</script>
<template>
  <FlareRedPacketReview v-if="view.presentation?.renderer==='redPacket.review'" :amount="text(p.amount)" :kind-label="text(p.kindLabel)||undefined" :blessing="text(p.blessing)||undefined" :submit-label="bound('submit')?.label" :busy="busy" @submit="requestSubmit" />
  <FlareRedPacketCard v-else :blessing="text(p.blessing)" :brand-name="text(p.brandName)" :kind="(text(p.kind)||'normal') as FlareRedPacketKind" :state="cardState" :status-label="cardProgress" :busy="busy" :disabled="!bound('open')" @open="requestOpen">
    <template v-if="$slots.quote" #quote><slot name="quote" /></template>
  </FlareRedPacketCard>
</template>
