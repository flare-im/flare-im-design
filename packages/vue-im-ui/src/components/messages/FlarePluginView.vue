<script lang="ts">
import type { SchemaSelection, SchemaSelectionLabels } from "../form/schema-selections";
import type { FlarePluginFormError, FlarePluginFormSection, FlarePluginImageSource, FlarePluginUpgradeStatus, FlarePluginFileState, FlarePluginLocationState, FlarePluginInput, FlarePluginMember, FlarePluginProtectedMediaState, FlarePluginResolveUser, FlarePluginRowsLayout, FlarePluginViewInset, FlarePluginViewModel } from "../../shared/contracts/plugin-ui";

// A plugin card: the core SDK's resolved view drawn as a kit business card (spec PluginView,
// spec/plugin-view-vectors.json). Inert: nothing here reads paths, evaluates or calls the network;
// actions go out as opaque ids with the viewer's selection or form values, and the host invokes.
// The shell is the message's card surface (the timeline draws no bubble around it); menu actions open
// from the title row's ⋯ key; an unavailable reason adds its line, led by the envelope's displayName.
export interface FlarePluginViewProps {
  view: FlarePluginViewModel;
  /** Collapse long choice lists on message cards until the reader expands them. */
  summarizeChoices?: boolean;
  encodeQr?: (token: string) => Promise<string>;
  /** Kit icon name before the title. */
  icon?: string;
  /** The envelope's displayName (the plugin's name): leads the unavailable reason line. */
  displayName?: string;
  /** The viewer's user id: their entries rows carry the "me" tag. */
  viewerId?: string;
  /** The whole card is busy: every action, choice and submit is disabled. */
  busy?: boolean;
  /** The action in flight: its key spins; leaving the action settles it as a fallback for `settleToken`. */
  busyActionId?: string;
  /** Failure text from the host. */
  error?: string;
  /** Hide only the outer banner; open forms still receive the error and settlement signal. */
  showError?: boolean;
  /** An external host notification may present errors while settlement still uses `error`. */
  errorPresentation?: "inline" | "external";
  /** Render persistent plugin guidance as ordinary text in message-owning hosts. */
  notePresentation?: "tinted" | "plain";
  /**
   * `message` is the timeline card (default). `admin` moves the explanations that lead a page into the admin
   * help popover (flow layout: the page head) and the warnings into the list notice, clamped to two lines.
   */
  presentation?: "message" | "admin";
  /** No card shell or title row (detail sheet, admin page). */
  embedded?: boolean;
  /**
   * Where the view sits: `sheet` gives it the bottom-sheet insets (md / lg / xl) for a view put straight into a sheet,
   * `sheetTop` the same without the bottom one for a view with more of the sheet under it (a preface above
   * PluginForm). Pads every state: the embedded body, available or not, and a card shell kept in a sheet.
   */
  inset?: FlarePluginViewInset;
  /** How a rows block draws: the kit DataTable (console admin lists) or one item per row (plugin pages). */
  rowsLayout?: FlarePluginRowsLayout;
  /** Fill an administrative list viewport; ordinary cards and notes keep their natural height. */
  contentLayout?: "flow" | "list";
  /** Administrative row presenters may place the same page actions in their list toolbar. */
  actionsPlacement?: "footer" | "rows";
  /**
   * Visual grouping only; forms, confirmations and action guards keep the same runner. `roles` is the plugin page's
   * layout (docs/plugin-experience.md R2): each action placed by its role and the page archetype.
   */
  actionLayout?: "inline" | "compact" | "list" | "roles";
  /**
   * Roles layout on a view of actions only (the account appearance, R2.1 / §5.1): place them as an overview page and
   * draw one part — `quick` the quick keys row, `lists` the list cards and the danger card.
   */
  overviewPart?: "quick" | "lists";
  /** The host is offline: every action is disabled (not hidden) and the primary says when it comes back (R8). */
  offline?: boolean;
  /** An authorized read opens in a local page even while commands wait for the network. */
  offlineDetail?: boolean;
  /** Page hosts give long action forms their own full-height editor. */
  formPresentation?: "sheet" | "page";
  /** Host-owned grouping for administrative forms; validation and values are unchanged. */
  formSections?: (actionId: string) => readonly FlarePluginFormSection[] | undefined;
  /** Formats timestamps (epoch milliseconds); absent keeps the kit's default. */
  formatTime?: (ms: number) => string;
  /** In list rows, pair secondary values with their declared column labels. */
  labelRows?: boolean;
  /** A page may expose one eligible, non-sensitive action form directly in the document. */
  inlineFormActionId?: string;
  /** Optional visual heading for an eligible inline form; never changes action eligibility. */
  inlineFormTitle?: string;
  /** Supporting instructions immediately before the same inline form. */
  inlineFormDescription?: string;
  resolveUser?: FlarePluginResolveUser;
  /** Candidates for members inputs in action forms. */
  members?: FlarePluginMember[];
  membersLoading?: boolean;
  membersRevision?: number;
  membersError?: string;
  onMemberSearch?: (query: string) => void;
  onMembersRetry?: () => void;
  /** The host's validation errors for the open action form. */
  formErrors?: FlarePluginFormError[];
  fileStates?: Record<string, FlarePluginFileState>;
  /** Location inputs: the host's fix, a running locate or a failure, by input id. */
  locationStates?: Record<string, FlarePluginLocationState>;
  /** Initial values for the action/row selected by the user; captured once when opening. */
  formInitialValues?: (
    actionId: string,
    row?: { key: string; input: unknown },
  ) => Record<string, unknown> | undefined;
  /** Lets a host name the form submit button independently of its opening action. */
  formSubmitLabel?: (actionId: string) => string | undefined;
  /** Host presentation for one action form, with the same declared input IDs. */
  actionFormInput?: (actionId: string, input: FlarePluginInput) => FlarePluginInput;
  validateField?: (id: string, values: Readonly<Record<string, unknown>>) => string | undefined;
  formSelections?: Record<string, SchemaSelection>;
  formChangeActions?: ReadonlyArray<string>;
  selectionLabels?: SchemaSelectionLabels;
  /** The scale the host knows for an asset, for a money value whose data holds none. */
  assetScale?: (assetId: string) => number | undefined;
  /** What the host has for each protected media item, by item id. */
  protectedMedia?: Record<string, FlarePluginProtectedMediaState>;
  /** Turns an image block's asset path or private file id into what the host fetched (blob:, https: or data:image). */
  resolveImage?: (source: FlarePluginImageSource) => string | undefined | Promise<string | undefined>;
  /** upgrade_required: update.plugin_upgrade_status for the view's minBuild (FlarePluginUpgradeNotice). */
  upgradeStatus?: FlarePluginUpgradeStatus | null;
  /** upgrade_required: opens the update flow; without it the notice has no update key. */
  onUpdate?: () => void;
  /** The update flow is opening. */
  upgradeBusy?: boolean;
  /**
   * The host's settle signal: incremented once per finished action, after that result's `error` / `formErrors`
   * are set. Each change settles the optimistic choice and a submitted form (spec rules.settle).
   */
  settleToken?: number;
}
</script>

