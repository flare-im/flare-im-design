import { expect, test, type Locator } from "@playwright/test";

// FR-164: adjacent buttons can have disjoint boxes while the text spills out
// over its neighbour. Check both the boxes and their painted content.
async function expectLegibleButtons(actions: Locator, expected: number) {
  const buttons = actions.getByRole("button");
  await expect(buttons).toHaveCount(expected);
  const boxes = await buttons.evaluateAll((nodes) => nodes.map((node) => {
    const { left, right, top, bottom, width, height } = node.getBoundingClientRect();
    return {
      left, right, top, bottom, width, height,
      label: node.textContent?.trim(),
      overflows: node.scrollWidth > node.clientWidth + 1,
    };
  }));
  for (const [index, box] of boxes.entries()) {
    expect(box.width, box.label).toBeGreaterThan(0);
    expect(box.overflows, box.label).toBe(false);
    for (const other of boxes.slice(index + 1)) {
      const overlaps = box.left < other.right && box.right > other.left &&
        box.top < other.bottom && box.bottom > other.top;
      expect(overlaps, `${box.label} overlaps ${other.label}`).toBe(false);
    }
  }
  return boxes;
}

for (const width of [1280, 390]) {
  test(`a moment keeps engagement inline and options in More (${width}px)`, async ({ page }) => {
    await page.setViewportSize({ width, height: 1000 });
    await page.goto("/en/components/moment-card");
    const cards = page.locator(".flare-moment");
    await expect(cards).toHaveCount(2);
    for (const [index, label] of ["Like", "Liked"].entries()) {
      const card = cards.nth(index);
      const actions = card.locator(".flare-moment__keys");
      const boxes = await expectLegibleButtons(actions, 2);
      expect(boxes.map((box) => box.label)).toEqual([label, "Comment"]);
      const bounds = (await card.boundingBox())!;
      for (const box of boxes) {
        expect(box.height).toBe(44);
        expect(box.left).toBeGreaterThanOrEqual(bounds.x);
        expect(box.right).toBeLessThanOrEqual(bounds.x + bounds.width);
      }
      await expect(actions.getByRole("button").first()).toHaveCSS("padding-inline-start", "10px");
      await actions.getByRole("button", { name: label, exact: true, pressed: index === 1 }).click();
      const toggled = actions.getByRole("button", { name: index ? "Like" : "Liked", exact: true, pressed: index === 0 });
      await expect(toggled).toBeVisible();
      if (index === 0) await expect(toggled).toHaveAttribute("title", "Unlike");
    }
    // Only the second card grants Delete. Like and Comment never move into More.
    await expect(cards.first().getByRole("button", { name: "More" })).toHaveCount(0);
    const more = cards.last().getByRole("button", { name: "More" });
    await more.click();
    const menu = page.getByRole("menu", { name: "Moment options" });
    await expect(menu.getByRole("menuitem")).toHaveText(["Delete"]);
    await expect(menu).toBeInViewport({ ratio: 1 });
    const pop = (await menu.boundingBox())!;
    expect(pop.width).toBeGreaterThan((await more.boundingBox())!.width);
    await menu.getByRole("menuitem").click();
    await expect(menu).toBeHidden();
    await expect(more).toBeFocused();
  });
}

// The standalone action popover still supports compact hosts. Constrain that
// component directly so its overflow behaviour stays covered independently.
test("a squeezed popover clips an action rather than stacking them", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 1000 });
  await page.goto("/en/components/moment-action-popover");
  const popover = page.locator(".flare-moment-actions").first();
  await expect(popover).toBeVisible();
  await page.addStyleTag({ content: ".flare-moment-actions { max-width: 120px; }" });
  await expectLegibleButtons(popover, 2);
  expect((await popover.boundingBox())!.width).toBe(120);
  await expect(popover).toHaveCSS("overflow", "hidden");
  expect(await popover.evaluate((node) => node.scrollWidth > node.clientWidth)).toBe(true);
});
