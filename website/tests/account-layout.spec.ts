import { expect, test } from "@playwright/test";
import { readFileSync } from "node:fs";
const vectors = JSON.parse(readFileSync(new URL("../../spec/account-layout-vectors.json", import.meta.url), "utf8")) as {
  metrics: { pageGutter: number; gridInnerThreshold: number; cardGap: number; formMaxWidth: number };
  viewports: Array<{ width: number; outerWidth: number }>;
  cases: Array<{ id: string; locale: string; layout: string; expected: { urgentTexts: string[]; informationTexts: string[]; exactAmounts: string[] } }>;
};
// Plugin experience R1 changed the outside gutters. The grid threshold is a content width.
const desktopGutter = 24;
const gridBreakpoint = vectors.metrics.gridInnerThreshold + 2 * desktopGutter;

for (const viewport of vectors.viewports) for (const mode of ["light", "dark"] as const) {
  test(`shared account layouts ${viewport.width}px ${mode}`, async ({ page }, testInfo) => {
    await page.setViewportSize({ width: viewport.width, height: 1200 });
    await page.emulateMedia({ colorScheme: mode });
    await page.goto("/embed/component-frame?name=RedPacketCard&viewport=mobile");
    await page.locator(".flare-red-packet").first().waitFor();
    await page.evaluate(mode => {
      document.documentElement.dataset.flareTheme = mode;
      document.documentElement.classList.toggle("dark", mode === "dark");
    }, mode);
    for (let index = 0; index < vectors.cases.length; index++) {
      const item = vectors.cases[index];
      await page.evaluate(async index => (await import("/tests/fixtures/account-layout.ts")).mountAccountLayoutFixture(index), index);
      const header = page.locator(".flare-screen__header"), body = page.locator(".flare-screen__body");
      const headerBox = (await header.boundingBox())!, bodyBox = (await body.boundingBox())!;
      expect(headerBox.width, item.id).toBeCloseTo(viewport.outerWidth, 0);
      expect(bodyBox.x, item.id).toBeCloseTo(headerBox.x, 0);
      expect(bodyBox.width, item.id).toBeCloseTo(headerBox.width, 0);
      const phone = viewport.width < 600;
      const gutter = phone ? vectors.metrics.pageGutter : desktopGutter;
      const back = (await page.locator(".flare-screen__back").boundingBox())!;
      // A phone back key is the full touch target (as Flutter on touch); the header keeps 56 with 4px above and below.
      expect([back.width, back.height]).toEqual(phone ? [48, 48] : [38, 36]);
      expect(headerBox.height).toBe(phone ? 56 : 60);
      const padding = await page.locator(".flare-plugin-page__scroll").evaluate(node => {
        const style = getComputedStyle(node);
        return [style.paddingTop, style.paddingLeft, style.paddingBottom];
      });
      expect(padding).toEqual(["12px", `${gutter}px`, "20px"]);
      if (item.layout !== "flow") {
        for (const text of item.expected.urgentTexts) await expect(page.getByText(text, { exact: true })).toBeVisible();
        for (const text of item.expected.informationTexts) await expect(page.getByText(text, { exact: true })).toBeHidden();
        const toggle = page.locator("[data-account-information]");
        expect((await toggle.boundingBox())!.height).toBeGreaterThanOrEqual(48);
      }
      if (item.layout === "wallet") {
        const balance = page.locator("[data-account-balance]").first();
        await expect(balance).toHaveText("••••");
        await page.getByRole("button", { name: item.locale === "zh-CN" ? "显示余额" : "Show balance", exact: true }).click();
        await expect(balance).toHaveText(item.expected.exactAmounts[0]);
        const cards = page.locator("[data-account-entry]");
        await expect(cards).toHaveCount(2);
        const first = (await cards.nth(0).boundingBox())!, second = (await cards.nth(1).boundingBox())!;
        const twoColumns = viewport.outerWidth >= gridBreakpoint;
        expect(Math.abs(first.y - second.y) < 1, item.id).toBe(twoColumns);
        if (twoColumns) expect(first.height, `${item.id}: long content sets its own card height`).toBeGreaterThan(second.height);
        if (phone) {
          const details = page.locator(".flare-account-view__wallet-card-details");
          await expect(details).toHaveCSS("flex-wrap", "wrap");
          await expect(details.locator("dd").first()).toHaveCSS("font-size", "12px");
          await expect(details.locator("dd").first()).toHaveCSS("font-weight", "500");
          await expect(page.locator("[data-other-wallets]")).toContainText(item.expected.exactAmounts[1]);
        } else {
          await expect(page.locator("[data-wallet-card-foot]")).toHaveCount(2);
          await expect(page.locator(".flare-account-view__wallet-card-details")).toHaveCount(0);
        }
      }
      if (item.layout === "flow") {
        // The labeled form now sits directly on the page, without a second receipt inset.
        const available = viewport.outerWidth - 2 * gutter;
        expect((await page.locator("[data-inline-action-form]").boundingBox())!.width, item.id).toBeCloseTo(Math.min(available, vectors.metrics.formMaxWidth), 0);
      }
      const overflow = await page.locator(".flare-account-view").evaluate(node => {
        const box = node.getBoundingClientRect();
        return [...node.querySelectorAll("button, input, textarea, select, [data-account-balance], dd")].filter(el => el.getClientRects().length).filter(el => {
          const rect = el.getBoundingClientRect();
          return rect.left < box.left - 1 || rect.right > box.right + 1;
        }).map(el => el.className);
      });
      expect(overflow, item.id).toEqual([]);
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), item.id).toBe(true);
      if ([390, 1360].includes(viewport.width)) await page.screenshot({ path: testInfo.outputPath(`${item.id}.png`) });
    }
  });
}