<script setup lang="ts">
import FlarePluginQr from "../scan/FlarePluginQr.vue";
import FlareAdminHelp from "../data/FlareAdminHelp.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import FlareButton from "../general/FlareButton.vue";
import FlareIcon from "../general/FlareIcon.vue";
import FlareStatusBanner from "../general/FlareStatusBanner.vue";
import PluginSimpleBlock from "./plugin/PluginSimpleBlock.vue";
import PluginTextBlock from "./plugin/PluginTextBlock.vue";
import PluginBannerBlock from "./plugin/blocks/PluginBannerBlock.vue";
import PluginStepsBlock from "./plugin/blocks/PluginStepsBlock.vue";
import FlarePluginUpgradeNotice from "./FlarePluginUpgradeNotice.vue";
import FlareResultView from "./FlareResultView.vue";
import PluginFieldList from "./plugin/PluginFieldList.vue";
import { flarePluginActionRole } from "../../shared/contracts/plugin-experience";
import { flareIcons } from "../../shared/icons";
import FlareIconButton from "../general/FlareIconButton.vue";
import MessageCardQuote from "./MessageCardQuote.vue";
import FlareResolvedPresentation from "./presentation/FlareResolvedPresentation.vue";
import type { FlarePluginActionPayload, FlarePluginQrRefresh, FlarePluginFileAction, FlarePluginLocationAction, FlarePluginProtectedMediaRead, FlarePluginReferenceRequest } from "../../shared/contracts/plugin-ui";
import PluginViewActions from "./plugin/PluginViewActions.vue";
import PluginViewBlock from "./plugin/PluginViewBlock.vue";
import PluginViewDialogs from "./plugin/PluginViewDialogs.vue";
import { usePluginView } from "./plugin/usePluginView";

