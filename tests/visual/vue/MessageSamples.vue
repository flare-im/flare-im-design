<script setup lang="ts">
import { defineComponent, h } from 'vue';
import { FlareCallRecordCard, FlareMessageList, FlareRedPacketCard, FlareUiProvider } from '@flareim/design-vue/components';
import { provideFlareMessageRenderers } from '@flareim/design-vue/composables';
import { defaultMessageLifecycle, type MessageLike, type MessageMediaDownloadUiState } from '@flareim/design-vue/contracts';
import scenario from '../../../spec/scenarios/message-samples.json';

type SampleRow = Pick<MessageLike, 'senderId' | 'readSummary' | 'replyTo' | 'quotePreview' | 'quoteSenderName' | 'cardPresentation'> & {
  id: string;
  senderName: string;
  time: string;
  status: string;
  content: Record<string, unknown> & { contentType: string };
  downloadStatus?: string;
  ephemeral?: string;
  isRecalled?: boolean;
  unreadDivider?: boolean;
  uploadProgress?: number;
  transfer?: string;
};

const query = new URLSearchParams(location.search);
const sample = scenario.cases.find(({ id }) => id === query.get('case')) ?? scenario.cases[0];
const rows: readonly SampleRow[] = sample.rows;
const theme = query.get('theme') === 'dark' ? 'dark' : 'light';
const inset = Object.fromEntries(['left', 'top', 'width', 'height'].map(key => [
  key, query.has(key) ? `${Number(query.get(key))}px` : undefined,
]));
const renderers = {
  'custom:plugin.call.record': defineComponent({
    props: ['content', 'isSelf', 'senderName'],
    setup: props => () => {
      const card = props.content.custom;
      const [minutes, seconds] = (card.duration ?? '0:0').split(':').map(Number);
      return h(FlareCallRecordCard, {
        media: card.video ? 'video' : 'audio',
        scope: card.group ? 'group' : 'single',
        state: card.live ? 'ongoing' : 'ended',
        endReason: card.result,
        durationSeconds: minutes * 60 + seconds,
        viewerIsInitiator: props.isSelf,
        joinedCount: card.count,
        initiatorName: card.group ? (props.isSelf ? "我" : props.senderName) : undefined,
        canJoin: Boolean(card.canJoin),
        canCallBack: !card.group,
      });
    },
  }),
  'custom:plugin.redpacket.card': defineComponent({
    props: ['content'],
    setup: props => () => h(FlareRedPacketCard, {
      blessing: props.content.custom.title,
      brandName: 'Flare 红包',
      state: 'unopened',
      statusLabel: props.content.custom.statusLabel,
      onOpen: () => {},
    }),
  }),
};
provideFlareMessageRenderers(renderers);

function assets(value: unknown): unknown {
  if (typeof value === 'string' && value.startsWith('./message-samples-media/')) {
    return new URL(`/spec/scenarios/${value.slice(2)}`, location.origin).href;
  }
  if (Array.isArray(value)) return value.map(assets);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([key, child]) => [key, assets(child)]));
  }
  return value;
}

const messages: MessageLike[] = rows.filter(row => !row.unreadDivider).map((row, index) => {
  let kind = row.content.contentType;
  const payload = assets(row.content[kind]) as Record<string, unknown>;
  if (kind === 'app_card' && typeof payload.cardType === 'string' && payload.cardType !== 'generic') {
    kind = payload.cardType;
  }
  if (kind === 'file') payload.fileSize = payload.sizeBytes;
  if (kind === 'audio' && payload.url === 'https://media.example.invalid/preview.m4a') {
    payload.url = new URL(`/sample-voice.wav?seconds=${payload.durationSeconds}`, location.origin).href;
  }
  if (kind === 'forward' && Array.isArray(payload.items)) {
    payload.items = payload.items.map(({ senderName, ...item }) => ({ ...item, sourceSenderName: senderName }));
  }
  if (kind === 'custom') {
    payload.type = payload.customType;
    payload.description = payload.title;
  }
  const timestamp = Date.parse(`2025-12-13T${row.time || '00:00'}:00+08:00`);
  return {
    serverId: row.id, clientMsgId: row.id, timelineKey: row.id, conversationSeq: index + 1,
    senderId: row.senderId, senderDisplayName: row.senderName,
    createdAt: timestamp, clientCreatedAt: timestamp, timelineSortTs: timestamp,
    messageType: 0, content: { ...payload, contentType: kind, [kind]: payload },
    status: row.status as MessageLike['status'],
    isRead: row.status === 'read', isRecalled: Boolean(row.isRecalled),
    cardPresentation: assets(row.cardPresentation) as MessageLike["cardPresentation"],
    readSummary: row.readSummary, replyTo: row.replyTo, quotePreview: row.quotePreview,
    quoteSenderName: row.quoteSenderName,
    localState: row.uploadProgress ? { uploading: true, uploadProgress: row.uploadProgress, uploadPaused: row.transfer === "paused" } : undefined,
    lifecycle: row.ephemeral ? {
      ...defaultMessageLifecycle, ephemeral: row.ephemeral as 'readOnce' | 'burnAfterRead' | 'expired',
    } : undefined,
  };
});
const downloadStates: Record<string, MessageMediaDownloadUiState> = {};
for (const { id, downloadStatus } of rows) {
  if (downloadStatus === 'done') downloadStates[id] = 'downloaded';
  if (downloadStatus === 'moved') downloadStates[id] = 'moved';
}
const menu = {
  availability: (message: MessageLike) => ({ canCopy: message.content?.contentType === "rich_text" }),
  resolveMediaAction: ({ message }: { message: MessageLike }) => downloadStates[message.clientMsgId] === "downloaded" ? "locate" as const : "save" as const,
};
const unread = rows.findIndex(row => row.unreadDivider);
const unreadFromId = unread >= 0 ? rows[unread + 1]?.id : undefined;
const active = sample.scene !== 'projection' && sample.id !== 'all-apps';
const projectedActions = rows.flatMap(({ cardPresentation: card }) => [
  ...(card?.headerAction ? [card.headerAction.action] : []),
  ...(card?.actions ?? []).map(item => item.action),
]);

</script>

<template>
  <FlareUiProvider :theme-mode="theme" locale="zh-CN">
    <main :style="inset" :data-case="sample.id">
      <FlareMessageList
        :conversation-id="sample.id"
        :conversation-kind="sample.conversationKind === 'group' ? 'group' : 'single'"
        :messages="messages"
        :has-older="false"
        :unread-from-id="unreadFromId"
        :media-download-states="downloadStates"
        :menu-config="menu"
        :show-self-avatar="false"
        current-user-id="me"
        :available-intents="['openFile', 'cardOpen', 'readReceiptOpen', 'mediaAction', 'resend', 'resumeUpload', 'cancelUpload', 'openEphemeral', ...projectedActions, ...(active ? ['vote', 'openPollDetails', 'taskToggle'] as const : [])]"
        @intent="() => {}"
      />
    </main>
  </FlareUiProvider>
</template>

<style>
html, body { margin: 0; width: 100%; height: 100%; background: var(--flare-color-bg-primary); }
main[data-case] { position: absolute; inset: 0; display: flex; flex-direction: column; }
</style>
