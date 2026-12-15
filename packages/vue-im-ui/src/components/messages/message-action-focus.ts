/** Native buttons retain Tab and Enter. Arrows stay inside the active message controls. */
export function moveMessageActionFocus(event: KeyboardEvent) {
  if (!event.key.startsWith("Arrow")) return;
  const root = event.currentTarget as HTMLElement;
  const buttons = [...root.querySelectorAll<HTMLButtonElement>("button:not(:disabled)")];
  const index = buttons.indexOf(event.target as HTMLButtonElement);
  if (index < 0) return;
  event.preventDefault();
  event.stopPropagation();
  const style = getComputedStyle(root);
  const columns = style.display === "grid" ? style.gridTemplateColumns.split(" ").length : 1;
  const horizontal = style.direction === "rtl" ? -1 : 1;
  const step = event.key === "ArrowDown" ? columns : event.key === "ArrowUp" ? -columns
    : event.key === "ArrowLeft" ? -horizontal : horizontal;
  buttons[(index + step + buttons.length) % buttons.length]?.focus();
}
