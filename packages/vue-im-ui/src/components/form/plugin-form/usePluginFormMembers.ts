import { computed, ref, watch } from "vue";
import type { FlareContactPickerEntry } from "../../../shared/contracts/contact-picker";
import { flarePluginMaxItems, type FlarePluginInput, type FlarePluginMember } from "../../../shared/contracts/plugin-ui";

/** FlarePluginForm's members inputs: the kit ContactPicker over the host's candidates. */
export function usePluginFormMembers(
  props: {
    readonly inputs: FlarePluginInput[];
    readonly members: FlarePluginMember[];
    readonly membersLoading?: boolean;
    readonly membersRevision?: number;
    readonly membersError?: string;
    readonly onMembersOpen?: () => void;
    readonly onMemberSearch?: (query: string) => void;
  },
  draft: Record<string, unknown>,
  set: (id: string, value: unknown) => void,
) {
  const picking = ref<FlarePluginInput | null>(null);
  let pickingRevision = props.membersRevision ?? 0;
  const chosenMembers = ref<Record<string, FlarePluginMember>>({});
  watch(() => props.membersRevision ?? 0, () => {
    picking.value = null;
    chosenMembers.value = {};
    for (const input of props.inputs) if (input.kind === "members") set(input.id, []);
  });
  watch(picking, input => {
    if (input) {
      pickingRevision = props.membersRevision ?? 0;
      props.onMembersOpen?.();
      props.onMemberSearch?.("");
    }
  });
  const memberEntries = computed<FlareContactPickerEntry[]>(() =>
    props.members.map((m) => ({
      userId: m.userId,
      name: m.name,
      avatarUrl: m.avatarUrl,
    })),
  );
  const initialMembers = computed<FlareContactPickerEntry[]>(() => {
    const ids = picking.value && draft[picking.value.id];
    return Array.isArray(ids)
      ? ids.map(userId => memberEntries.value.find(entry => entry.userId === userId)
        ?? chosenMembers.value[userId] ?? { userId, name: userId })
      : [];
  });
  const chosenNames = (id: string) => {
    const ids = Array.isArray(draft[id]) ? (draft[id] as string[]) : [];
    return ids
      .map(
        (userId) =>
          props.members.find((m) => m.userId === userId)?.name ?? chosenMembers.value[userId]?.name ?? userId,
      )
      .join("、");
  };
  function pickMembers(entries: FlareContactPickerEntry[]): void {
    if (pickingRevision !== (props.membersRevision ?? 0) || props.membersLoading || props.membersError) return;
    const input = picking.value;
    picking.value = null;
    if (input) {
      // Each remote search page is partial. The picker retains selections from pages in this scope.
      const selected = entries.slice(0, flarePluginMaxItems(input));
      for (const member of selected) chosenMembers.value[member.userId] = member;
      set(
        input.id,
        selected.map(member => member.userId),
      );
    }
  }
  return { picking, initialMembers, memberEntries, chosenNames, pickMembers };
}
