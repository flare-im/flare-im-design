import { expect, test, type Locator, type Page } from "@playwright/test";

// 浏览器验证真实排版和返回顺序。第一舞台将多选头部挂到会话标题位置，
// 第二舞台保留 360px 的浮动形态，头部和操作在同一个组件里。
const FRAME = "/embed/component-frame?name=MessageBatchToolbar&viewport=desktop";
const FLOATING = ".flare-batch-toolbar--floating";
const HEADER = ".stage--inline .flare-batch-header";
const INLINE = ".flare-batch-toolbar:not(.flare-batch-toolbar--floating)";

async function open(page: Page): Promise<void> {
  await page.goto(FRAME);
  await page.locator(FLOATING).waitFor();
  await page.locator(INLINE).waitFor();
}

async function expectRow(buttons: Locator, labels: string[]) {
  await expect(buttons).toHaveText(labels);
  const boxes = await buttons.evaluateAll((nodes) => nodes.map((node) => node.getBoundingClientRect().toJSON()));
  for (const [i, box] of boxes.entries()) {
    expect(Math.abs(box.y - boxes[0].y)).toBeLessThan(1);
    expect(box.height).toBeGreaterThanOrEqual(44);
    if (i) expect(box.x).toBeGreaterThanOrEqual(boxes[i - 1].right - 0.5);
    await expect(buttons.nth(i)).toBeInViewport({ ratio: 1 });
  }
}

test.describe("selection header and actions", () => {
  for (const width of [390, 1024]) {
    test(`three header controls and three actions stay in their rows at ${width}px`, async ({ page }) => {
      await page.setViewportSize({ width, height: 900 });
      await open(page);
      const header = page.locator(HEADER);
      const toolbar = page.locator(INLINE);
      const actions = toolbar.locator(".flare-batch-toolbar__actions > .flare-batch-btn");
      await expectRow(header.getByRole("button"), ["取消", "已选 3 条", "全选"]);
      await expectRow(actions, ["逐条转发", "合并转发", "删除"]);
      expect((await header.boundingBox())!.y).toBeLessThan((await toolbar.boundingBox())!.y);
      const wide = (await toolbar.boundingBox())!.width >= 608;
      expect(wide).toBe(width === 1024);
      for (const action of await actions.all()) {
        const icon = (await action.locator(".flare-icon").boundingBox())!;
        const label = (await action.getByText(/逐条转发|合并转发|删除/).boundingBox())!;
        if (wide) {
          expect(icon.x + icon.width).toBeLessThanOrEqual(label.x);
          expect(Math.abs(icon.y + icon.height / 2 - label.y - label.height / 2)).toBeLessThan(2);
        } else {
          expect(icon.y + icon.height).toBeLessThanOrEqual(label.y);
          expect(Math.abs(icon.x + icon.width / 2 - label.x - label.width / 2)).toBeLessThan(2);
        }
      }
      await actions.first().click();
      await expect(page.locator("[data-demo-status]")).toContainText("forwardEach");
      await header.getByText("已选 3 条").click();
      const sheet = page.getByRole("dialog");
      await expect(sheet).toBeVisible();
      await sheet.getByRole("button", { name: /取消选择|移除/ }).first().click();
      await page.keyboard.press("Escape");
      await expect(sheet).toBeHidden();
      await expect(header.getByText("已选 2 条")).toBeVisible();
      await header.getByText("全选").click();
      await expect(header.getByText("已选 8 条")).toBeVisible();
      await header.getByText("清空").click();
      await expect(header.getByText("选择消息")).toBeVisible();
      for (const action of await actions.all()) await expect(action).toBeDisabled();
    });
  }

  test("the floating stage keeps Cancel and keyboard actions reachable without scrolling", async ({ page }) => {
    await open(page);
    const bar = page.locator(FLOATING);
    const header = bar.locator(".flare-batch-header");
    const actions = bar.locator(".flare-batch-toolbar__actions > .flare-batch-btn");
    await expectRow(header.getByRole("button"), ["取消", "已选 3 条", "全选"]);
    await expectRow(actions, ["逐条转发", "合并转发", "删除"]);
    expect(await bar.evaluate((el) => el.scrollWidth - el.clientWidth)).toBeLessThanOrEqual(1);
    await actions.first().focus();
    await page.keyboard.press("Tab");
    await expect(actions.nth(1)).toBeFocused();
    await page.keyboard.press("Enter");
    await expect(page.locator("[data-demo-status]")).toContainText("forwardMerged");
    await header.getByText("取消").click();
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
  });
});

