// FlarePluginView's setup, shared with its internal parts (PluginViewBlock, PluginViewActions, PluginViewDialogs):
// the view builds it once and provides it; the parts draw from it and never keep state of their own.
import { inject, provide, type InjectionKey } from "vue";
import type { FlarePluginViewProps } from "../FlarePluginView.vue";
import type {
  FlarePluginActionPayload,
  FlarePluginFileAction,
  FlarePluginLocationAction,
  FlarePluginProtectedMediaRead,
  FlarePluginQrRefresh,
  FlarePluginReferenceRequest,
} from "../../../shared/contracts/plugin-ui";
import { usePluginViewActions } from "./usePluginViewActions";
import { usePluginViewState } from "./usePluginViewState";

type Defaulted =
  | "busy" | "errorPresentation" | "showError" | "embedded" | "inset" | "rowsLayout" | "contentLayout"
  | "presentation" | "actionsPlacement" | "actionLayout" | "formPresentation" | "labelRows" | "members"
  | "formErrors" | "settleToken" | "upgradeBusy" | "offline";
/** FlarePluginView's props after its defaults. */
export type PluginViewProps = Readonly<FlarePluginViewProps & Required<Pick<FlarePluginViewProps, Defaulted>>>;
/** FlarePluginView's emit. */
export interface PluginViewEmit {
  (event: "interactionChange", active: boolean): void;
  (event: "done"): void;
  (event: "action", actionId: string, payload: FlarePluginActionPayload): void;
  (event: "fileAction", value: FlarePluginFileAction): void;
  (event: "locationAction", value: FlarePluginLocationAction): void;
  (event: "openDetail", row?: { key: string; input: unknown }): void;
  (event: "loadMore", cursor: string, source: string): void;
  (event: "selectionSearch", id: string, query: string): void;
  (event: "selectionRetry", id: string): void;
  (event: "selectionMore", id: string): void;
  (event: "referenceLoad", request: FlarePluginReferenceRequest): void;
  (event: "protectedMediaRead", read: FlarePluginProtectedMediaRead): void;
  (event: "qrRefresh", request: FlarePluginQrRefresh): void;
}

function createPluginView(props: PluginViewProps, emit: PluginViewEmit) {
  const state = usePluginViewState(props, emit);
  return { props, emit, ...state, ...usePluginViewActions(props, emit, state) };
}
export type PluginViewContext = ReturnType<typeof createPluginView>;
const pluginViewKey: InjectionKey<PluginViewContext> = Symbol("flare-plugin-view");

/** Builds the view's setup and provides it to its parts. */
export function usePluginView(props: PluginViewProps, emit: PluginViewEmit): PluginViewContext {
  const ctx = createPluginView(props, emit);
  provide(pluginViewKey, ctx);
  return ctx;
}

/** The enclosing FlarePluginView's setup; the parts are only drawn inside one. */
export function usePluginViewContext(): PluginViewContext {
  const ctx = inject(pluginViewKey);
  if (!ctx) throw new Error("PluginView parts render only inside FlarePluginView");
  return ctx;
}
