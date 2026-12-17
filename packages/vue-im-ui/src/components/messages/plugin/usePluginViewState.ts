// FlarePluginView's derived state: blocks, layout, action places, users and formats (no action runs here).
import { computed, getCurrentInstance, h, reactive, ref, shallowReactive, useId, watch } from "vue";
import type { FunctionalComponent } from "vue";
import { useFlarePlatformSafe } from "../../../shared/platform/useFlarePlatform";
import { flarePluginActionPlaces, flarePluginActionRole, flarePluginBoundInputs, flarePluginResultBlock, flarePluginResultFacts, flarePluginResultIcon, flarePluginStatusCard, flarePluginStatusDraw, flarePluginTopLevelActions } from "../../../shared/contracts/plugin-experience";
import type { FlarePluginActionPlaces } from "../../../shared/contracts/plugin-experience";
import { flareIcons } from "../../../shared/icons";
import type { FlareIconName } from "../../../shared/icons";
import { useFlarePluginWarnScope } from "./warnScope";
import { useFlareI18nOptional } from "../../../shared/i18n/useFlareI18n";
import { useFlareContentOffline, useFlareContentSelection, useFlareMessageQuote } from "../../../shared/message-renderers";
import { flareServerNowMs } from "../../../shared/server-clock";
import type { FlareActionItem } from "../../../shared/contracts/action-menu";
import { flarePluginFallbackName, flarePluginFlatBlocks, flarePluginFormatText, flarePluginInlineFormAction, flarePluginReasonLine, flarePluginShowsDetailKey, flarePluginUnavailableKey } from "../../../shared/contracts/plugin-ui";
import type { FlarePluginAction, FlarePluginBannerBlock, FlarePluginBlock, FlarePluginField, FlarePluginFieldsBlock, FlarePluginFormat, FlarePluginHeroBlock, FlarePluginQrBlock, FlarePluginSectionBlock, FlarePluginStatsBlock, FlarePluginProtectedItem, FlarePluginProtectedMediaBlock, FlarePluginRowsBlock, FlarePluginStrings, FlarePluginUser } from "../../../shared/contracts/plugin-ui";
import type { PluginViewEmit, PluginViewProps } from "./usePluginView";

/** Local cancellation stays available offline. A submitted action or a read-only host blocks all interaction. */
function usePluginInteractionState(props: PluginViewProps) {
  const selecting = useFlareContentSelection();
  const contentOffline = useFlareContentOffline();
  const offline = computed(() => props.offline || (!props.embedded && contentOffline()));
  const inlinePending = ref(false);
  const hostBusy = computed(() =>
    props.busy || Boolean(props.busyActionId) || selecting() ||
    !props.view.available || props.view.unavailableReason === "unbound_copy",
  );
  const hostLocked = computed(() => hostBusy.value || offline.value);
  const locked = computed(() => hostLocked.value || inlinePending.value);
  const detailLocked = computed(() => props.offlineDetail ? hostBusy.value || inlinePending.value : locked.value);
  return { selecting, offline, hostBusy, inlinePending, hostLocked, locked, detailLocked };
}