test.describe("leaving the selection", () => {
  test("Escape exits; while busy it is consumed and nothing exits", async ({ page }) => {
    await open(page);
    await page.locator("body").click({ position: { x: 5, y: 5 } });
    await page.getByRole("button", { name: "模拟批量进行中" }).click();
    await page.keyboard.press("Escape");
    await expect(page.locator(INLINE)).toBeVisible();
    await expect(page.locator(`${HEADER} [aria-label="退出多选"]`)).toBeDisabled();
    await page.getByRole("button", { name: "结束批量" }).click();
    await page.keyboard.press("Escape");
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
    await expect(page.locator("[data-demo-status]")).toHaveText("已退出多选。");
  });

  test("a sheet on top takes Escape first; the selection stays until the next press", async ({ page }) => {
    await open(page);
    await page.getByRole("button", { name: "打开面板" }).click();
    const sheet = page.locator('[role="dialog"]');
    await expect(sheet).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(sheet).toBeHidden();
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(2);
    await page.keyboard.press("Escape");
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
  });

  test("Escape inside an editable control belongs to the control", async ({ page }) => {
    await open(page);
    const draft = page.getByRole("textbox", { name: "草稿" });
    await draft.click();
    await page.keyboard.type("draft");
    await page.keyboard.press("Escape");
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(2);
    await expect(draft).toHaveValue("draft");
    await page.locator("body").click({ position: { x: 5, y: 5 } });
    await page.keyboard.press("Escape");
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
  });

  test("Cancel restores the conversation header, then back leaves the page", async ({ page }) => {
    await open(page);
    const back = page.locator(".stage--inline").getByRole("button", { name: "返回" });
    await expect(back).toBeHidden();
    await page.locator(HEADER).getByText("取消").click();
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
    await expect(page.locator("[data-demo-backs]")).toHaveText("返回次数 0");
    await back.click();
    await expect(page.locator("[data-demo-backs]")).toHaveText("返回次数 1");
  });

  test("the platform back (the browser's back here) leaves the selection without leaving the page", async ({ page }) => {
    await open(page);
    // 前提:适配器把当前历史条目标记成了「有层在听」,否则 goBack 只是把页面导航走 —— 那是假绿。
    await expect.poll(() => page.evaluate(() => Boolean((history.state as Record<string, unknown> | null)?.flareNativeBack))).toBe(true);
    const url = page.url();
    const draft = page.getByRole("textbox", { name: "草稿" });
    await draft.fill("keep this draft");
    await page.goBack();
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(0);
    await expect(draft).toHaveValue("keep this draft");
    await expect(page.locator("[data-demo-status]")).toHaveText("已退出多选。");
    expect(page.url()).toBe(url);
  });

  test("a hidden toolbar does not take Escape", async ({ page }) => {
    await open(page);
    await page.evaluate(() => {
      for (const stage of document.querySelectorAll<HTMLElement>(".stage")) stage.style.display = "none";
    });
    await page.locator("body").click({ position: { x: 5, y: 5 } });
    await page.keyboard.press("Escape");
    await expect(page.locator("[data-demo-status]")).not.toHaveText("已退出多选。");
    await expect(page.locator(".flare-batch-toolbar")).toHaveCount(2);
  });
});
