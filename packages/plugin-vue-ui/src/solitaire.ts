import type { FlarePluginAction, FlarePluginViewModel } from "@flareim/design-vue";

export function solitaireEditFields(editText?: string) {
  return editText ? {
    formChangeActions: ["join"],
    formInitialValues: (id: string) => id === "join" ? { text: editText } : undefined,
  } : {};
}

/** Preserve the resolved ids and permissions, including actions in the overflow menu. */
export function solitairePresentation(
  message: { pluginId: string; contributionId: string } | null | undefined,
  view: FlarePluginViewModel & { data?: Record<string, unknown> },
  editLabel: string,
) {
  if (message?.pluginId !== "plugin.solitaire" || message.contributionId !== "plugin.solitaire.card" || !view.available) {
    return { view, editText: undefined };
  }
  // Detail may omit card data. Core then binds the viewer's registration to the text default.
  const entry = view.data ? view.data.myEntry : view.inputs?.find(input => input.id === "text")?.default;
  const joined = view.data ? view.data.joined === true : typeof entry === "string" && Boolean(entry.trim());
  const description = [view.title, typeof entry === "string" ? entry : ""].map(text => text.trim()).filter(Boolean).join("\n");
  let editText: string | undefined;
  function decorate(action: FlarePluginAction) {
    if (action.id === "join" && action.disabledReason == null && joined) {
      if (typeof entry === "string" && entry.trim()) editText = entry;
      return { ...action, label: editLabel };
    }
    if (action.id === "withdraw" && !action.confirm?.trim()) return { ...action, confirm: description || action.label };
    return action;
  }
  return {
    view: { ...view, actions: view.actions.map(decorate), menuActions: view.menuActions?.map(decorate) },
    editText,
  };
}