const props = withDefaults(
  defineProps<FlarePluginViewProps>(),
  {
    icon: undefined,
    displayName: undefined,
    viewerId: undefined,
    busy: false,
    busyActionId: undefined,
    error: undefined,
    errorPresentation: "inline",
    showError: true,
    embedded: false,
    inset: "none",
    rowsLayout: "table",
    contentLayout: "flow",
    presentation: "message",
    actionsPlacement: "footer",
    actionLayout: "inline",
    overviewPart: undefined,
    formPresentation: "sheet",
    labelRows: false,
    resolveUser: undefined,
    members: () => [],
    formErrors: () => [],
    settleToken: 0,
    resolveImage: undefined,
    upgradeStatus: undefined,
    onUpdate: undefined,
    upgradeBusy: false,
    offline: false,
  },
);
const emit = defineEmits<{
  interactionChange: [active: boolean];
  /** The result view's done key (R7): the host pops back to the page that started the flow, or closes. */
  done: [];
  action: [actionId: string, payload: FlarePluginActionPayload];
  fileAction: [event: FlarePluginFileAction];
  /** A location input's locate or clear key: the host runs the page's locationOnce action into the input. */
  locationAction: [event: FlarePluginLocationAction];
  /** "See all", the card's view details key (or a row of an admin table, with its key and the detail operation's input). */
  openDetail: [row?: { key: string; input: unknown }];
  /** Admin tables: the next page from `cursor` of operation `source`. */
  loadMore: [cursor: string, source: string];
  selectionSearch: [id: string, query: string];
  selectionRetry: [id: string];
  selectionMore: [id: string];
  /** A reference input of the open form wants its options; answer through `formSelections`. */
  referenceLoad: [request: FlarePluginReferenceRequest];
  /** A protected media read with its stated reason: the host runs and audits it, then fills `protectedMedia`. */
  protectedMediaRead: [read: FlarePluginProtectedMediaRead];
  /** An expired QR code's refresh: the host runs the query and passes back a view with the fresh code. */
  qrRefresh: [request: FlarePluginQrRefresh];
}>();
const ctx = usePluginView(props, emit);
defineExpose({ runAction: ctx.runAction });
const {
  OverviewCard,
  adminFlow,
  adminLayout,
  detailKey,
  detailLocked,
  firstRowsIndex,
  footerKeys,
  inlineFormAction,
  itemGroups,
  locked,
  menuItems,
  offlineCaption,
  packetOwnsQuote,
  phone,
  placed,
  places,
  presentationRequest,
  quoteShown,
  reasonLine,
  result,
  resultActions,
  resultFacts,
  run,
  runMenu,
  runOwned,
  sectionCollapsed,
  shownFields,
  specialPresentation,
  statusCard,
  t,
  titleIcon,
  upgradeRequired,
  variantOf,
  whyId,
  whyOf,
} = ctx;
</script>

