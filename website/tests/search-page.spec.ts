import { expect, test, type Locator, type Page } from "@playwright/test";

test.use({ viewport: { width: 390, height: 800 }, hasTouch: true, isMobile: true });

async function openSearchPage(page: Page) {
  await page.goto("/embed/component-frame?name=GlobalSearchPanel");
  const panel = page.locator(".flare-search-panel--page");
  await panel.waitFor();
  return panel;
}

async function expectHittableCorners(target: Locator) {
  const hits = await target.evaluate(node => {
    const box = node.getBoundingClientRect();
    return [box.top + 2, box.bottom - 2].flatMap(y =>
      [box.left + 2, box.right - 2].map(x => node.contains(document.elementFromPoint(x, y))),
    );
  });
  expect(hits).toEqual([true, true, true, true]);
}

test("recent chats open from a full-width row and each search scope is tappable", async ({ page }) => {
  const panel = await openSearchPage(page);
  const head = panel.locator(".flare-search-panel__head");
  await expect(head).toHaveCSS("position", "static");
  await expect(head).toHaveCSS("border-bottom-width", "1px");
  const fieldInset = await head.evaluate(node => {
    const field = node.querySelector(".flare-search")!.getBoundingClientRect();
    const box = node.getBoundingClientRect();
    return [field.left - box.left, box.right - field.right];
  });
  expect(fieldInset).toEqual([16, 16]);
  await expect(panel.locator(".flare-search-panel__status")).toHaveCount(0);
  await expect(panel.getByRole("button", { name: "取消" })).toHaveCount(0);
  await expect(panel.getByText("最近会话")).toHaveCSS("padding-left", "18px");
  await expect(panel.getByText("快捷入口")).toBeVisible();
  const recent = panel.getByRole("button", { name: "Ivy Chen" });
  const layout = await recent.evaluate(row => {
    const body = row.closest(".flare-search-panel__body")!;
    const box = row.getBoundingClientRect();
    return {
      height: box.height,
      fullWidth: box.width === body.clientWidth,
      avatarInset: row.firstElementChild!.getBoundingClientRect().left - box.left,
    };
  });
  expect(layout).toEqual({ height: 59, fullWidth: true, avatarInset: 18 });
  await expectHittableCorners(recent);

  const scopes = panel.getByRole("tablist");
  await expect(scopes.getByRole("tab")).toHaveText(["全部", "好友", "群聊"]);
  expect(await scopes.evaluate(node => node.scrollHeight - node.clientHeight)).toBe(0);
  for (const tab of await scopes.getByRole("tab").all()) {
    expect((await tab.boundingBox())!.height).toBeGreaterThanOrEqual(44);
    await expectHittableCorners(tab);
    await tab.tap();
    await expect(tab).toHaveAttribute("aria-selected", "true");
    const underline = await tab.evaluate(node => {
      const line = getComputedStyle(node.querySelector(".flare-filter-tab__line")!);
      return { height: line.height, spansLabel: line.width === getComputedStyle(node).width };
    });
    expect(underline).toEqual({ height: "2px", spansLabel: true });
  }
  await scopes.getByRole("tab", { name: "全部" }).tap();
  await recent.tap({ position: { x: 2, y: 2 } });
  await expect(page.getByRole("status")).toHaveText("Ivy Chen");
  await expect(panel.getByRole("searchbox")).toHaveValue("");
  await panel.getByRole("button", { name: "添加好友" }).tap();
  await expect(page.getByRole("status")).toHaveText("添加好友");
});

test("show more selects the full scope, only results scroll and changing scope resets them", async ({ page }) => {
  const panel = await openSearchPage(page);
  const field = panel.getByRole("searchbox");
  await field.fill("Chen");
  await field.press("Enter");
  const rows = panel.locator(".flare-search-panel__results .flare-search-row");
  await expect(rows).toHaveCount(8);
  await expect(rows.first()).toHaveCSS("height", "59px");
  await expect(rows.first()).toHaveCSS("padding-left", "18px");
  await expect(rows.locator(".flare-search-row__sub")).toHaveCount(0);
  const more = panel.getByRole("button", { name: "查看更多" });
  await more.tap();
  await expect(panel.getByRole("tab", { name: "好友" })).toHaveAttribute("aria-selected", "true");
  await expect(rows).toHaveCount(9);
  await expect(more).toHaveCount(0);
  await expect(field).toHaveValue("Chen");

  const body = panel.locator(".flare-search-panel__body");
  const scroll = await panel.evaluate(node => {
    const body = node.querySelector(".flare-search-panel__body")!;
    const field = node.querySelector("input[type=search]")!;
    const before = field.getBoundingClientRect().top;
    body.scrollTop = 200;
    return {
      scrolled: body.scrollTop,
      fieldMoved: field.getBoundingClientRect().top - before,
      outer: node.scrollTop,
      overflowX: body.scrollWidth > body.clientWidth,
    };
  });
  expect(scroll).toEqual({ scrolled: 200, fieldMoved: 0, outer: 0, overflowX: false });
  await panel.getByRole("tab", { name: "全部" }).tap();
  await expect(rows).toHaveCount(8);
  await expect(more).toBeVisible();
  // Both result sets overflow, so a reset cannot be caused by shrinking to fit.
  expect(await body.evaluate(node => node.scrollHeight - node.clientHeight)).toBeGreaterThan(0);
  await expect.poll(() => body.evaluate(node => node.scrollTop)).toBe(0);
  await panel.getByRole("button", { name: "清除搜索" }).tap();
  await expect(field).toHaveValue("");
  await expect(panel.getByText("最近会话")).toBeVisible();
});

test.describe("desktop global search", () => {
  test.use({ viewport: { width: 1280, height: 800 }, hasTouch: false, isMobile: false });

  test("the search bar owns the palette's only cancel button", async ({ page }) => {
    await page.goto("/embed/component-frame?name=GlobalSearchOverlay");
    const open = page.getByRole("button", { name: "打开全局搜索" });
    await open.click();
    const dialog = page.getByRole("dialog", { name: "全局搜索" });
    await expect(dialog.getByRole("searchbox")).toBeFocused();
    const cancel = dialog.getByRole("button", { name: "取消" });
    await expect(cancel).toHaveCount(1);
    await expect(cancel).toHaveText("Esc");
    await cancel.click();
    await expect(dialog).toBeHidden();
    await expect(open).toBeFocused();
  });
});