test("page frame is stable across states and respects explicit widths", async ({ page }) => {
  await page.setViewportSize({ width: 1360, height: 1200 });
  await page.goto("/embed/component-frame?name=RedPacketCard&viewport=mobile");
  await page.locator(".flare-red-packet").first().waitFor();
  for (const state of ["loading", "error", "unavailable", "document", "loaded"]) for (const width of [undefined, 640, null]) {
    await page.evaluate(async ({ state, width }) => (await import("/tests/fixtures/account-layout.ts")).mountAccountLayoutFixture(0, state, width), { state, width });
    const expected = width === null ? 1360 : width ?? 880;
    for (const selector of [".flare-screen__header", ".flare-screen__body"]) expect((await page.locator(selector).boundingBox())!.width, `${state}/${width}`).toBeCloseTo(expected, 0);
    if (state === "loaded") expect((await page.locator(".flare-account-view").boundingBox())!.width).toBeCloseTo(expected - 2 * desktopGutter, 0);
  }
  for (const width of [gridBreakpoint - 1, gridBreakpoint]) {
    await page.evaluate(async width => (await import("/tests/fixtures/account-layout.ts")).mountAccountLayoutFixture(0, "loaded", width), width);
    const cards = page.locator("[data-wallet-card]");
    const first = (await cards.nth(0).boundingBox())!, second = (await cards.nth(1).boundingBox())!;
    if (width === gridBreakpoint) {
      expect(second.y).toBe(first.y);
      expect(second.x - first.x - first.width).toBe(vectors.metrics.cardGap);
    } else {
      expect(second.y - first.y - first.height).toBe(vectors.metrics.cardGap);
    }
  }
});

test("safe areas add to the normal header and page spacing", async ({ page, context }) => {
  await page.setViewportSize({ width: 390, height: 1200 });
  const session = await context.newCDPSession(page);
  await session.send("Emulation.setDeviceMetricsOverride", { mobile: true, width: 390, height: 1200, deviceScaleFactor: 1 });
  await page.goto("/embed/component-frame?name=RedPacketCard&viewport=mobile");
  await page.locator(".flare-red-packet").first().waitFor();
  await page.evaluate(async () => (await import("/tests/fixtures/account-layout.ts")).mountAccountLayoutFixture(0));
  await page.evaluate(() => {
    const meta = document.querySelector('meta[name="viewport"]') ?? document.head.appendChild(document.createElement("meta"));
    meta.setAttribute("name", "viewport");
    meta.setAttribute("content", "width=device-width, initial-scale=1, viewport-fit=cover");
  });
  await session.send("Emulation.setSafeAreaInsetsOverride", { insets: { top: 34, bottom: 34, left: 0, right: 0 } });
  await expect.poll(() => page.evaluate(() => ({
    top: getComputedStyle(document.querySelector(".flare-screen__header")!).paddingTop,
    bottom: getComputedStyle(document.querySelector(".flare-plugin-page__scroll")!).paddingBottom,
  }))).toEqual({ top: "38px", bottom: "54px" });
});
