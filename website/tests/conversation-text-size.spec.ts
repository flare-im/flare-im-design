import { expect, test } from "@playwright/test";

for (const [width, theme] of [[240, "light"], [320, "dark"]] as const) {
  test(`conversation rows fit enlarged text at ${width}px in ${theme}`, async ({ page }) => {
    await page.goto(`/resources/conversation-regression?brand=violet&theme=${theme}&width=${width}`);
    const list = page.locator(".im-conv-list");
    const rows = list.getByRole("listitem");
    await expect(rows).toHaveCount(8);
    await page.evaluate(() => document.fonts.ready);

    const first = rows.first().getByRole("button");
    const title = first.locator(".im-conv-item__title");
    const defaultName = await first.getAttribute("aria-label");
    const defaultHeight = await first.evaluate(node => node.getBoundingClientRect().height);
    const defaultFontSize = await title.evaluate(node => Number.parseFloat(getComputedStyle(node).fontSize));
    await expect(first).toHaveAccessibleName(/产品设计周会/);
    await expect(first).toHaveAccessibleName(/王芳: 下周的评审材料已更新/);
    await page.keyboard.press("Tab");
    await expect(first).toBeFocused();
    await expect(first).toHaveCSS("outline-style", "solid");

    await page.addStyleTag({ content: "html { font-size: 200% !important; }" });

    await expect.poll(() => title.evaluate(node => Number.parseFloat(getComputedStyle(node).fontSize))).toBeCloseTo(defaultFontSize * 2);
    await expect.poll(() => first.evaluate(node => node.getBoundingClientRect().height)).toBeGreaterThan(defaultHeight);
    await expect(first).toHaveAccessibleName(defaultName!);
    await expect(first).toBeFocused();
    await expect(first).toHaveCSS("outline-style", "solid");
    await expect(list.getByText("999+", { exact: true })).toBeVisible();
    await expect(list.getByText("[发送失败]", { exact: true })).toBeVisible();

    const issues = await rows.evaluateAll(nodes => nodes.flatMap(row => {
      const fields = row.querySelectorAll<HTMLElement>(
        ".im-conv-item__title, .im-conv-item__preview, .im-conv-item__time, .im-conv-item__prefix, .im-conv-item__unread-pill",
      );
      const rowBounds = row.getBoundingClientRect();
      const issues: string[] = [];
      for (const field of fields) {
        if (!field.textContent?.trim()) continue;
        const bounds = field.getBoundingClientRect();
        if (bounds.width === 0 || bounds.left < rowBounds.left || bounds.right > rowBounds.right + 1) {
          issues.push(`${field.className} exceeds the row width`);
        }
        if (field.scrollHeight > field.clientHeight + 1) {
          const style = getComputedStyle(field);
          const lines = Number.parseInt(style.getPropertyValue("-webkit-line-clamp"), 10);
          const fullLinesHeight = lines * Number.parseFloat(style.lineHeight);
          if (!lines || Math.abs(bounds.height - fullLinesHeight) > 1) issues.push(`${field.className} clips vertically`);
        }
        if (field.matches(".im-conv-item__prefix, .im-conv-item__unread-pill") && field.scrollWidth > field.clientWidth + 1) {
          issues.push(`${field.className} clips the status label`);
        }
      }
      return issues.map(issue => `${row.getAttribute("data-conversation-id")}: ${issue}`);
    }));
    expect(issues).toEqual([]);
  });
}

test("keyboard focus reaches both ends of a virtual conversation list with enlarged text", async ({ page }) => {
  await page.goto("/resources/performance-regression?conversations=1000&messages=0");
  await expect(page.locator('[data-perf-ready="true"]')).toBeVisible();
  const list = page.locator('[data-perf-case="conversations"] .im-conv-list');
  const first = list.locator('[data-conversation-id="conv-0"]').getByRole("button");
  const second = list.locator('[data-conversation-id="conv-1"]').getByRole("button");
  const last = list.locator('[data-conversation-id="conv-999"]').getByRole("button");
  const defaultHeight = await first.evaluate(node => node.clientHeight);
  await expect(first.locator(".im-conv-item__title")).toHaveCSS("font-size", "15px");
  await page.addStyleTag({ content: "html { font-size: 200% !important; }" });
  await expect(first.locator(".im-conv-item__title")).toHaveCSS("font-size", "30px");
  await page.keyboard.press("Tab");
  await expect(first).toBeFocused();
  await expect(last).toHaveCount(0);
  await page.keyboard.press("ArrowDown");
  await expect(second).toBeFocused();
  await page.keyboard.press("ArrowUp");
  await expect(first).toBeFocused();

  await page.keyboard.press("End");
  await expect(last).toBeFocused();
  await expect(last).toBeInViewport({ ratio: 0.99 });
  await expect(first).toHaveCount(0);
  await expect.poll(() => list.evaluate((node, estimate) => {
    const firstRendered = node.querySelector<HTMLElement>("[data-conversation-id]")!;
    const firstIndex = Number(firstRendered.dataset.conversationId!.slice("conv-".length));
    const spacerHeight = node.querySelector<HTMLElement>(".im-conv-list__spacer")!.clientHeight;
    return spacerHeight - firstIndex * estimate;
  }, defaultHeight)).toBeGreaterThan(0);

  await page.keyboard.press("Home");
  await expect(first).toBeFocused();
  await expect(first).toBeInViewport({ ratio: 0.99 });
  await expect(last).toHaveCount(0);
});