export function usePluginViewState(props: PluginViewProps, emit: PluginViewEmit) {
  const { t } = useFlareI18nOptional();

  const strings = computed<FlarePluginStrings>(() => ({
    deadlinePassed: t("pluginView.deadlinePassed"),
    remaining: t("pluginView.remaining"),
    dateTime: t("pluginView.dateTime"),
    dateTimeYear: t("pluginView.dateTimeYear"),
    days: t("pluginView.days"),
    hours: t("pluginView.hours"),
    minutes: t("pluginView.minutes"),
    required: t("pluginForm.required"),
    tooLong: t("pluginForm.tooLong"),
    outOfRange: t("pluginForm.outOfRange"),
    tooFewItems: t("pluginForm.tooFewItems"),
    tooManyItems: t("pluginForm.tooManyItems"),
    duplicateItem: t("pluginForm.duplicateItem"),
    invalid: t("pluginForm.invalid"),
    seconds: t("pluginView.seconds"),
    countUnits: t("pluginView.countUnits"),
  }));

  const KNOWN = new Set<string>([
    "text",
    "fields",
    "choices",
    "entries",
    "people",
    "status",
    "progress",
    "time",
    "divider",
    "note",
    "rows",
    "protected-media",
    "section",
    "stats",
    "chart",
    "image",
    "qr",
    "hero",
    "steps",
    "banner",
    "timeline",
    "result",
  ]);
  const CHART_KINDS = new Set(["bar", "line", "donut"]);
  /** A known kind; a chart of a kind the kit does not draw is skipped too, as in every kit. */
  const known = (block: FlarePluginBlock) =>
    KNOWN.has((block as { kind: string }).kind)
    && (block.kind !== "chart" || CHART_KINDS.has((block as { chartKind?: string }).chartKind ?? ""));
  /** Blocks the kit knows, in order; a kind from a newer protocol is skipped (in sections too). */
  const blocks = computed<FlarePluginBlock[]>(() =>
    (props.view.blocks ?? []).filter(known).map((block) =>
      block.kind === "section"
        ? { ...block, blocks: (block.blocks ?? []).filter(known) }
        : block,
    ),
  );
  /**
   * What the body draws, in reading order: every block, a section's heading followed by its children (spec
   * blocks2.flatten). `index` keys the per-block state (choices drafts, the first rows block); `section` is the index
   * of the heading a child belongs to.
   */
  const items = computed(() =>
    flarePluginFlatBlocks(blocks.value).map((item, index) => ({ ...item, index })),
  );
  // A section's fold: the reader's choice, else what the plugin declared. Kept across new views of the same card.
  const folded = reactive(new Map<number, boolean>());
  function sectionCollapsed(index: number): boolean {
    const block = items.value[index]?.block as FlarePluginSectionBlock | undefined;
    if (!block || block.kind !== "section" || !block.label) return false;
    return folded.get(index) ?? Boolean(block.collapsed);
  }
  function toggleSection(index: number): void {
    folded.set(index, !sectionCollapsed(index));
  }

  const titleIcon = computed(() =>
    props.icon && props.icon in flareIcons
      ? (props.icon as FlareIconName)
      : undefined,
  );
  // A timeline row that replies: the quote goes inside this shell, at the top (the row then draws none).
  const rowQuote = useFlareMessageQuote();
  const packetOwnsQuote = computed(
    () =>
      props.view.available &&
      props.view.presentation?.renderer === "redPacket.card",
  );
  if (rowQuote && !props.embedded && !packetOwnsQuote.value) rowQuote.claim();
  const quoteShown = computed(() =>
    !props.embedded && !packetOwnsQuote.value && rowQuote?.active()
      ? rowQuote
      : null,
  );
  // In a selecting timeline row the card is inert: a tap selects the row.
  const SPECIAL_RENDERERS = new Set(["redPacket.card", "redPacket.review"]);
  const specialPresentation = computed(
    () =>
      props.view.available &&
      SPECIAL_RENDERERS.has(props.view.presentation?.renderer ?? ""),
  );
  const interaction = usePluginInteractionState(props);
  const { locked, offline } = interaction;
  // The reason line (spec rules.unavailableReason): the reason's copy, led by the envelope's displayName.
  const reasonLine = computed(() => {
    const reason = props.view.unavailableReason;
    if (!reason) return "";
    return flarePluginReasonLine(
      t(flarePluginUnavailableKey(reason)),
      props.displayName,
    );
  });
  // Menu actions (spec rules.menuActions): the title row's ⋯ key on a card, keys after the actions when embedded.
  const menuActions = computed<FlarePluginAction[]>(() =>
    props.view.available ? [...(props.view.menuActions ?? [])] : [],
  );
  // A message card's ⋯ menu also takes the actions past its third footer key (R2.4).
  const menuSource = computed<FlarePluginAction[]>(() =>
    places.value?.archetype === "card" ? places.value.menu : menuActions.value,
  );
  const menuItems = computed<FlareActionItem[]>(() =>
    menuSource.value.map((action) => ({
      id: action.id,
      label: action.label,
      danger: action.style === "danger",
      enabled: !locked.value && !action.disabledReason,
    })),
  );
  const declaredFooterActions = computed<FlarePluginAction[]>(() =>
    props.embedded
      ? [...props.view.actions, ...menuActions.value]
      : [...props.view.actions],
  );
  const inlineFormAction = computed(() =>
    instance?.vnode.props?.onAction
      ? flarePluginInlineFormAction(props.view, props.inlineFormActionId)
      : undefined,
  );
  const hasInlineFormHeading = computed(() =>
    Boolean(props.inlineFormTitle?.trim() || props.inlineFormDescription?.trim()),
  );
  const footerActions = computed(() =>
    declaredFooterActions.value.filter(
      (action) => action.id !== inlineFormAction.value?.id,
    ),
  );
  const footerActionGroups = computed(() => {
    const isService = (action: FlarePluginAction) => Boolean(action.target?.kind === "page" || action.form?.length);
    return props.actionLayout === "list"
      ? [{ service: true, actions: footerActions.value.filter(isService) }, { service: false, actions: footerActions.value.filter(action => !isService(action)) }].filter(group => group.actions.length)
      : [{ service: false, actions: footerActions.value }].filter(group => group.actions.length);
  });
  // ── R2 roles: where each action goes on a plugin page (`roles`) or a message card (docs/plugin-experience.md) ──
  const platform = useFlarePlatformSafe();
  /** The phone form factor: pinned action bar, full-width keys. */
  const phone = computed(() => platform.capabilities.value.bottomSheet);
  const bound = computed(() => flarePluginBoundInputs(props.view));
  const rolesLayout = computed(() => props.actionLayout === "roles");
  const cardLayout = computed(() => !props.embedded && props.presentation === "message" && props.actionsPlacement === "footer" && !specialPresentation.value);
  // R7: a result block leads the page; its fields are the details and its actions secondary keys.
  const result = computed(() => (props.embedded && props.view.available ? flarePluginResultBlock(props.view) : undefined));
  const warnAt = useFlarePluginWarnScope();
  const resultFacts = computed(() => result.value && flarePluginResultFacts(
    result.value.amount ? { ...result.value, amount: flarePluginFormatText(result.value.amount, result.value.format, formatContext.value) } : result.value,
    t("pluginView.unknownStatus"), warnAt(`result:${result.value.state}`)));
  const resultActions = computed(() => (result.value ? flarePluginTopLevelActions(props.view, true) : []));
  const places = computed<FlarePluginActionPlaces | null>(() =>
    props.view.available && (rolesLayout.value || cardLayout.value) && !result.value
      ? flarePluginActionPlaces(props.view, { embedded: props.embedded, inlineFormActionId: inlineFormAction.value?.id, ...(props.overviewPart ? { archetype: "overview" as const } : {}) })
      : null,
  );
  // 6.1 status card: the status field as title, the first text or note as description, the steps across, the first
  // primary as its key; what it replaces is not drawn again.
  const statusCard = computed(() => {
    if (!rolesLayout.value || !places.value || !flarePluginStatusCard(props.view)) return null;
    const field = props.view.fields.find((candidate) => candidate.tone !== undefined || candidate.unmapped);
    const draw = field ? flarePluginStatusDraw(field, warnAt(`statusCard:${field.label}`)) : undefined;
    const blocks = props.view.blocks ?? [];
    const steps = blocks.find((block) => block.kind === "steps");
    const lead = blocks.find((block) => block.kind === "text" || block.kind === "note");
    const tone = draw?.tone ?? "neutral";
    const all = places.value;
    return {
      field, tone, icon: flarePluginResultIcon(tone),
      title: draw?.unknown ? t("pluginView.unknownStatus") : field?.value || props.view.title,
      description: lead && (lead.kind === "text" || lead.kind === "note") ? lead.text : undefined,
      steps: steps?.kind === "steps" ? steps : undefined,
      primary: [...all.bar, ...all.header, ...all.quick].find((action) => flarePluginActionRole(action) === "primary"),
      // 6.1: a banner with its own key (the unconfirmed operation's 「处理」) leads, above the card; the others it replaces.
      lead: blocks.filter((block): block is FlarePluginBannerBlock => block.kind === "banner" && Boolean(block.action)),
      hidden: new Set<FlarePluginBlock>([steps, lead, ...blocks.filter((block) => block.kind === "banner")].filter((block) => block !== undefined)),
    };
  });
  /** A place's actions as drawn: the status card's key and the inline form's own submit are not drawn twice. */
  const placed = (actions: ReadonlyArray<FlarePluginAction>) =>
    actions.filter((action) => action !== statusCard.value?.primary && action.id !== inlineFormAction.value?.id);
  const footerKeys = computed(() => (places.value?.archetype === "card" ? places.value.footer : footerActions.value));
  /**
   * R2.1: the overview card holds the section that carries the hero/stats (else the first run of top-level hero/stats
   * blocks) and closes with the quick keys. The body is drawn in groups so that only this range gets a container.
   */
  const overviewRange = computed<[number, number] | null>(() => {
    if (places.value?.archetype !== "overview") return null;
    const all = items.value;
    const first = all.find(({ block }) => block.kind === "hero" || block.kind === "stats");
    if (!first) return null;
    if (first.section !== undefined) return [first.section, all.filter((item) => item.section === first.section).at(-1)!.index];
    let end = first.index;
    while (all[end + 1] && all[end + 1].section === undefined && ["hero", "stats"].includes(all[end + 1].block.kind)) end++;
    return [first.index, end];
  });
  const itemGroups = computed(() => {
    const range = overviewRange.value;
    if (!range) return [{ key: "all", card: false, items: items.value }];
    return [
      { key: "before", card: false, items: items.value.slice(0, range[0]) },
      { key: "overview", card: true, items: items.value.slice(range[0], range[1] + 1) },
      { key: "after", card: false, items: items.value.slice(range[1] + 1) },
    ];
  });
  // A container only for the overview group; every other group renders its children in place (a fragment).
  const OverviewCard: FunctionalComponent<{ card: boolean }> = (props, { slots }) =>
    props.card ? h("div", { class: "flare-plugin-view__overview", "data-overview-card": "true" }, slots.default?.()) : slots.default?.();
  OverviewCard.props = ["card"];
  /** The first primary of the page: under an empty data block it offers to create (R8). */
  const createAction = computed(() => (rolesLayout.value ? flarePluginTopLevelActions(props.view, true).find((action) => flarePluginActionRole(action) === "primary") : undefined));
  /** R8 offline: the line under the first primary key group. */
  const offlineCaption = computed(() => {
    if (!offline.value || !places.value) return undefined;
    const all = places.value;
    return all.quick.length ? "quick" : all.bar.length ? "bar" : all.footer.length ? "footer" : all.commands.length ? "commands" : undefined;
  });
  /** R2.5: a disabled action's reason line under its key group; the key names it with aria-describedby. */
  const whyPrefix = useId();
  const whyId = (action: FlarePluginAction) => (action.disabledReason ? `${whyPrefix}-why-${action.id}` : undefined);
  const whyOf = (actions: ReadonlyArray<FlarePluginAction>) => actions.filter((action) => action.disabledReason);
  // The card's view details key (spec rules.detailKey): a detail no entries block offers, and a host that listens
  // for openDetail (read at render: listeners are not reactive props).
  const instance = getCurrentInstance();
  const detailKey = () =>
    flarePluginShowsDetailKey(props.view, props.embedded) &&
    Boolean(instance?.vnode.props?.onOpenDetail);

  // ── vocabulary 2 actions: hero and banner own theirs; a QR code asks the host to refresh ─────────────────
  const canRefreshQr = () => Boolean(instance?.vnode.props?.onQrRefresh);
  function refreshQr(block: FlarePluginQrBlock): void {
    if (locked.value || !block.refreshOperation) return;
    emit("qrRefresh", {
      operation: block.refreshOperation,
      valuePath: block.valuePath,
      ...(block.expiresAtPath ? { expiresAtPath: block.expiresAtPath } : {}),
    });
  }
  const upgradeRequired = computed(
    () => !props.view.available && props.view.unavailableReason === "upgrade_required",
  );

  // ── users ────────────────────────────────────────────────────────────────
  const users = shallowReactive(new Map<string, FlarePluginUser | null>());
  function request(userId: string): void {
    if (users.has(userId) || !props.resolveUser) return;
    users.set(userId, null);
    try {
      const answer = props.resolveUser(userId);
      if (answer && typeof (answer as Promise<unknown>).then === "function") {
        (answer as Promise<FlarePluginUser | undefined>).then(
          (user) => {
            if (user) users.set(userId, user);
          },
          () => undefined,
        );
      } else if (answer) users.set(userId, answer as FlarePluginUser);
    } catch {
      /* the fallback stands */
    }
  }
  const userIds = computed(() => {
    const ids = new Set<string>();
    for (const { block } of items.value) {
      if (block.kind === "people")
        for (const group of block.groups)
          for (const id of group.userIds) ids.add(id);
      if (block.kind === "entries")
        for (const entry of block.items)
          if (entry.userId && !entry.name) ids.add(entry.userId);
      if (block.kind === "fields")
        for (const field of block.fields) addPerson(ids, field.format);
      if (block.kind === "rows")
        for (const row of block.rows)
          for (const cell of row.cells) addPerson(ids, cell.format);
    }
    for (const field of props.view.fields ?? []) addPerson(ids, field.format);
    return [...ids];
  });
  function addPerson(
    ids: Set<string>,
    format: FlarePluginFormat | undefined,
  ): void {
    if (format?.kind === "person" && format.userId) ids.add(format.userId);
  }
  // Answers are kept per id for the card's life: hosts pass resolvers inline, so a new function is not a
  // new directory, and asking again on every render would loop.
  watch(
    [userIds, () => Boolean(props.resolveUser)],
    () => {
      for (const id of userIds.value) request(id);
    },
    { immediate: true },
  );
  /** The resolved user of an id, or the fallback: initials and the id's last 4 characters. */
  function userOf(userId: string): FlarePluginUser {
    return users.get(userId) ?? { name: flarePluginFallbackName(userId) };
  }

  // ── formats: plain text unless the kit knows better ─────────────────────
  const formatContext = computed(() => ({
    nowMs: flareServerNowMs(),
    strings: strings.value,
    unavailable: t("pluginView.referenceUnavailable"),
    assetScale: props.assetScale,
    formatTime: props.formatTime,
  }));
  const identityOf = (format: FlarePluginFormat | undefined) => {
    if (format?.kind !== "person") return undefined;
    const user = users.get(format.userId);
    return user
      ? { ...user, state: "ready" as const }
      : { name: flarePluginFallbackName(format.userId), state: "ready" as const };
  };
  const shownField = (field: FlarePluginField): FlarePluginField => ({
    ...field,
    value: flarePluginFormatText(field.value, field.format, formatContext.value),
    user: field.user ?? identityOf(field.format),
  });
  const shownFields = computed(() => (props.view.fields ?? []).filter((field) => field !== statusCard.value?.field).map(shownField));
  function shownRows(block: FlarePluginRowsBlock): FlarePluginRowsBlock {
    return {
      ...block,
      rows: block.rows.map((row) => ({
        ...row,
        cells: row.cells.map((cell) => ({
          ...cell,
          text: flarePluginFormatText(
            cell.text,
            cell.format,
            formatContext.value,
          ),
          user: cell.user ?? identityOf(cell.format),
        })),
      })),
    };
  }
  function shownBlock<T extends { kind: string }>(block: T): T {
    if (block.kind === "stats") {
      const stats = block as unknown as FlarePluginStatsBlock;
      return {
        ...block,
        items: stats.items.map((item) => ({
          ...item,
          value: flarePluginFormatText(item.value, item.format, formatContext.value),
        })),
      };
    }
    if (block.kind === "hero") {
      const hero = block as unknown as FlarePluginHeroBlock;
      return { ...block, value: flarePluginFormatText(hero.value, hero.format, formatContext.value) };
    }
    if (block.kind !== "fields") return block;
    const fields = (block as unknown as FlarePluginFieldsBlock).fields;
    return { ...block, fields: fields.map(shownField) };
  }

  // ── protected media: the reason comes from the block, the read belongs to the host ──
  function readProtected(
    block: FlarePluginProtectedMediaBlock,
    item: FlarePluginProtectedItem,
    reason: string,
  ): void {
    if (!block.action || locked.value) return;
    emit("protectedMediaRead", {
      action: block.action,
      item,
      reason,
      urlPath: block.urlPath,
      formValues: {
        [block.inputName]: item.id,
        ...(block.reasonInput ? { [block.reasonInput]: reason } : {}),
      },
    });
  }
  return {
    t,
    strings,
    KNOWN,
    CHART_KINDS,
    known,
    blocks,
    items,
    folded,
    sectionCollapsed,
    toggleSection,
    titleIcon,
    rowQuote,
    packetOwnsQuote,
    quoteShown,
    SPECIAL_RENDERERS,
    specialPresentation,
    ...interaction,
    reasonLine,
    menuActions,
    menuSource,
    menuItems,
    declaredFooterActions,
    inlineFormAction,
    hasInlineFormHeading,
    footerActions,
    footerActionGroups,
    platform,
    phone,
    bound,
    rolesLayout,
    cardLayout,
    result,
    warnAt,
    resultFacts,
    resultActions,
    places,
    statusCard,
    placed,
    footerKeys,
    overviewRange,
    itemGroups,
    OverviewCard,
    createAction,
    offlineCaption,
    whyPrefix,
    whyId,
    whyOf,
    instance,
    detailKey,
    canRefreshQr,
    refreshQr,
    upgradeRequired,
    users,
    request,
    userIds,
    addPerson,
    userOf,
    formatContext,
    identityOf,
    shownField,
    shownFields,
    shownRows,
    shownBlock,
    readProtected,
  };
}
