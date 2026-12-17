import type { FlarePluginPageViewModel, FlarePluginRow, FlarePluginRowsBlock } from "./plugin-ui";

// Both the declarative fallback and the Web bundle project the same record columns.
// The server supplies the annual count and total independently of the current cursor.
export function flareRedPacketRecords(view: FlarePluginPageViewModel) {
  const list = view.blocks?.find((block): block is FlarePluginRowsBlock =>
    block.kind === "rows" && block.icon === "red-packet" && block.columns.length === 4
    && (block.source === "plugin.redpacket.ui.sent" || block.source === "plugin.redpacket.ui.received"));
  if (!list) return;
  const hero = view.blocks?.find(block => block.kind === "hero");
  if (!hero?.amount && list.columns[2]?.format !== "time") return;
  const count = view.blocks?.find(block => block.kind === "fields")?.fields[0]?.format;
  const action = list.actions.find(item => item.target?.kind === "page" && !item.confirm && !item.disabledReason);
  return {
    sent: list.source === "plugin.redpacket.ui.sent",
    label: hero?.label,
    total: hero?.format?.kind === "money" ? hero.format : undefined,
    count: count?.kind === "count" ? count.count : undefined,
    emptyText: list.emptyText,
    rows: list.rows.map((row: FlarePluginRow) => {
      const [amount, title, time, status] = row.cells;
      const person = title?.format;
      return {
        key: row.key,
        amount: amount?.format?.kind === "money" ? amount.format : undefined,
        title: person?.kind === "person" ? title.user?.name : title?.text,
        sender: person?.kind === "person" ? person.userId : undefined,
        time: time?.timeMs,
        status: status?.text,
        open: row.actions.find(item => item.id === action?.id),
      };
    }),
  };
}
export type FlareRedPacketRecordsModel = NonNullable<ReturnType<typeof flareRedPacketRecords>>;
