import { expect, test } from "@playwright/test";
import vectors from "../../spec/message-surface-vectors.json" with { type: "json" };

function luminance(rgb: string): number {
  const [r, g, b] = rgb.match(/[\d.]+/g)!.slice(0, 3).map(Number);
  const channel = (value: number) => {
    const c = value / 255;
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  };
  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
}

function contrast(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

// Measure the painted ancestor as well as the bubble. A white preview behind a white
// incoming bubble would otherwise conceal the entire outline even with correct tokens.
const INCOMING = '.message-row[data-surface="bubble"]:not(.message-row--self) .message-bubble';
const OUTGOING = '.message-row[data-surface="bubble"].message-row--self .message-bubble';

for (const mode of ["light", "dark"] as const) {
  test(`the incoming bubble is drawn by its own surface in ${mode}`, async ({ page }) => {
    await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
    await page.goto("/resources/visual-regression");
    await page.locator('[data-vr-ready="true"]').waitFor();
    await page.evaluate((selected) => {
      document.documentElement.dataset.flareTheme = selected;
      document.documentElement.classList.toggle("dark", selected === "dark");
    }, mode);

    const dark = mode === "dark";
    const canvas = dark ? "rgb(23, 25, 31)" : "rgb(247, 248, 250)";
    const incoming = dark ? "rgb(32, 35, 43)" : "rgb(255, 255, 255)";
    const outgoing = dark ? "rgb(91, 33, 182)" : "rgb(109, 40, 217)";
    for (const selector of [INCOMING, OUTGOING]) {
      await expect(page.locator(`.canvas ${selector}`).first()).toBeVisible();
      await expect(page.locator(`.message-list ${selector}`).first()).toBeVisible();
      const painted = await page.locator(selector).evaluateAll(nodes => nodes.map(node => {
        const style = getComputedStyle(node);
        let surface = node.parentElement;
        while (surface && getComputedStyle(surface).backgroundColor === "rgba(0, 0, 0, 0)") surface = surface.parentElement;
        return {
          border: style.borderWidth, shadow: style.boxShadow, background: style.backgroundColor,
          canvas: surface && getComputedStyle(surface).backgroundColor,
          corners: style.borderRadius, tail: getComputedStyle(node, "::after").content,
        };
      }));
      for (const measured of painted) {
        if (selector === INCOMING) {
          expect(contrast(measured.background, measured.canvas!)).toBeGreaterThanOrEqual(vectors.palette.canvas.minIncomingContrast);
        }
        expect(measured).toEqual({
          border: "0px", shadow: "none", canvas, tail: "none",
          background: selector === INCOMING ? incoming : outgoing,
          corners: selector === INCOMING ? "4px 14px 14px" : "14px 4px 14px 14px",
        });
      }
    }
  });
}

/**
 * 把作者的底色拿走、或者用户明说要更强的对比时,轮廓得回到边上 —— 靠色差画的面在这两种
 * 模式下等于没画:forced-colors 会把 background 整片换成系统色,一列长方形分不出谁说的话。
 */
test("a contrast mode that strips or boosts colour gets the outline back", async ({ page }) => {
  await page.goto("/resources/visual-regression");
  const bubble = page.locator(INCOMING).first();
  await bubble.waitFor();
  const borderWidth = () => bubble.evaluate((node) => getComputedStyle(node).borderTopWidth);

  // 前提:常态下确实没有边,否则下面两条断言什么也证明不了。
  expect(await borderWidth()).toBe("0px");

  await page.emulateMedia({ forcedColors: "active" });
  expect(await borderWidth(), "forced colors restores an outline").not.toBe("0px");

  await page.emulateMedia({ forcedColors: "none", contrast: "more" });
  expect(await borderWidth(), "prefers-contrast: more restores an outline").toBe("1px");
});
