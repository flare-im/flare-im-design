import { computed, ref, watch, type Ref } from "vue";
import type { FlareContact } from "../../shared/contracts";

/** Keep every sticky letter jump target mounted. Only build contact rows near the viewport. */
export function useContactWindow(root: Ref<HTMLElement | null>, groups: Ref<[string, FlareContact[]][]>) {
  const scrollTop = ref(0);
  const height = ref(640);
  const rowHeight = ref(60);
  const headingHeight = ref(34);
  const layout = computed(() => {
    let top = 0;
    return groups.value.map(([letter, rows]) => {
      const start = top + (letter ? headingHeight.value : 0);
      const end = start + rows.length * rowHeight.value;
      top = end;
      return { letter, rows, start, end, step: rowHeight.value };
    });
  });
  const windowed = computed(() => (layout.value.at(-1)?.end ?? 0) > 200 * rowHeight.value);
  const visible = computed(() => layout.value.map(({ letter, rows, start, step }) => {
    const clamp = (index: number) => Math.min(rows.length, Math.max(0, index));
    const first = windowed.value ? clamp(Math.floor((scrollTop.value - start) / step) - 6) : 0;
    const end = windowed.value ? clamp(Math.ceil((scrollTop.value + height.value - start) / step) + 6) : rows.length;
    return { letter, rows: rows.slice(first, end), before: first * step, after: (rows.length - end) * step };
  }));
  function measureScroll() {
    scrollTop.value = root.value?.scrollTop ?? 0;
  }
  function measure() {
    const list = root.value;
    if (!list) return;
    height.value = list.clientHeight || height.value;
    // Contact rows are single-line. Measure the actual scaled text and touch targets.
    rowHeight.value = list.querySelector<HTMLElement>("[data-contact-id]")?.offsetHeight || rowHeight.value;
    headingHeight.value = list.querySelector<HTMLElement>("[data-index-letter]")?.offsetHeight || headingHeight.value;
    measureScroll();
  }
  function position(id: string, sections = layout.value) {
    for (const section of sections) {
      const index = section.rows.findIndex(row => row.id === id);
      if (index >= 0) return section.start + index * section.step;
    }
  }
  watch([root, groups], measure, { flush: "post" });
  function moveTo(top: number) {
    scrollTop.value = Math.max(0, top);
    if (root.value) root.value.scrollTop = scrollTop.value;
  }
  watch(layout, (next, previous) => {
    const top = root.value?.scrollTop;
    if (!top) return;
    const group = previous.find(section => section.end > top);
    if (!group) return;
    const index = Math.max(0, Math.floor((top - group.start) / group.step));
    const anchor = group.rows[index];
    const updated = anchor && position(anchor.id, next);
    if (updated != null) moveTo(updated + top - group.start - index * group.step);
  }, { flush: "post" });
  function reveal(id: string) {
    const top = position(id);
    if (top == null) return false;
    moveTo(top - (groups.value[0]?.[0] ? headingHeight.value : 0));
    return true;
  }
  return { visible, measure, measureScroll, reveal };
}
