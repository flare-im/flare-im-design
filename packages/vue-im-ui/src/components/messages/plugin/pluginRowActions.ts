// The rows a rows block draws and the actions each row offers, shared by PluginRowsBlock and its list layout.
import { computed } from "vue";
import {
  flarePluginRowsOnce,
  type FlarePluginAction,
  type FlarePluginRow,
  type FlarePluginRowsBlock,
} from "../../../shared/contracts/plugin-ui";

export function usePluginRowActions(props: {
  readonly block: FlarePluginRowsBlock;
  readonly busyActionId?: string;
  readonly busyRow?: string | null;
}) {
  const rows = computed(() => flarePluginRowsOnce(props.block.rows));
  const actionOf = (id: string) =>
    props.block.actions.find((action) => action.id === id);
  /** Only the in-flight row's key spins (the others wait through `busy`). */
  const spins = (row: FlarePluginRow, action: FlarePluginAction) =>
    props.busyActionId === action.id && props.busyRow === row.key;
  /** The row's actions the block declares, with the input the view bound for each. */
  const rowActions = (row: FlarePluginRow) =>
    row.actions.flatMap((ra) => {
      const action = actionOf(ra.id);
      return action ? [{ action, input: ra.input }] : [];
    });
  return { rows, actionOf, spins, rowActions };
}