<template>
  <section
    class="flare-plugin-view"
    :class="{
      'is-presentation': specialPresentation,
      [`has-actions-${actionLayout}`]: actionLayout !== 'inline',
      'is-embedded': embedded,
      'is-list-layout': contentLayout === 'list' && firstRowsIndex >= 0,
      'is-inset-sheet': inset === 'sheet',
      'is-inset-sheet-top': inset === 'sheetTop',
      'is-unavailable': !view.available,
      'is-admin-flow': adminFlow,
    }"
    :aria-label="view.title || undefined"
    :aria-busy="busy || Boolean(busyActionId)"
  >
    <!-- A quoted reply sits inside the card shell, above the title row. -->
    <div
      v-if="($slots.quote || quoteShown) && !embedded && !packetOwnsQuote"
      class="flare-plugin-view__quote"
      data-plugin-quote="true"
    >
      <slot name="quote"
        ><MessageCardQuote
          v-if="quoteShown"
          :preview="quoteShown.preview()"
          :locate="quoteShown.locate()"
      /></slot>
    </div>
    <header
      v-if="!embedded && !specialPresentation"
      class="flare-plugin-view__head"
    >
      <FlareIcon
        v-if="titleIcon"
        class="flare-plugin-view__icon"
        :name="titleIcon"
        size="sm"
      />
      <strong class="flare-plugin-view__title">{{ view.title }}</strong>
      <FlareButton
        v-if="detailKey() && !footerKeys.length"
        class="flare-plugin-view__detail"
        variant="quiet"
        size="sm"
        appearance="text"
        :disabled="detailLocked"
        data-detail-key="true"
        @click="emit('openDetail')"
      >
        <span>{{ t("pluginView.detail") }}</span>
        <FlareIcon name="chevron-right" size="sm" aria-hidden="true" />
      </FlareButton>
      <FlareActionMenu
        v-if="menuItems.length"
        :items="menuItems"
        :label="t('pluginView.more')"
        placement="bottom-end"
        @select="runMenu"
      >
        <FlareIconButton
          class="flare-plugin-view__more"
          :icon="flareIcons.more"
          :ariaLabel="t('pluginView.more')"
          :title="t('pluginView.more')"
          size="sm"
          :disabled="locked"
          data-plugin-menu="true"
        />
      </FlareActionMenu>
    </header>
    <!-- Embedded there is no title row: an unavailable view still says what it was. -->
    <p
      v-else-if="!view.available && view.title"
      class="flare-plugin-view__unavailable"
      data-unavailable-title="true"
    >
      {{ view.title }}
    </p>
    <!-- A contribution this build cannot draw: the line and, when a newer build is offered, the update key. -->
    <FlarePluginUpgradeNotice
      v-if="upgradeRequired"
      variant="card"
      :status="upgradeStatus"
      :on-update="onUpdate"
      :busy="upgradeBusy"
    />
    <p
      v-else-if="!view.available && reasonLine"
      class="flare-plugin-view__reason"
      data-unavailable-reason="true"
    >
      {{ reasonLine }}
    </p>
    <FlareResolvedPresentation
      v-if="specialPresentation"
      :view="view"
      :busy="locked"
      @request="presentationRequest"
    >
      <template v-if="packetOwnsQuote && $slots.quote" #quote
        ><slot name="quote"
      /></template>
    </FlareResolvedPresentation>
    <p
      v-if="specialPresentation && reasonLine"
      class="flare-plugin-view__reason"
      data-unavailable-reason="true"
    >
      {{ reasonLine }}
    </p>
    <FlarePluginQr v-if="view.available && view.presentation?.renderer === 'flare.qr'" :token="typeof view.presentation.props.token === 'string' ? view.presentation.props.token : undefined" :ttl-ms="typeof view.presentation.props.ttlMs === 'number' ? view.presentation.props.ttlMs : undefined" :caption="typeof view.presentation.props.caption === 'string' ? view.presentation.props.caption : undefined" :encode-qr="encodeQr" />
    <template v-if="view.available && !specialPresentation">
      <div
        v-if="adminLayout.header.length"
        class="flare-plugin-view__help"
        data-admin-help="true"
      >
        <FlareAdminHelp :label="t('plugin.admin.help')">
          <div class="flare-plugin-view__help-body">
            <template v-for="(helpBlock, helpIndex) in adminLayout.header" :key="helpIndex">
              <PluginTextBlock v-if="helpBlock.kind === 'text'" :block="helpBlock" />
              <PluginSimpleBlock v-else-if="helpBlock.kind === 'note'" :block="helpBlock" />
            </template>
          </div>
        </FlareAdminHelp>
      </div>
      <FlareResultView
        v-if="result && resultFacts"
        class="flare-plugin-view__result"
        :title="resultFacts.title"
        :tone="resultFacts.tone"
        :amount="resultFacts.amount"
        :description="resultFacts.description"
        :details="shownFields"
        :busy="locked"
        :data-result-unknown="resultFacts.unknown ? 'true' : undefined"
        data-block="result"
        @done="emit('done')"
      >
        <template #actions>
        <FlareButton
          v-for="action in resultActions"
          :key="action.id"
          class="flare-plugin-view__result-key"
          variant="secondary"
          :block="phone"
          :label="action.label"
          :loading="busyActionId === action.id"
          :disabled="locked || Boolean(action.disabledReason)"
          :aria-describedby="whyId(action)"
          :data-action-id="action.id"
          :data-action-variant="variantOf(action)"
          @click="run(action, {})"
        />
        <p v-for="action in whyOf(resultActions)" :id="whyId(action)" :key="`why-${action.id}`" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
        </template>
      </FlareResultView>
      <PluginBannerBlock v-for="(banner, bannerIndex) in statusCard?.lead ?? []" :key="`lead-${bannerIndex}`" :block="banner" :busy="locked" data-block="banner" @action="runOwned" />
      <section v-if="statusCard" class="flare-plugin-view__status-card" :class="`is-${statusCard.tone}`" data-status-card="true">
        <div class="flare-plugin-view__status-head">
          <span class="flare-plugin-view__status-icon" aria-hidden="true"><FlareIcon :name="statusCard.icon" size="lg" /></span>
          <h2 class="flare-plugin-view__status-title">{{ statusCard.title }}</h2>
        </div>
        <p v-if="statusCard.description" class="flare-plugin-view__status-description">{{ statusCard.description }}</p>
        <PluginStepsBlock v-if="statusCard.steps" :block="statusCard.steps" />
        <FlareButton
          v-if="statusCard.primary"
          :block="phone"
          :label="statusCard.primary.label"
          :loading="busyActionId === statusCard.primary.id"
          :disabled="locked || Boolean(statusCard.primary.disabledReason)"
          :aria-describedby="whyId(statusCard.primary)"
          :data-action-id="statusCard.primary.id"
          data-action-variant="primary"
          @click="run(statusCard.primary, {})"
        />
        <p v-for="action in whyOf(statusCard.primary ? [statusCard.primary] : [])" :id="whyId(action)" :key="action.id" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
        <p v-if="offline && statusCard.primary" class="flare-plugin-view__offline" data-offline-caption="true">{{ t("pluginView.availableOnline") }}</p>
      </section>
      <PluginFieldList v-if="!result && shownFields.length" list-class="flare-plugin-view__fields" :fields="shownFields" />
      <template v-for="group in itemGroups" :key="group.key">
      <OverviewCard :card="group.card">
      <template v-for="{ block, index, section } in group.items" :key="index">
        <template v-if="(section === undefined || !sectionCollapsed(section)) && !adminLayout.hidden.has(index) && block.kind !== 'result' && !statusCard?.hidden.has(block)">
        <PluginViewBlock :block="block" :index="index">
          <template v-if="$slots.rows" #rows="scope"><slot name="rows" v-bind="scope" /></template>
        </PluginViewBlock>
        </template>
      </template>
        <!-- R2.1 overview: the quick keys close the overview card, inside it. -->
        <template v-if="(group.card || (overviewPart === 'quick' && group.key === 'all')) && places?.quick.length">
        <div class="flare-plugin-view__quick" :class="{ 'is-phone': phone }" data-place="quick">
          <FlareButton
            v-for="action in placed(places.quick)"
            :key="action.id"
            :variant="flarePluginActionRole(action) === 'primary' ? 'primary' : 'secondary'"
            :size="phone ? 'lg' : 'md'"
            :label="action.label"
            :loading="busyActionId === action.id"
            :disabled="locked || Boolean(action.disabledReason)"
            :aria-describedby="whyId(action)"
            :data-action-id="action.id"
            :data-action-variant="variantOf(action)"
            @click="run(action, {})"
          />
        </div>
        <p v-for="action in whyOf(placed(places.quick))" :id="whyId(action)" :key="`why-${action.id}`" class="flare-plugin-view__why" data-disabled-reason="true">{{ action.disabledReason }}</p>
        <p v-if="offlineCaption === 'quick'" class="flare-plugin-view__offline" data-offline-caption="true">{{ t("pluginView.availableOnline") }}</p>
        </template>
      </OverviewCard>
      </template>
      <PluginViewActions><template v-if="$slots.listLead" #listLead><slot name="listLead" /></template></PluginViewActions>
      <!-- A forwarded or forged copy (unbound_copy): readable, read-only, and it says so. -->
      <p
        v-if="reasonLine"
        class="flare-plugin-view__reason flare-plugin-view__reason--copy"
        data-unavailable-reason="true"
      >
        {{ reasonLine }}
      </p>
    </template>
    <FlareStatusBanner
      v-if="
        showError &&
        error &&
        !inlineFormAction &&
        errorPresentation === 'inline'
      "
      :text="error"
      tone="danger"
    />
    <PluginViewDialogs />
  </section>
