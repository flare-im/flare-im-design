import { expect, test, type Locator, type Page } from "@playwright/test";

async function expectVisibleFocusRing(sheet: Locator) {
  await expect(sheet.getByRole("textbox")).toBeFocused();
  const field = sheet.locator(".flare-textarea");
  await expect(field).not.toHaveCSS("box-shadow", "none");
  const clearance = await field.evaluate(node => {
    const box = node.getBoundingClientRect();
    const fields = node.closest(".flare-form-sheet__fields")!.getBoundingClientRect();
    return Math.min(box.left - fields.left, fields.right - box.right, box.top - fields.top, fields.bottom - box.bottom);
  });
  expect(clearance, "the 3px focus ring fits in the scroller").toBeGreaterThanOrEqual(3);
}

async function chooseMutedConversations(page: Page, width: number) {
  // On a phone the sheet moves focus to the option. The desktop combobox keeps
  // focus on its trigger and paints a highlight behind the pending option.
  const phone = width === 390;
  const filter = page.getByRole(phone ? "button" : "combobox", { name: "Message filter" });
  await filter.click();
  await expect(filter).toHaveAttribute("aria-expanded", "true");
  const option = page.getByText("Muted conversations", { exact: true });
  await expect(option).toBeVisible();
  await page.keyboard.press("ArrowDown");
  await page.keyboard.press("ArrowDown");
  if (phone) {
    const focused = page.getByRole("option", { name: "Muted conversations" });
    await expect(focused).toBeFocused();
    await expect(focused).toHaveCSS("outline-style", "solid");
  } else {
    await expect(filter).toBeFocused();
    const highlighted = page.locator(".n-base-select-option--pending");
    await expect(highlighted).toHaveText("Muted conversations");
    await expect.poll(() => highlighted.evaluate(node => getComputedStyle(node, "::before").backgroundColor))
      .not.toBe("rgba(0, 0, 0, 0)");
  }
  await page.keyboard.press("Enter");
  await expect(filter).toHaveAttribute("aria-expanded", "false");
  await expect(filter).toContainText("Muted conversations");
}

for (const width of [1280, 390]) {
  for (const mode of ["light", "dark"] as const) {
    test(`core surfaces at ${width}px in ${mode}`, async ({ page }) => {
      await page.setViewportSize({ width, height: 900 });
      await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
      await page.goto("/resources/surface-integrity-regression");
      await page.locator("#surface-integrity-fixture").waitFor();
      await page.evaluate(selected => {
        document.documentElement.dataset.flareTheme = selected;
        document.documentElement.classList.toggle("dark", selected === "dark");
      }, mode);
      const fixture = page.locator("#surface-integrity-fixture");
      await expect.poll(() => page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
      // The selected border keeps the inset focus ring visible in both themes.
      const search = page.locator(".flare-search");
      await expect(search).toHaveCSS("outline-style", "none");
      const selectedBorder = await search.evaluate(node => {
        const probe = document.createElement("span");
        probe.style.color = "var(--flare-color-border-selected)";
        node.append(probe);
        const color = getComputedStyle(probe).color;
        probe.remove();
        return color;
      });
      await page.getByRole("searchbox", { name: "Search messages" }).focus();
      await expect(search).toHaveCSS("outline", `${selectedBorder} solid 2px`);
      await expect(search).toHaveCSS("outline-offset", "-2px");
      await expect(search).toHaveCSS("box-shadow", "none");
      const textarea = page.locator(".flare-textarea").first();
      const bounds = await textarea.evaluate(node => {
        const field = node.querySelector("textarea")!.getBoundingClientRect();
        const counter = node.querySelector(".flare-textarea__count")!.getBoundingClientRect();
        return { fieldBottom: field.bottom, counterTop: counter.top, fits: node.scrollWidth <= node.clientWidth };
      });
      expect(bounds.counterTop).toBeGreaterThanOrEqual(bounds.fieldBottom);
      expect(bounds.fits).toBe(true);
      await expect(fixture).toHaveScreenshot(`core-surfaces-${width}-${mode}.png`);

      await chooseMutedConversations(page, width);
      await page.getByRole("button", { name: "Attachment preview" }).click();
      // FlareComposerMediaPreview is a kit sheet now (FlareBottomSheet; a FlareModal at desktop width), so it is
      // found the way a person finds it: the dialog named after its title.
      const preview = page.getByRole("dialog", { name: "发送附件" });
      await expect(preview).toBeVisible();
      const modalBounds = await preview.boundingBox();
      expect(modalBounds!.x).toBeGreaterThanOrEqual(0);
      expect(modalBounds!.x + modalBounds!.width).toBeLessThanOrEqual(width);
      await expect(preview).toHaveScreenshot(`attachment-surface-${width}-${mode}.png`);
      await preview.getByRole("button", { name: "取消", exact: true }).click();
      await page.getByRole("button", { name: "Edit note", exact: true }).click();
      // 390 是底部面板,1280 是 BottomSheet auto 交给的 FlareModal;两者都是 role="dialog"。
      const sheet = page.locator('[role="dialog"]');
      await expect(sheet).toBeVisible();
      const sheetBounds = await sheet.boundingBox();
      expect(sheetBounds!.x).toBeGreaterThanOrEqual(0);
      expect(sheetBounds!.x + sheetBounds!.width).toBeLessThanOrEqual(width);
      await expectVisibleFocusRing(sheet);
      await expect(sheet).toHaveScreenshot(`sheet-surface-${width}-${mode}.png`);
      await page.keyboard.press("Escape");
      await expect(sheet).toBeHidden();
      await expect(page.getByRole("button", { name: "Edit note", exact: true })).toBeFocused();
    });
  }
}
