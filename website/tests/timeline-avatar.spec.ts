import { expect, test, type Locator } from "@playwright/test";

// Group and direct messages have a sender avatar on every row, including consecutive messages.
// Measure from the leading edge for received messages and the trailing edge for sent messages.
async function expectAvatars(rows: Locator, group: boolean, compact: boolean) {
  await expect(rows).toHaveCount(3);
  const geometry = await rows.evaluateAll(nodes => nodes.map(row => {
    const avatar = row.querySelector(".message-avatar")!.getBoundingClientRect();
    const name = row.querySelector(".message-meta")?.getBoundingClientRect();
    const bubble = row.querySelector(".message-bubble")!.getBoundingClientRect();
    const self = row.classList.contains("message-row--self");
    return {
      self, withName: Boolean(name),
      size: [avatar.width, avatar.height],
      topGap: avatar.top - (name ?? bubble).top,
      sideGap: self ? avatar.left - bubble.right : bubble.left - avatar.right,
      shadow: getComputedStyle(row.querySelector(".message-avatar")!).boxShadow,
    };
  }));
  expect(geometry.some(row => row.self)).toBe(true);
  expect(geometry.some(row => !row.self)).toBe(true);
  // The 35px circle is centred in a 44px slot on a compact timeline, then a 6px gap.
  const inset = compact ? (44 - 35) / 2 : 0;
  for (const row of geometry) {
    expect(row.withName).toBe(group && !row.self);
    expect(row.size).toEqual([35, 35]);
    expect(row.shadow).toBe("none");
    expect(row.topGap).toBeCloseTo(inset, 1);
    expect(row.sideGap).toBeCloseTo(inset + (compact ? 6 : 11), 1);
  }
}

for (const width of [390, 1024]) {
  test(`group avatars align with the sender line or outgoing bubble at ${width}`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 });
    await page.goto(`/embed/component-frame?name=ChatWorkspace&viewport=${width < 600 ? "mobile" : "desktop"}`);
    const rows = page.locator(".message-list .message-row");
    const incoming = page.locator(".message-list .message-row:not(.message-row--self)");
    await expect(incoming.locator(".message-meta__name")).toHaveText(["Ivy Chen", "Ivy Chen"]);
    await expect(incoming.locator(".message-meta .flare-tag__label")).toHaveText(["群主", "群主"]);
    await expectAvatars(rows, true, width < 900);
  });
}

test("a direct chat's avatar sits flush with the bubble's top", async ({ page }) => {
  await page.setViewportSize({ width: 1024, height: 900 });
  await page.goto("/embed/component-frame?name=MessageBubble&viewport=desktop");
  await expectAvatars(page.locator('[aria-label="单聊"] .message-row'), false, false);
});
