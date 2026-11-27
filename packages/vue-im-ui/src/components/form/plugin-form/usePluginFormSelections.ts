import { computed, watch } from "vue";
import type { SchemaSelection, SchemaSelectionLabels } from "../schema-selections";
import {
  flarePluginReferenceParents,
  type FlarePluginInput,
  type FlarePluginReferenceRequest,
} from "../../../shared/contracts/plugin-ui";

/** FlarePluginForm's directory selections: host-owned choices, reference loads and their validity. */
export function usePluginFormSelections(
  props: {
    readonly inputs: FlarePluginInput[];
    readonly selections?: Record<string, SchemaSelection>;
    readonly selectionLabels?: SchemaSelectionLabels;
  },
  draft: Record<string, unknown>,
  referenceLoad: (request: FlarePluginReferenceRequest) => void,
) {
  // A reference input is a directory the host fills: closed until the host answers and its parents hold values, so
  // a viewer without the permission never gets a free-text or stale control.
  const CLOSED: SchemaSelection = { options: [], disabled: true };
  const referenceParents = (input: FlarePluginInput) =>
    input.reference
      ? flarePluginReferenceParents(input.reference, (id) => draft[id])
      : null;
  function selectionOf(input: FlarePluginInput): SchemaSelection | undefined {
    const selection = props.selections?.[input.id];
    // Options that declare their choices pick from them: nothing to load, nothing to type.
    if (input.kind === "options" && input.choices?.length)
      return selection ?? { options: [...input.choices], remote: false };
    if (!input.reference) return selection;
    return referenceParents(input) ? (selection ?? CLOSED) : CLOSED;
  }
  const referenceRequests = computed<FlarePluginReferenceRequest[]>(() =>
    props.inputs.flatMap((input) => {
      const parents = referenceParents(input);
      if (!input.reference || !parents) return [];
      const selected =
        typeof draft[input.id] === "string" && draft[input.id]
          ? (draft[input.id] as string)
          : undefined;
      return [{ id: input.id, reference: input.reference, parents, selected }];
    }),
  );
  const askedFor = new Map<string, string>();
  // Keep the host's selected value current for search/hydration; it decides when options need a read.
  watch(
    referenceRequests,
    (requests) => {
      for (const request of requests) {
        const key = JSON.stringify([
          request.reference,
          request.parents,
          request.selected,
        ]);
        if (askedFor.get(request.id) === key) continue;
        askedFor.set(request.id, key);
        referenceLoad(request);
      }
    },
    { immediate: true },
  );

  function validSelection(input: FlarePluginInput): boolean {
    const selection = selectionOf(input);
    if (!selection) return true;
    const values = Array.isArray(draft[input.id])
      ? (draft[input.id] as unknown[])
      : draft[input.id]
        ? [draft[input.id]]
        : [];
    // An optional reference the viewer cannot read stays empty and does not hold the form back.
    if (input.reference && selection.disabled && !values.length)
      return !input.required;
    if (
      selection.loading ||
      selection.error ||
      selection.invalid ||
      selection.disabled
    )
      return false;
    return values.every((value) =>
      selection.options.some(
        (option) => option.value === value && !option.disabled,
      ),
    );
  }
  function directoryOptions(input: FlarePluginInput) {
    const selection = selectionOf(input);
    const options = [...(selection?.options ?? [])];
    const values = Array.isArray(draft[input.id])
      ? (draft[input.id] as unknown[])
      : draft[input.id]
        ? [draft[input.id]]
        : [];
    for (const value of values)
      if (
        typeof value === "string" &&
        !options.some((option) => option.value === value)
      )
        options.push({
          value,
          // Unavailable only once a read has answered without it; loading or failed, that is not known.
          label: selection?.loading || selection?.error
            ? (selection.loading && props.selectionLabels?.loading) || props.selectionLabels?.placeholder || input.label
            : props.selectionLabels?.unavailable || input.label,
          disabled: true,
        });
    return options;
  }
  return { selectionOf, validSelection, directoryOptions };
}