</template>

<style scoped>
.flare-plugin-view {
  display: grid;
  gap: var(--flare-size-spacing-2sm);
  --flare-plugin-title-size: var(--flare-size-font-size-xl);
  --flare-plugin-body-size: var(--flare-size-font-size-lg);
  --flare-plugin-meta-size: var(--flare-size-font-size-sm);
  width: var(--flare-component-rich-card-width);
  max-width: 100%;
  min-width: 0;
  box-sizing: border-box;
  padding: var(--flare-size-spacing-md);
  border: 1px solid
    color-mix(in srgb, var(--flare-color-border-secondary) 60%, transparent);
  border-radius: var(--flare-size-radius-lg);
  background: var(--flare-color-bg-primary);
  box-shadow: none;
  color: var(--flare-color-text-primary);
  overflow-wrap: anywhere;
}
/* R1 / §12.7: on a plugin page (roles layout) blocks sit 16 apart; sections 24 (PluginSectionBlock). */
.flare-plugin-view.has-actions-roles { gap: var(--flare-size-spacing-lg); }
.flare-plugin-view.is-admin-flow {
  --flare-plugin-body-size: var(--flare-size-font-size-md);
}
.flare-plugin-view.is-admin-flow [data-block="text"],
.flare-plugin-view.is-admin-flow [data-block="note"] {
  max-width: 72ch;
}
.flare-plugin-view.is-presentation {
  grid-template-columns: minmax(0, 1fr);
  width: auto;
  padding: 0;
  border: 0;
  background: transparent;
  box-shadow: none;
}
.flare-plugin-view.is-embedded {
  --flare-plugin-title-size: var(--flare-size-font-size-2xl);
  --flare-plugin-body-size: var(--flare-size-font-size-lg);
  --flare-plugin-meta-size: var(--flare-size-font-size-md);
  width: auto;
  padding: 0;
  border: 0;
  border-radius: 0;
  background: transparent;
  box-shadow: none;
}
.flare-plugin-view__rows {
  display: contents;
}
.flare-plugin-view__help {
  display: flex;
  justify-content: flex-end;
}
.flare-plugin-view__help-body {
  display: grid;
  gap: var(--flare-size-spacing-sm);
}
.flare-plugin-view.is-list-layout {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-height: 0;
  overflow: hidden;
}
.flare-plugin-view.is-list-layout > :not(.flare-plugin-view__rows) {
  flex: none;
}
.flare-plugin-view.is-list-layout > .flare-plugin-view__rows {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-height: 0;
  min-width: 0;
  overflow: hidden;
}
/* Straight into a bottom sheet: the sheet's insets, the same as PluginForm; sheetTop leaves the bottom one to what follows. */
.flare-plugin-view.is-embedded.is-inset-sheet {
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg)
    var(--flare-size-spacing-xl);
}
.flare-plugin-view.is-embedded.is-inset-sheet-top {
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg) 0;
}
/* A card shell kept in a sheet: the insets go around the shell, which keeps its own padding. */
.flare-plugin-view.is-inset-sheet:not(.is-embedded),
.flare-plugin-view.is-inset-sheet-top:not(.is-embedded) {
  max-width: calc(100% - 2 * var(--flare-size-spacing-lg));
  margin: var(--flare-size-spacing-md) var(--flare-size-spacing-lg)
    var(--flare-size-spacing-xl);
}
.flare-plugin-view.is-inset-sheet-top:not(.is-embedded) {
  margin-bottom: 0;
}
.flare-plugin-view__unavailable {
  margin: 0;
  font-size: var(--flare-size-font-size-md);
  color: var(--flare-color-text-secondary);
}
/* R5 / §12.6: icon 16, title, details 13 eight after the title, the more key (IconButton sm) four after the details. */
.flare-plugin-view__head {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
}
/* R5: the title takes the remaining width on one line; details and more stay at the trailing edge. */
.flare-plugin-view__head .flare-plugin-view__title {
  flex: 1 1 auto;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}
