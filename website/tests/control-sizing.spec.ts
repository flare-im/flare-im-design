import { expect, test } from "@playwright/test";

// Token sizes stay distinct for a mouse. On touch, the kit reserves a real
// 44px box and a 20px glyph even for the smaller variants.
for (const touch of [false, true]) {
  test.describe(touch ? "touch" : "mouse", () => {
    test.use({ hasTouch: touch, isMobile: touch });
    test("icon buttons honor the size tokens and pointer target", async ({ page }) => {
      const viewport = touch ? "mobile" : "desktop";
      await page.setViewportSize({ width: touch ? 390 : 1280, height: 800 });
      await page.goto(`/embed/component-frame?name=IconButton&viewport=${viewport}`);
      await page.locator(".flare-icon-button").first().waitFor();
      expect(await page.evaluate(() => matchMedia("(pointer: coarse)").matches)).toBe(touch);
      for (const [name, side, glyph] of [["sm", 30, 16], ["md", 38, 20], ["lg", 46, 24]] as const) {
        const buttons = page.locator(`.flare-icon-button--${name}`);
        const sizes = await buttons.evaluateAll((nodes) => nodes.map((node) => {
          const rect = node.getBoundingClientRect();
          const hit = getComputedStyle(node, "::after");
          return {
            width: rect.width, height: rect.height,
            glyph: parseFloat(getComputedStyle(node.querySelector(".flare-icon")!).fontSize),
            hitWidth: parseFloat(hit.width), hitHeight: parseFloat(hit.height),
          };
        }));
        expect(sizes.length, name).toBeGreaterThan(0);
        const drawn = touch ? Math.max(44, side) : side;
        for (const size of sizes) {
          expect(size, name).toEqual({
            width: drawn, height: drawn, glyph: touch ? Math.max(20, glyph) : glyph,
            hitWidth: touch ? drawn : 48, hitHeight: touch ? drawn : 48,
          });
        }
      }
    });
  });
}

test.describe("touch geometry", () => {
  test.use({ viewport: { width: 390, height: 800 }, hasTouch: true, isMobile: true });

  // The coarse-pointer floor must not distort a switch track or a checkbox.
  for (const [name, selector, width, height] of [
    ["Switch", ".flare-switch", 44, 26],
    ["Checkbox", ".flare-checkbox__box", 20, 20],
  ] as const) {
    test(`${name} keeps its drawn geometry on a touch pointer, and still hits 44`, async ({ page }) => {
      await page.goto(`/embed/component-frame?name=${name}&viewport=mobile`);
      const m = await page.locator(selector).first().evaluate((node) => {
        const rect = node.getBoundingClientRect();
        const after = getComputedStyle(node, "::after");
        return {
          w: Math.round(rect.width), h: Math.round(rect.height),
          hitW: parseFloat(after.width), hitH: parseFloat(after.height),
          coarse: matchMedia("(pointer: coarse)").matches,
        };
      });
      expect(m.coarse).toBe(true);
      expect(m.w).toBe(width);
      expect(m.h).toBe(height);
      expect(m.hitW).toBeGreaterThanOrEqual(44);
      expect(m.hitH).toBeGreaterThanOrEqual(44);
    });
  }

  // docs/components/reaction.md puts each compact fill at the top of a
  // separate touch slot. The button owns the slot and ::before paints the fill.
  test("ReactionSummary keeps compact pills inside distinct touch targets", async ({ page }) => {
    await page.goto("/embed/component-frame?name=ReactionSummary&viewport=mobile");
    const pills = page.locator("button.flare-reaction-pill");
    await expect(pills).toHaveCount(4);
    const slots = await pills.evaluateAll((nodes) => nodes.map((node) => {
      const { left, right, width, height } = node.getBoundingClientRect();
      const fill = getComputedStyle(node, "::before");
      return {
        left, right, width, height, top: fill.top, drawn: parseFloat(fill.height),
        text: node.classList.contains("flare-reaction-pill--add") ? 0 : parseFloat(getComputedStyle(node).lineHeight),
      };
    }));
    expect(await page.evaluate(() => matchMedia("(pointer: coarse)").matches)).toBe(true);
    for (const [index, slot] of slots.entries()) {
      expect(slot.width).toBeGreaterThanOrEqual(44);
      expect(slot.height).toBeGreaterThanOrEqual(44);
      expect(slot.top).toBe("0px");
      expect(slot.drawn).toBe(Math.max(22, slot.text));
      expect(slot.height - slot.drawn).toBe(22);
      if (index) expect(slot.left).toBeGreaterThanOrEqual(slots[index - 1].right + 4);
    }
  });
});
