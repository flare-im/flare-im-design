import { expect, test } from "@playwright/test";

for (const insertBelowFailure of [true, false]) {
  const placement = insertBelowFailure ? "below" : "above";
  test(`older history ${placement} a failed local send stays reachable`, async ({ page }) => {
    await page.goto("/embed/component-frame?name=ChatWorkspace&viewport=desktop");
    await page.locator(".message-list .message-row").first().waitFor();
    const enableOlderHistory = await page.evaluateHandle(async insert => {
      const fixture = await import("/tests/fixtures/message-list-paging.ts");
      return fixture.mountMessageListPagingFixture(insert);
    }, insertBelowFailure);

    const scroller = page.locator(".message-list");
    const failed = page.locator('[data-message-id="failed-send"]');
    const offset = () => failed.evaluate(row =>
      row.getBoundingClientRect().top - row.closest(".message-list")!.getBoundingClientRect().top,
    );
    const earlier = page.getByRole("button", { name: "View earlier messages" });
    await expect.poll(() => scroller.evaluate(el => el.scrollHeight - el.clientHeight)).toBeGreaterThan(400);
    await expect.poll(() => scroller.evaluate(el => el.scrollHeight - el.clientHeight - el.scrollTop)).toBeLessThanOrEqual(1);
    await enableOlderHistory.evaluate(enable => enable());
    await expect(earlier).toBeVisible();
    // Scroll and click in the same frame so the automatic request near the top cannot beat the button.
    const before = await earlier.evaluate(button => {
      const scroller = document.querySelector<HTMLElement>(".message-list")!;
      scroller.dispatchEvent(new WheelEvent("wheel"));
      scroller.scrollTop = 0;
      const row = scroller.querySelector('[data-message-id="failed-send"]')!;
      const offset = row.getBoundingClientRect().top - scroller.getBoundingClientRect().top;
      (button as HTMLButtonElement).click();
      return offset;
    });

    const older = page.locator('[data-message-id="message-1"]');
    await expect(older).toHaveCount(1);
    await expect(failed).toHaveCount(1);
    await expect.poll(async () => Math.abs(await offset() - before)).toBeLessThanOrEqual(1);
    await scroller.hover();
    await page.mouse.wheel(0, -10_000);
    await expect.poll(() => scroller.evaluate(el => el.scrollTop)).toBe(0);
    const rows = scroller.locator(".message-row[data-message-id]");
    const ids = await rows.evaluateAll(elements => elements.map(row => row.getAttribute("data-message-id")));
    const expected = Array.from({ length: 30 }, (_, index) => `message-${index + 1}`);
    expected.splice(insertBelowFailure ? 0 : 10, 0, "failed-send");
    expect(ids).toEqual(expected);
    const firstRowGap = await rows.first().evaluate(row =>
      row.getBoundingClientRect().top - row.closest(".message-list")!.getBoundingClientRect().top,
    );
    expect(firstRowGap).toBeGreaterThanOrEqual(0);
    expect(firstRowGap).toBeLessThan(100);
  });
}
