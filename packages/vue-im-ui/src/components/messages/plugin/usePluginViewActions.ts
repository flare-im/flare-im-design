// FlarePluginView's actions: choices, confirmation, forms and the settle signal; admin layout and row actions.
import { computed, useSlots, ref, watch } from "vue";
import FlarePluginForm from "../../form/FlarePluginForm.vue";
import { flarePluginDrawnInputs, flarePluginFormPlacement, flarePluginTopLevelActions } from "../../../shared/contracts/plugin-experience";
import type { FlarePluginAction, FlarePluginActionPayload, FlarePluginBlock, FlarePluginFieldsBlock, FlarePluginFileAction, FlarePluginLocationAction, FlarePluginInput, FlarePluginRow, FlarePluginRowsBlock } from "../../../shared/contracts/plugin-ui";
import { usePluginChoicesViewModel } from "./usePluginChoicesViewModel";
import type { PluginViewEmit, PluginViewProps } from "./usePluginView";
import type { usePluginViewState } from "./usePluginViewState";

export function usePluginViewActions(
  props: PluginViewProps,
  emit: PluginViewEmit,
  state: ReturnType<typeof usePluginViewState>,
) {
  const {
    items,
    inlinePending,
    hostLocked,
    locked,
    menuSource,
    inlineFormAction,
    footerActions,
    bound,
    rolesLayout,
    instance,
    shownField,
  } = state;
  function presentationRequest(id: string): void {
    const action = props.view.actions.find((a) => a.id === id);
    if (action) run(action, {});
  }
  function runMenu(id: string): void {
    const action = menuSource.value.find((candidate) => candidate.id === id);
    if (action) run(action, {});
  }
  /** A top-level action by id, for a key the page host draws in its own header (records: the header place). */
  function runAction(id: string): void {
    const action = flarePluginTopLevelActions(props.view, props.embedded).find((candidate) => candidate.id === id);
    if (action) run(action, {});
  }
  function runOwned(action: FlarePluginAction): void {
    run(action, {});
  }

  const choices = usePluginChoicesViewModel(props, state, run);
  watch(() => props.error, error => { if (error) choices.revert(); });

  // ── actions, confirmation and forms ──────────────────────────────────────
  const confirming = ref<{
    action: FlarePluginAction;
    choice: boolean;
    proceed: () => void;
  } | null>(null);
  const formAction = ref<FlarePluginAction | null>(null);
  watch(() => Boolean(confirming.value || formAction.value || inlineFormAction.value), active => emit("interactionChange", active), { immediate: true });
  // The forms on this view: a page action whose native target writes into one of their inputs runs through it.
  const inlineForm = ref<InstanceType<typeof FlarePluginForm> | null>(null);
  const sheetForm = ref<InstanceType<typeof FlarePluginForm> | null>(null);
  // What the action already carries when its form opens (a choices selection and its optimistic mark):
  // the form adds its values to it, so every platform sends both.
  const formCarry = ref<{
    payload: FlarePluginActionPayload;
    before?: () => void;
  } | null>(null);
  // Keep the displayed row beside its operation form. These are presentation
  // snapshots only; the command still sends exactly its declared bound input.
  const formRowContext = ref<FlarePluginFieldsBlock | null>(null);
  const formSubmitted = ref(false);
  // Choice payloads belong to one poll snapshot. Other drafts survive a refresh only while
  // their viewer and action still have access. Offline and busy alone never discard a draft.
  watch([() => props.view, () => props.viewerId, () => props.view.available, () => props.view.unavailableReason], ([view, viewer], [previous, oldViewer]) => {
    choices.reset();
    const pending = confirming.value?.action ?? formAction.value;
    if (!pending) return;
    const declared = (source: typeof view) => source.actions.find(action => action.id === pending.id)
      ?? source.menuActions?.find(action => action.id === pending.id);
    const current = declared(view);
    const revoked = viewer !== oldViewer || !view.available || view.unavailableReason === "unbound_copy"
      || current?.disabledReason || (!current && declared(previous));
    // A card's confirmation names what was drawn when it opened: a card whose content changed asks again (an equal
    // refresh keeps it; an embedded page may rebuild its projection while the dialog is up, so only choices drop there).
    const changed = () => !props.embedded && JSON.stringify(view) !== JSON.stringify(previous);
    if (revoked || confirming.value?.choice || (confirming.value && changed())) confirming.value = null;
    if (revoked || formCarry.value?.payload.selection) clearForm();
  });
  const inlineAttempted = ref(false),
    inlineRevision = ref(0);
  const inlineInitialValues = ref<Record<string, unknown>>();
  function actionInput(actionId: string, id: string): FlarePluginInput[] {
    const input = props.view.inputs?.find((input) => input.id === id);
    return input ? [props.actionFormInput?.(actionId, input) ?? input] : [];
  }
  const inlineInputs = computed(() => {
    const action = inlineFormAction.value;
    return action ? flarePluginDrawnInputs(action, bound.value).flatMap(id => actionInput(action.id, id)) : [];
  });
  watch(
    [() => inlineFormAction.value?.id, () => props.viewerId],
    ([id]) => {
      inlineAttempted.value = false;
      inlinePending.value = false;
      inlineRevision.value++;
      inlineInitialValues.value = id
        ? props.formInitialValues?.(id, undefined)
        : undefined;
    },
    { immediate: true },
  );
  const formValues = ref<Record<string, unknown> | undefined>();
  const formBaselineValues = ref<Record<string, unknown> | undefined>();
  const formInputs = computed<FlarePluginInput[]>(() => {
    const action = formAction.value;
    if (!action?.form) return [];
    return flarePluginDrawnInputs(action, bound.value).flatMap(id => actionInput(action.id, id));
  });
  /** Where an action form opens: `roles` pages follow R6 (a short form is a sheet), others keep formPresentation. */
  const formPlacement = computed<"sheet" | "page">(() =>
    rolesLayout.value
      ? flarePluginFormPlacement(formInputs.value.map((input) => input.kind), false)
      : props.presentation === "admin" && formInputs.value.length > 6 && props.formSections?.(formAction.value?.id ?? "")?.length
        ? "page" : props.formPresentation,
  );
  const formSelectPresentation = computed(() =>
    props.actionsPlacement === "rows" || (!rolesLayout.value && formPlacement.value === "page") ? "dropdown" as const : undefined,
  );
  const formBusy = computed(
    () =>
      props.busy ||
      (Boolean(formAction.value) && props.busyActionId === formAction.value?.id),
  );
  // The row whose action went out last: only its key spins for busyActionId (spec rules.pageRows); the other rows
  // offering the same action wait without spinning.
  const rowInFlight = ref<string | null>(null);
  function send(actionId: string, payload: FlarePluginActionPayload): void {
    rowInFlight.value = payload.row?.key ?? null;
    emit("action", actionId, payload);
  }

  /** Confirm, then collect the form, then hand the action over (`before` runs right before it goes out). */
  function run(
    action: FlarePluginAction,
    payload: FlarePluginActionPayload,
    before?: () => void,
    initialValues?: Record<string, unknown>,
  ): void {
    if (locked.value || action.disabledReason) return;
    // A page action sends back the input the view bound for it; a row's comes with the row.
    if (!payload.row && action.values) payload = { ...payload, input: action.values };
    // A native target writing `into` an input of a form on this view runs through that input's own key, so the
    // host's answer is written into the form's current scope (no earlier touch of the input needed).
    if (
      !payload.row &&
      action.target?.kind === "native" &&
      action.target.into &&
      (inlineForm.value?.nativeInto(action.target) || sheetForm.value?.nativeInto(action.target))
    )
      return;
    const proceed = () => {
      if (action.id === "rsvp" && payload.selection && choices.replyEnded()) return;
      if (flarePluginDrawnInputs(action, bound.value).length) {
        formRowContext.value = null;
        let rowValues: Record<string, unknown> | undefined;
        if (payload.row) {
          for (const block of props.view.blocks ?? []) {
            if (block.kind !== "rows") continue;
            const row = block.rows.find((row) => row.key === payload.row?.key);
            const bound = row?.actions.find(
              (a) =>
                a.id === action.id &&
                JSON.stringify(a.input) === JSON.stringify(payload.row?.input),
            );
            if (!row || !bound) continue;
            rowValues = bound.values;
            formRowContext.value = {
              kind: "fields",
              fields: row.cells.map((cell, index) =>
                shownField({
                  label: block.columns[index]?.label ?? "",
                  value: cell.text,
                  format: block.columns[index]?.format === "time" && typeof cell.timeMs === "number"
                    ? { kind: "time", atMs: cell.timeMs }
                    : cell.format,
                  user: cell.user,
                }),
              ),
            };
            break;
          }
        }
        formSubmitted.value = false;
        // The row's own values (resolved per row by the view); the host's win.
        const hostInitial = props.formInitialValues?.(action.id, payload.row);
        const initial = rowValues ? { ...rowValues, ...hostInitial } : hostInitial;
        formBaselineValues.value = initialValues ? initial : undefined;
        formValues.value = initialValues
          ? { ...initial, ...initialValues }
          : initial;
        formCarry.value = { payload, before };
        formAction.value = action;
        return;
      }
      before?.();
      send(action.id, payload);
    };
    // R2: on a page a danger action always asks first, declared confirm text or not.
    if (action.confirm || (rolesLayout.value && action.style === "danger")) {
      confirming.value = { action, proceed, choice: Boolean(payload.selection) };
    } else proceed();
  }
  function confirmed(): void {
    const next = confirming.value;
    if (locked.value || next?.action.disabledReason || (next?.choice && !instance?.vnode.props?.onAction)) return;
    confirming.value = null;
    next?.proceed();
  }
  function submitForm(values: Record<string, unknown>): void {
    const action = formAction.value;
    const carry = formCarry.value;
    if (!action || locked.value || state.offline.value || action.disabledReason || (carry?.payload.selection && !instance?.vnode.props?.onAction)) return;
    if (action.id === "rsvp" && carry?.payload.selection && choices.replyEnded()) return;
    formSubmitted.value = true;
    dispatchForm(action, carry?.payload ?? {}, values, carry?.before);
  }
  function dispatchForm(
    action: FlarePluginAction,
    payload: FlarePluginActionPayload,
    values: Record<string, unknown>,
    before?: () => void,
  ): void {
    if (hostLocked.value) return;
    before?.();
    send(action.id, { ...payload, formValues: values });
  }
  function submitInlineForm(values: Record<string, unknown>): void {
    const action = inlineFormAction.value;
    if (
      !action ||
      locked.value ||
      inlinePending.value ||
      !instance?.vnode.props?.onAction
    )
      return;
    inlineAttempted.value = true;
    inlinePending.value = true;
    dispatchForm(action, action.values ? { input: action.values } : {}, values);
  }
  function closeForm(): void {
    if (!formBusy.value) clearForm();
  }
  function clearForm(): void {
    formAction.value = null;
    formValues.value = undefined;
    formBaselineValues.value = undefined;
    formCarry.value = null;
    formRowContext.value = null;
    formSubmitted.value = false;
  }
  /**
   * The host finished an action (`actionId` when the fallback knows which one): an optimistic choice reverts when the
   * result carries an error or form errors and otherwise stays until the new view; a submitted form closes unless it
   * came back with errors. Settling twice is the same as once.
   */
  function settle(actionId?: string): void {
    const failed = Boolean(props.error) || props.formErrors.length > 0;
    if (
      inlinePending.value &&
      inlineFormAction.value &&
      (!actionId || inlineFormAction.value.id === actionId)
    ) {
      inlinePending.value = false;
      if (!failed) {
        inlineAttempted.value = false;
        inlineRevision.value++;
        inlineInitialValues.value = props.formInitialValues?.(
          inlineFormAction.value.id,
          undefined,
        );
      }
    }
    if (failed) choices.revert(actionId);
    if (
      formAction.value &&
      formSubmitted.value &&
      !failed &&
      (!actionId || formAction.value.id === actionId)
    ) {
      clearForm();
    }
  }
  // The explicit signal: every change of the token settles (a same-frame busyActionId never shows a change).
  watch(
    () => props.settleToken,
    (now, before) => {
      if (now !== before) settle();
    },
  );
  // The fallback: busyActionId leaving the action.
  watch(
    () => props.busyActionId,
    (now, before) => {
      if (!before || now === before) return;
      settle(before);
    },
  );

  function rowAction(
    action: FlarePluginAction,
    row: FlarePluginRow,
    input: unknown,
    initialValues?: Record<string, unknown>,
  ): void {
    run(action, { row: { key: row.key, input } }, undefined, initialValues);
  }
  const firstRowsIndex = computed(
    () => items.value.find((item) => item.block.kind === "rows")?.index ?? -1,
  );
  const actionsInRows = computed(
    () => props.actionsPlacement === "rows" && firstRowsIndex.value >= 0,
  );
  // Admin presentation: which explanation blocks leave the page body, and where they go. A list page that has a
  // `rows` slot sends the ones before its first rows there (help / notices); without the slot nothing moves, so
  // no text can vanish. Any other page gathers its long calm notes and its leading body text into the page-head
  // help; short label-like notes, headings, text after content and warnings stay in place.
  const slots = useSlots();
  const ADMIN_NOTE_HELP_MIN = 30;
  const isLoudNote = (block: FlarePluginBlock) =>
    block.kind === "note" && (block.tone === "warning" || block.tone === "danger");
  const adminLayout = computed(() => {
    const out = {
      hidden: new Set<number>(),
      help: [] as FlarePluginBlock[],
      notices: [] as FlarePluginBlock[],
      sections: new Map<number, string>(),
      header: [] as FlarePluginBlock[],
    };
    if (props.presentation !== "admin") return out;
    // A host without a list presenter has no help/notices destination for leading explanations.
    // Keep that fallback list's content inline, as the list contract requires.
    if (props.contentLayout === "list" && !slots.rows) return out;
    // A flow page: a title line straight above a fields block becomes that block's section title.
    if (props.contentLayout === "flow") {
      const all = items.value;
      all.forEach((item, at) => {
        const next = all[at + 1];
        if (
          item.section === undefined && item.block.kind === "text" && item.block.style === "title" &&
          next?.block.kind === "fields" && next.section === undefined
        ) {
          out.hidden.add(item.index);
          out.sections.set(next.index, item.block.text);
        }
      });
    }
    const list =
      props.contentLayout === "list" && firstRowsIndex.value >= 0 && !!slots.rows;
    let contentStarted = false;
    for (const { block, index, section } of items.value) {
      if (section !== undefined) continue;
      if (list && index >= firstRowsIndex.value) break;
      if (block.kind !== "note" && block.kind !== "text") {
        if (block.kind !== "divider") contentStarted = true;
        continue;
      }
      const loud = isLoudNote(block);
      if (list) {
        out.hidden.add(index);
        (loud ? out.notices : out.help).push(block);
        continue;
      }
      const style = block.kind === "text" ? (block.style as string | undefined) : undefined;
      const toHelp =
        block.kind === "note"
          ? !loud && block.text.length > ADMIN_NOTE_HELP_MIN
          : !contentStarted && style !== "title" && style !== "heading";
      if (toHelp) {
        out.hidden.add(index);
        out.header.push(block);
      }
    }
    return out;
  });
  // Admin flow page: sections, a primary save with secondary companions, md text, a readable line width.
  const adminFlow = computed(() => props.presentation === "admin" && props.contentLayout === "flow");
  const adminPrimaryId = computed(() => footerActions.value.find((action) => action.style === "primary")?.id);
  const adminClamp = (block: FlarePluginBlock) =>
    props.presentation === "admin" && isLoudNote(block) ? 2 : undefined;
  function runPageAction(action: FlarePluginAction): void {
    const declared = footerActions.value.find(
      (candidate) => candidate.id === action.id,
    );
    if (declared) run(declared, {});
  }
  function openRow(row: FlarePluginRow): void {
    if (!locked.value && row.detailInput !== undefined)
      emit("openDetail", { key: row.key, input: row.detailInput });
  }
  function loadRowsMore(cursor: string, block: FlarePluginRowsBlock): void {
    if (!locked.value && cursor === block.nextCursor)
      emit("loadMore", cursor, block.source);
  }
  const footerVariant = (action: FlarePluginAction) =>
    adminFlow.value && action.style !== "danger"
      ? action.id === adminPrimaryId.value ? "primary" : "secondary"
      : variantOf(action);
  const variantOf = (action: FlarePluginAction) =>
    action.style === "danger"
      ? "danger"
      : action.style === "primary"
        ? "primary"
        : "secondary";
  function forwardFileAction(event: FlarePluginFileAction): void { emit("fileAction", event); }
  function forwardLocationAction(event: FlarePluginLocationAction): void { emit("locationAction", event); }
  return {
    presentationRequest,
    runMenu,
    runAction,
    runOwned,
    choices,
    confirming,
    formAction,
    inlineForm,
    sheetForm,
    formCarry,
    formRowContext,
    formSubmitted,
    inlineAttempted,
    inlineInitialValues,
    actionInput,
    inlineInputs,
    formValues,
    formBaselineValues,
    formInputs,
    formPlacement,
    formSelectPresentation,
    formBusy,
    rowInFlight,
    send,
    run,
    confirmed,
    submitForm,
    dispatchForm,
    submitInlineForm,
    closeForm,
    settle,
    rowAction,
    firstRowsIndex,
    actionsInRows,
    slots,
    ADMIN_NOTE_HELP_MIN,
    isLoudNote,
    adminLayout,
    adminFlow,
    adminPrimaryId,
    adminClamp,
    runPageAction,
    openRow,
    loadRowsMore,
    footerVariant,
    variantOf,
    forwardFileAction,
    forwardLocationAction,
    inlineRevision,
  };
}
