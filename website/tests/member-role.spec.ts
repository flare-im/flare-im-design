import { expect, test } from "@playwright/test";

test("the roster truncates a long name before its tag at enlarged text sizes", async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 780 });
  await page.goto("/embed/component-frame?name=GroupDetail&viewport=mobile");
  await page.locator(".flare-member-grid__head").click();
  const admin = page.locator(".flare-group-detail__members [data-contact-id=leo]");
  await expect(admin.getByRole("button")).toHaveAccessibleName(/Leo.*，管理员/);
  await page.addStyleTag({ content: "html { font-size: 200% !important; }" });
  const tag = admin.locator(".flare-tag__label");
  await expect(tag).toHaveCSS("font-size", "24px");
  const name = admin.locator(".flare-contact-item__name");
  await expect(name).toHaveCSS("text-overflow", "ellipsis");
  expect(await name.evaluate(el => el.scrollWidth > el.clientWidth)).toBe(true);
  expect(await tag.evaluate(el => el.scrollWidth <= el.clientWidth)).toBe(true);
  expect(await name.evaluate(el => Number.parseFloat(getComputedStyle(el).fontSize))).toBeGreaterThan(24);
});

test("consecutive group messages each show the sender name and role", async ({ page }) => {
  await page.goto("/embed/component-frame?name=MessageList&viewport=desktop");
  const messages = page.locator(".message-row");
  const first = messages.filter({ hasText: "新版设计稿已经上传啦。" });
  const second = messages.filter({ hasText: "重点看消息分组、头像对齐和移动端操作。" });
  for (const message of [first, second]) {
    await expect(message.locator(".message-meta__name")).toHaveText("Ivy Chen");
    await expect(message.locator(".message-meta .flare-tag__label")).toHaveText("群主");
  }
});
