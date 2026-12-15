import { reactive, ref } from "vue";
import {
  flarePluginChoiceCapped,
  flarePluginWithinCap,
  type FlarePluginAction,
  type FlarePluginActionPayload,
  type FlarePluginChoicesBlock,
} from "../../../shared/contracts/plugin-ui";
import { flareServerNowMs } from "../../../shared/server-clock";
import type { PluginViewProps } from "./usePluginView";
import type { usePluginViewState } from "./usePluginViewState";

type Run = (action: FlarePluginAction, payload: FlarePluginActionPayload, before: () => void) => void;
type PendingChoice = { block: number; actionId: string; selection: number[] };
const committed = (block: FlarePluginChoicesBlock) => block.options.filter(o => o.selected).map(o => o.index);
const ascending = (a: number, b: number) => a - b;

/** An unsubmitted selection is local. The optimistic mark starts only when all prompts and forms have passed. */
export function usePluginChoicesViewModel(props: PluginViewProps, state: ReturnType<typeof usePluginViewState>, run: Run) {
  const drafts = reactive(new Map<number, number[]>());
  const pending = ref<PendingChoice | null>(null);
  const lastEnd = ref(0);
  const timeEnded = () => { lastEnd.value = flareServerNowMs(); };
  function replyEnded() {
    // A timer invalidates the drawn keys. Check server time afresh on tap after sleep.
    const now = Math.max(lastEnd.value, flareServerNowMs());
    return props.view.blocks?.some(block => block.kind === "time" && block.countdown &&
      block.endMs != null && block.endMs > block.atMs && now >= block.endMs);
  }
  const writable = (block: FlarePluginChoicesBlock) =>
    Boolean(state.instance?.vnode.props?.onAction && block.action && !block.action.disabledReason && !block.closed &&
      (block.multiple || block.action.id !== "rsvp" || !replyEnded()));
  const interactive = (block: FlarePluginChoicesBlock, index: number) =>
    writable(block) && !state.locked.value && pending.value?.block !== index;

  function choiceState(block: FlarePluginChoicesBlock, index: number) {
    const original = committed(block);
    const editable = writable(block);
    const submitted = pending.value?.block === index ? pending.value : null;
    const draft = editable ? drafts.get(index) : undefined;
    const selected = submitted?.selection ?? draft ?? original;
    const submitEnabled = Boolean(draft?.length && flarePluginWithinCap(block, draft)
      && draft.join() !== original.sort(ascending).join());
    return {
      selected,
      interactive: interactive(block, index),
      offline: editable && state.offline.value,
      cancelDisabled: state.hostBusy.value || state.inlinePending.value || !draft,
      submitLoading: Boolean(submitted && props.busyActionId === submitted.actionId),
      submitEnabled,
      capped: block.multiple ? block.options.map(o => o.index).filter(i => flarePluginChoiceCapped(block, selected, i)) : [],
    };
  }

  function submit(block: FlarePluginChoicesBlock, index: number, selection = drafts.get(index)) {
    const action = block.action;
    if (!action || !interactive(block, index) || !selection?.length || !flarePluginWithinCap(block, selection)) return;
    const sorted = [...selection].sort(ascending);
    run(action, { selection: sorted }, () => {
      drafts.delete(index);
      pending.value = { block: index, actionId: action.id, selection: sorted };
    });
  }

  function pick(block: FlarePluginChoicesBlock, index: number, option: number) {
    if (!interactive(block, index)) return;
    if (block.multiple) {
      const selected = drafts.get(index) ?? committed(block);
      if (flarePluginChoiceCapped(block, selected, option)) return;
      const draft = new Set(selected);
      if (!draft.delete(option)) draft.add(option);
      drafts.set(index, [...draft].sort(ascending));
    } else if (committed(block).includes(option)) drafts.delete(index);
    else if (block.action?.id === "rsvp") submit(block, index, [option]);
    else drafts.set(index, [option]);
  }

  function reset() {
    drafts.clear();
    pending.value = null;
  }
  function revert(actionId?: string) {
    if (!actionId || actionId === pending.value?.actionId) pending.value = null;
  }
  return { choiceState, timeEnded, replyEnded, pick, submit, cancel: (index: number) => drafts.delete(index), reset, revert };
}