.flare-plugin-view__head .flare-plugin-view__detail + * { margin-inline-start: calc(var(--flare-size-spacing-xs) - var(--flare-size-spacing-sm)); }
.flare-plugin-view__more { flex: none; }
.flare-plugin-view__reason {
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__reason--copy {
  color: var(--flare-color-text-tertiary);
}
.flare-plugin-view__quote {
  min-width: 0;
}
.flare-plugin-view__icon {
  flex: none;
  color: var(--flare-color-primary-text);
}
.flare-plugin-view__title {
  min-width: 0;
  font-size: var(--flare-size-font-size-sm);
  font-weight: var(--flare-size-font-weight-medium);
  line-height: var(--flare-size-line-height-snug);
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__fields {
  display: grid;
  gap: var(--flare-size-spacing-xs);
  margin: 0;
  font-size: var(--flare-size-font-size-md);
}
.flare-plugin-view__fields > div {
  display: grid;
  grid-template-columns: minmax(4em, 1fr) minmax(0, 2fr);
  gap: var(--flare-size-spacing-md);
}
.flare-plugin-view__fields dt {
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__fields dd {
  margin: 0;
}
.flare-plugin-view__detail {
  flex: none;
  margin-inline-start: auto;
  padding-inline: var(--flare-size-spacing-2xs);
  font-size: var(--flare-size-font-size-md);
  font-weight: var(--flare-size-font-weight-medium);
}
.flare-plugin-view__detail :deep(.flare-button__label) {
  display: inline-flex;
  align-items: center;
  gap: var(--flare-size-spacing-3xs);
}
/* ── R2 page places (actionLayout roles) ── */
.flare-plugin-view__quick,
.flare-plugin-view__commands,
.flare-plugin-view__bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
}
.flare-plugin-view__quick { margin-top: var(--flare-size-spacing-lg); }
/* R2.1 overview card: the hero/stats and the quick keys at its bottom; the hero gives up its own surface inside it.
   The container comes from a render function (no scope attribute), hence :deep. */
.flare-plugin-view :deep(.flare-plugin-view__overview) {
  display: grid;
  gap: var(--flare-size-spacing-lg);
  min-width: 0;
  padding: var(--flare-size-spacing-lg);
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-secondary);
}
.flare-plugin-view :deep(.flare-plugin-view__overview .flare-plugin-hero) { padding: 0; background: transparent; }
.flare-plugin-view__overview .flare-plugin-view__quick { margin-top: 0; }
.flare-plugin-view__quick > *,
.flare-plugin-view__bar > .flare-plugin-view__bar-primary,
.flare-plugin-view__commands > .flare-button { min-width: var(--flare-size-component-action-min-width); }
.flare-plugin-view__quick.is-phone { flex-wrap: nowrap; }
.flare-plugin-view__quick.is-phone > * { flex: 1 1 0; min-width: 0; }
.flare-plugin-view__offline {
  flex-basis: 100%;
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-secondary);
}
.flare-plugin-view__result { margin-bottom: var(--flare-size-spacing-lg); }
/* ── 6.1 status card ── */
.flare-plugin-view__status-card {
  --flare-status-tone: var(--flare-color-text-secondary);
  --flare-status-ink: var(--flare-color-text-secondary);
  display: grid;
  justify-items: start;
  gap: var(--flare-size-spacing-md);
  padding: var(--flare-size-spacing-lg);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
}
.flare-plugin-view__status-card.is-info { --flare-status-tone: var(--flare-color-info); --flare-status-ink: var(--flare-color-info-text); }
.flare-plugin-view__status-card.is-success { --flare-status-tone: var(--flare-color-success); --flare-status-ink: var(--flare-color-success-text); }
.flare-plugin-view__status-card.is-warning { --flare-status-tone: var(--flare-color-warning); --flare-status-ink: var(--flare-color-warning-text); }
.flare-plugin-view__status-card.is-danger { --flare-status-tone: var(--flare-color-error); --flare-status-ink: var(--flare-color-error-text); }
.flare-plugin-view__status-card > .flare-button { justify-self: stretch; }
/* 6.1: the tone circle (48) beside the title. */
.flare-plugin-view__status-head { display: flex; align-items: center; gap: var(--flare-size-spacing-md); min-width: 0; }
.flare-plugin-view__status-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: var(--flare-size-layout-control-height-lg);
  height: var(--flare-size-layout-control-height-lg);
  border-radius: var(--flare-size-radius-full);
  color: var(--flare-status-ink);
  background: color-mix(in srgb, var(--flare-status-tone) calc(var(--flare-opacity-tint-weak) * 100%), transparent);
}
.flare-plugin-view__status-title { margin: 0; font-size: var(--flare-size-font-size-4xl); font-weight: var(--flare-size-font-weight-bold); }
.flare-plugin-view__status-description { margin: 0; font-size: var(--flare-size-font-size-lg); color: var(--flare-color-text-secondary); }
.flare-plugin-view__why {
  margin: 0;
  font-size: var(--flare-size-font-size-sm);
  line-height: var(--flare-size-line-height-normal);
  color: var(--flare-color-text-secondary);
}
</style>
