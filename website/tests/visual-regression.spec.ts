import { expect, test } from "@playwright/test";
// A timeline that opens at its first message shows "没有更多消息了" for 2.4 s and then lets the first date
// separator show again (MessageList HISTORY_START_HINT_MS). Whether a capture fell inside that window
// depended on machine load, so the captures are of the settled timeline.
async function settleTimelines(page: import("@playwright/test").Page) {
  await page.clock.fastForward(3000);
  await expect(page.locator(".message-list-history-end")).toHaveCount(0);
}

async function ready(page: import("@playwright/test").Page) {
  await page.clock.install({ time: new Date("2025-01-15T06:32:00.000Z") });
  await page.goto("/resources/visual-regression");
  await page.locator('[data-vr-ready="true"]').waitFor();
  await page.evaluate(async () => { await document.fonts.ready; });
  await settleTimelines(page);
}

test("RC fixture light", async ({ page }) => {
  await ready(page);
  await expect(page.locator("#rc-visual-fixture")).toHaveScreenshot("rc-light.png");
});

test("RC fixture dark", async ({ page }) => {
  await page.emulateMedia({ colorScheme: "dark", reducedMotion: "reduce" });
  await ready(page);
  await page.evaluate(() => document.documentElement.classList.add("dark"));
  await expect(page.locator("#rc-visual-fixture")).toHaveScreenshot("rc-dark.png");
});

for (const mode of ["light", "dark"] as const) {
  test(`RC conversation fixture graphite ${mode}`, async ({ page }) => {
    await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
    await ready(page);
    await page.evaluate((selectedMode) => {
      document.documentElement.dataset.flareBrand = "graphite";
      document.documentElement.dataset.flareTheme = selectedMode;
      document.documentElement.classList.toggle("dark", selectedMode === "dark");
    }, mode);
    await expect(page.locator("#rc-visual-fixture")).toHaveScreenshot(`rc-graphite-${mode}.png`);
  });
}

test("RC fixture large text", async ({ page }) => {
  await ready(page);
  await page.locator("#rc-visual-fixture").evaluate((node) => {
    node.classList.add("is-large-text");
    node.style.width = "560px";
    node.style.zoom = "2";
  });
  await expect(page.locator("#rc-visual-fixture")).toHaveScreenshot("rc-large-text.png");
});

const brandThemes = ["violet", "ocean", "forest", "sunset", "rose", "graphite"] as const;

async function readyThemeShowcase(page: import("@playwright/test").Page, mode: "light" | "dark" = "light") {
  await page.clock.install({ time: new Date("2025-01-15T06:32:00.000Z") });
  await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
  await page.goto("/");
  const stage = page.locator(".showcase .window");
  await stage.waitFor();
  await expect(stage.locator(".message-avatar")).toHaveCount(4);
  await page.evaluate(async () => { await document.fonts.ready; });
  await settleTimelines(page);
  const canvas = stage.locator(".canvas");
  const layout = await canvas.evaluate(node => {
    const gaps = Array.from(node.querySelectorAll(".message-bubble--inline-meta"), bubble => {
      const text = bubble.querySelector(".fm-text p")!.getBoundingClientRect();
      const time = bubble.querySelector(".message-meta-row")!.getBoundingClientRect();
      return time.left - text.right;
    });
    const top = node.querySelector(".flare-date-pill")!.getBoundingClientRect().top;
    return { gaps, inset: top - node.getBoundingClientRect().top };
  });
  expect(layout.inset).toBeGreaterThanOrEqual(0);
  expect(layout.gaps).toEqual([12, 12, 12]);
  return stage;
}

test("six light themes switch the complete message semantic chain", async ({ page }) => {
  const stage = await readyThemeShowcase(page);
  const values: Record<string, string[]> = {};

  for (const theme of brandThemes) {
    await page.getByRole("button", { name: new RegExp(`^${theme}$`, "i") }).click();
    await expect(stage).toHaveAttribute("data-flare-brand", theme);
    values[theme] = await stage.evaluate((node) => {
      const style = getComputedStyle(node);
      return [
        "--flare-color-primary",
        "--flare-color-bg-selected",
        "--flare-color-focus-ring",
        "--flare-color-message-outgoing-background",
        "--flare-color-message-status-read",
        "--flare-color-message-reaction-selected",
      ].map((name) => style.getPropertyValue(name).trim());
    });
    expect(values[theme].every(Boolean)).toBe(true);
    await expect(stage).toHaveScreenshot(`theme-${theme}-light.png`);
  }

  for (let index = 0; index < values.violet.length; index += 1) {
    expect(new Set(brandThemes.map((theme) => values[theme][index])).size).toBe(brandThemes.length);
  }
});

for (const theme of ["violet", "ocean", "graphite"] as const) {
  test(`${theme} dark theme preserves the branded message chain`, async ({ page }) => {
    const stage = await readyThemeShowcase(page, "dark");
    await page.getByRole("button", { name: new RegExp(`^${theme}$`, "i") }).click();
    await expect(stage).toHaveAttribute("data-flare-brand", theme);
    await expect(stage).toHaveAttribute("data-flare-theme", "dark");
    await expect(stage).toHaveScreenshot(`theme-${theme}-dark.png`);
  });
}

async function readyComposerSurface(
  page: import("@playwright/test").Page,
  mode: "light" | "dark" = "light",
) {
  await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
  await page.goto("/resources/composer-surface-regression");
  const fixture = page.locator("#composer-surface-regression");
  await fixture.waitFor();
  await page.evaluate((selectedMode) => {
    document.documentElement.dataset.flareTheme = selectedMode;
    document.documentElement.classList.toggle("dark", selectedMode === "dark");
  }, mode);
  await page.evaluate(async () => { await document.fonts.ready; });
  return fixture;
}

for (const mode of ["light", "dark"] as const) {
  test(`timeline keeps one edge gutter at every viewport in ${mode}`, async ({ page }, testInfo) => {
    await page.emulateMedia({ colorScheme: mode, reducedMotion: "reduce" });
    await page.goto("/resources/visual-regression");
    const workspace = page.locator(".fixture-workspace .workspace-demo");
    await expect(workspace.locator(".message-row--self")).toBeVisible();
    await page.evaluate(selectedMode => {
      document.documentElement.dataset.flareTheme = selectedMode;
      document.documentElement.classList.toggle("dark", selectedMode === "dark");
    }, mode);

    for (const width of [390, 768, 1024, 1440, 1920]) {
      await page.setViewportSize({ width, height: 900 });
      // The gutter is owned by the timeline's own box now (`@container flare-timeline`), so it
      // moves only once that box has been laid out at its new width. Two waits, both on the thing
      // that is actually being read: the page agrees it has the viewport we asked for (on
      // 2026-09-13, under load, this read the wrong band at a viewport already past 900), and the
      // timeline agrees it has the width we gave it — without the second, every reading in this
      // loop lagged one iteration behind, because a container query re-evaluates after layout.
      await expect.poll(() => page.evaluate(() => window.innerWidth)).toBe(width);
      await workspace.evaluate((node, size) => { node.style.width = `${size - 32}px`; }, width);
      await expect.poll(() => workspace.locator(".message-list").evaluate(list =>
        Math.abs(list.getBoundingClientRect().width - (list.parentElement as HTMLElement).clientWidth),
      )).toBeLessThan(1);
      // Rows fill the whole pane, including wide desktops. Only the bubbles have a reading-width cap;
      // centring a capped timeline would leave both incoming and outgoing messages far from its edges.
      await expect.poll(() => workspace.locator(".message-list").evaluate(list =>
        Math.round(list.getBoundingClientRect().width),
      )).toBe(width - 32);
      await expect.poll(() => workspace.locator(".message-list").evaluate(list => {
        const content = list.querySelector(".message-list-content")!.getBoundingClientRect();
        return Math.abs(content.width - list.clientWidth);
      })).toBeLessThan(1);
      // And finally the reading itself: under load the box can be the right size a frame before the
      // container query that keys off it has been re-evaluated, so this waits on what it asserts.
      const paneWidth = width - 32;
      const expectedGutter = paneWidth >= 900 ? 16 : paneWidth >= 600 ? 10 : 11;
      await expect.poll(() => workspace.locator(".message-list").evaluate(list =>
        parseFloat(getComputedStyle(list.querySelector(".message-list-content")!).paddingLeft),
      )).toBe(expectedGutter);
      const geometry = await workspace.locator(".message-list").evaluate(list => {
        const rect = list.getBoundingClientRect();
        const start = rect.left + list.clientLeft;
        const end = start + list.clientWidth;
        const content = list.querySelector(".message-list-content")!;
        const incoming = list.querySelector(".message-row:not(.message-row--self) .message-avatar")!.getBoundingClientRect();
        const outgoing = list.querySelector(".message-row--self .message-avatar--trailing")!.getBoundingClientRect();
        return {
          gutter: parseFloat(getComputedStyle(content).paddingLeft),
          avatarWidths: [incoming.width, outgoing.width],
          incomingGap: incoming.left - start,
          outgoingGap: end - outgoing.right,
          scrollPadding: getComputedStyle(list).paddingLeft,
          overflow: list.scrollWidth - list.clientWidth,
        };
      });
      expect(geometry.gutter).toBe(expectedGutter);
      expect(geometry.scrollPadding).toBe("0px");
      expect(geometry.avatarWidths).toEqual([35, 35]);
      // Both outer edges now belong to avatars. Narrow panes centre each in a 44px target.
      const inset = paneWidth < 900 ? (44 - 35) / 2 : 0;
      for (const gap of [geometry.incomingGap, geometry.outgoingGap]) {
        expect(gap).toBeCloseTo(expectedGutter + inset, 1);
      }
      expect(geometry.overflow).toBeLessThanOrEqual(1);
      await testInfo.attach(`timeline-${width}-${mode}`, { body: JSON.stringify(geometry), contentType: "application/json" });
    }
  });

  for (const width of [1280, 390]) {
    test(`compact heading symbols preserve formatting at ${width} in ${mode}`, async ({ page }, testInfo) => {
      await page.setViewportSize({ width, height: 900 });
      const fixture = await readyComposerSurface(page, mode);
      const target = fixture.locator('[data-composer-state="default"]');
      await target.getByRole("button", { name: /^(富文本|Rich text)$/ }).click();
      // 文本样式是 kit 的菜单(手机底部面板 / 桌面锚定菜单),不再是浏览器画的 <select>。
      const heading = target.locator(".composer-heading-select");
      const editor = target.locator('[contenteditable="true"]');
      const pick = async (name: string) => {
        await heading.click();
        await page.getByRole("menuitemcheckbox", { name }).click();
      };
      await heading.click();
      await expect(page.getByRole("menuitemcheckbox")).toHaveText(["正文", "标题 1", "标题 2", "标题 3", "标题 4", "标题 5", "标题 6"]);
      await page.keyboard.press("Escape");
      const initial = (await heading.boundingBox())!;
      await editor.fill("Heading selection");
      for (const level of [1, 2, 3, 4, 5, 6]) {
        await editor.press("ControlOrMeta+A");
        await pick(`标题 ${level}`);
        await expect(editor.locator(`[data-heading-level="${level}"]`)).toHaveText("Heading selection");
        await expect(heading).toHaveAttribute("title", `标题 ${level}`);
        await expect(heading.locator(".composer-heading-select__value")).toHaveText(`H${level}`);
        expect((await heading.boundingBox())!.width).toBe(initial.width);
      }
      await target.screenshot({ path: testInfo.outputPath(`heading-${width}-${mode}.png`), animations: "disabled" });
      await editor.press("ControlOrMeta+A");
      await pick("正文");
      await expect(editor.locator("[data-heading-level]")).toHaveCount(0);
      await expect(editor).toHaveText("Heading selection");
      await expect(heading).toHaveAttribute("title", "正文");
      expect((await heading.boundingBox())!.width).toBe(initial.width);
    });
  }
}

// Only the bar's top edge indicates focus. The editor stays flat and the layout stays still.
test("composer focus strengthens the top hairline without moving the field", async ({ page }) => {
  const fixture = await readyComposerSurface(page);
  const focused = fixture.locator('[data-composer-state="focused"]');
  const surface = focused.locator('[data-flare-surface-owner="composer"]');
  const read = () => surface.evaluate((field) => {
    const style = getComputedStyle(field);
    const root = field.closest(".composer")!;
    const bar = getComputedStyle(root);
    const input = getComputedStyle(field.querySelector(".composer-input-row")!);
    const toolbar = getComputedStyle(field.querySelector(".composer-toolbar")!);
    const pseudo = getComputedStyle(field.querySelector(".composer-input-row")!, "::before");
    return {
      barBorders: [bar.borderTopWidth, bar.borderRightWidth, bar.borderBottomWidth, bar.borderLeftWidth],
      bounds: root.getBoundingClientRect().toJSON(),
      barRadius: bar.borderTopLeftRadius,
      barBackground: bar.backgroundColor,
      fieldBorders: [style.borderTopWidth, style.borderRightWidth, style.borderBottomWidth, style.borderLeftWidth],
      fieldRadius: style.borderRadius,
      fieldBackground: style.backgroundColor,
      fieldShadow: style.boxShadow,
      inputBackground: input.backgroundColor,
      inputBorder: input.borderStyle,
      toolbarBackground: toolbar.backgroundColor,
      toolbarBorder: toolbar.borderStyle,
      partialFocusContent: pseudo.content,
    };
  });
  await fixture.locator('[data-composer-state="default"] textarea').focus();
  await surface.evaluate(node => Promise.all(node.getAnimations().map(animation => animation.finished)));
  const unfocused = await read();
  const bar = focused.locator(".composer");
  await expect(bar).toHaveCSS("border-top-color", "rgb(232, 233, 237)");
  await focused.locator("textarea").click();
  await expect(focused.locator("textarea")).toBeFocused();
  await expect(bar).toHaveCSS("border-top-color", "rgb(201, 205, 215)");
  await surface.evaluate(node => Promise.all(node.getAnimations().map(animation => animation.finished)));
  const geometry = await read();

  expect(geometry.barBorders).toEqual(["1px", "0px", "0px", "0px"]);
  expect(geometry.barRadius).toBe("0px");
  expect(geometry.barBackground).not.toBe("rgba(0, 0, 0, 0)");
  expect(geometry.fieldBorders).toEqual(["0px", "0px", "0px", "0px"]);
  expect(geometry.fieldRadius).toBe("0px");
  expect(geometry.fieldBackground).toBe("rgba(0, 0, 0, 0)");
  expect(geometry.fieldShadow).toBe("none");
  expect(geometry.inputBackground).toBe("rgba(0, 0, 0, 0)");
  expect(geometry.inputBorder).toBe("none");
  expect(geometry.toolbarBackground).toBe("rgba(0, 0, 0, 0)");
  expect(geometry.toolbarBorder).toBe("none");
  expect(["none", "normal"]).toContain(geometry.partialFocusContent);
  expect(geometry).toEqual(unfocused);
  await page.keyboard.press("Shift+Tab");
  await page.keyboard.press("Tab");
  await expect(focused.locator("textarea")).toBeFocused();
  await expect(bar).toHaveClass(/composer--focus-keyboard/);
  const line = await bar.evaluate(node => {
    const style = getComputedStyle(node, "::before");
    return [style.height, style.backgroundColor, style.left, style.right];
  });
  expect(line).toEqual(["2px", "rgb(109, 40, 217)", "0px", "0px"]);
  expect(await read()).toEqual(unfocused);
});

for (const mode of ["light", "dark"] as const) {
  for (const width of [1280, 390]) {
    test(`expanded composer has no toolbar divider at ${width} in ${mode}`, async ({ page }) => {
      await page.setViewportSize({ width, height: 900 });
      const fixture = await readyComposerSurface(page, mode);
      const target = fixture.locator('[data-composer-state="default"]');
      await target.getByRole("button", { name: /^(展开输入|Expand input)$/ }).click();
      await expect(target.locator(".composer--input-expanded")).toBeVisible();
      const surface = target.locator('[data-flare-surface-owner="composer"]');
      await target.locator("textarea").focus();
      const integrity = await surface.evaluate(node => {
        const style = getComputedStyle(node);
        const toolbar = node.querySelector(".composer-toolbar")!;
        const divider = getComputedStyle(toolbar, "::before");
        const rect = node.getBoundingClientRect();
        const actions = toolbar.getBoundingClientRect();
        return {
          dividerHidden: divider.display === "none" || ["none", "normal"].includes(divider.content),
          shadow: style.boxShadow,
          actionsInside: actions.left >= rect.left && actions.right <= rect.right + 1 && actions.bottom <= rect.bottom + 1,
        };
      });
      expect(integrity.dividerHidden).toBe(true);
      expect(integrity.shadow).toBe("none");
      expect(integrity.actionsInside).toBe(true);
      await expect(target).toHaveScreenshot(`composer-expanded-${width}-${mode}.png`);
      await target.getByRole("button", { name: /^(收起输入|Collapse input)$/ }).click();
      await expect(target.locator(".composer--input-expanded")).toHaveCount(0);
    });
  }
}

test("conversation header never oscillates around its compact breakpoint", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await page.goto("/resources/visual-regression");
  const workspace = page.locator(".fixture-workspace .workspace-demo");
  await workspace.waitFor();
  for (const width of [586, 559, 560, 576, 591, 600]) {
    await workspace.evaluate((node, width) => { (node as HTMLElement).style.width = `${width}px`; }, width);
    const frames = await workspace.evaluate(async node => {
      const rows: Array<{ compact: boolean; height: number }> = [];
      for (let index = 0; index < 45; index += 1) {
        await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
        const header = node.querySelector(".flare-conversation-header")!;
        rows.push({ compact: header.classList.contains("flare-conversation-header--compact"), height: header.getBoundingClientRect().height });
      }
      return rows.slice(15);
    });
    expect(new Set(frames.map(frame => frame.compact)).size, `${width}px compact mode`).toBe(1);
    expect(new Set(frames.map(frame => frame.height)).size, `${width}px header height`).toBe(1);
    expect(frames.at(-1)!.compact).toBe(width < 560);
  }
});

test("message hover and toolbar focus never move existing bubbles", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await ready(page);
  const workspace = page.locator(".fixture-workspace");
  await workspace.scrollIntoViewIfNeeded();
  await expect(workspace.locator(".message-bubble")).toHaveCount(3);
  for (const bubble of await workspace.locator(".message-bubble").all()) {
    await page.mouse.move(0, 0);
    // Hover scrolls a partially clipped bubble into view. Measure after that scroll.
    await bubble.scrollIntoViewIfNeeded();
    const bounds = (await bubble.boundingBox())!;
    await bubble.hover();
    const samples = await bubble.evaluate(async node => {
      const rows: number[][] = [];
      for (let index = 0; index < 45; index += 1) {
        await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
        const rect = node.getBoundingClientRect();
        rows.push([rect.x, rect.y, rect.width, rect.height]);
      }
      return rows;
    });
    const baseline = [bounds.x, bounds.y, bounds.width, bounds.height];
    for (const row of samples) {
      row.forEach((value, column) => expect(Math.abs(value - baseline[column]), `hover geometry ${column}`).toBeLessThan(0.1));
    }
    const action = bubble.locator("xpath=ancestor::*[contains(@class, 'message-bubble-host')][1]").getByRole("toolbar").getByRole("button").first();
    await action.focus();
    await expect(action).toBeFocused();
    const focused = (await bubble.boundingBox())!;
    expect(focused.y).toBeCloseTo(bounds.y, 1);
  }
});

test("composed workspace stays still while resizing and reading a long timeline", async ({ page }, testInfo) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await page.goto("/resources/visual-regression");
  const workspace = page.locator(".fixture-workspace");
  await workspace.scrollIntoViewIfNeeded();
  const list = workspace.locator(".message-list");
  const composer = workspace.locator(".composer-studio");
  for (let index = 0; index < 5; index += 1) {
    await workspace.locator("textarea").fill(`Layout ${index}: ${"Long conversations should stay still while composing. ".repeat(12)}`);
    // No explicit newline here. The measured width alone must move the keys below the editor.
    await expect(composer).toHaveClass(/composer--multiline/);
    expect(await composer.evaluate(node => node.scrollWidth - node.clientWidth)).toBeLessThanOrEqual(1);
    await workspace.getByRole("button", { name: /^(发送|Send)$/ }).click();
    await expect(workspace.locator("textarea")).toHaveValue("");
    await expect(composer).not.toHaveClass(/composer--multiline/);
  }
  const longDraft = Array.from({ length: 14 }, (_, index) => `Draft line ${index + 1}`).join("\n");
  for (const [name, draft] of [["multiline", longDraft], ["compact", ""]]) {
    await workspace.locator("textarea").fill(draft);
    const samples = await workspace.evaluate(async node => {
      const rows: number[][] = [];
      for (let index = 0; index < 120; index += 1) {
        await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
        const composer = node.querySelector(".composer-studio")!.getBoundingClientRect();
        const list = node.querySelector(".message-list")!;
        const last = node.querySelector(".message-row:last-of-type .message-bubble")!.getBoundingClientRect();
        rows.push([composer.y, composer.height, list.clientHeight, list.scrollTop, list.scrollHeight, last.y]);
      }
      return rows;
    });
    await testInfo.attach(`workspace-${name}`, { body: JSON.stringify(samples), contentType: "application/json" });
    const settled = samples.slice(60);
    settled[0].forEach((_, column) => {
      const values = settled.map(row => row[column]);
      expect(Math.max(...values) - Math.min(...values), `layout column ${column}`).toBeLessThan(0.1);
    });
    expect(await list.evaluate(node => node.scrollHeight - node.clientHeight - node.scrollTop)).toBeLessThan(2);
  }
  await list.hover();
  await page.mouse.wheel(0, -360);
  await expect.poll(() => list.evaluate(node => node.scrollHeight - node.clientHeight - node.scrollTop)).toBeGreaterThan(300);
  const beforeExpand = await list.evaluate(node => node.scrollTop);
  await workspace.locator("textarea").fill(longDraft);
  await expect(workspace.locator(".composer-field--multiline")).toBeVisible();
  await expect.poll(() => list.evaluate(node => node.scrollTop)).toBeCloseTo(beforeExpand, 1);
});

for (const deviceScaleFactor of [1, 1.25, 1.5, 2] as const) {
  test(`composer stays pixel-stable at DPR ${deviceScaleFactor} and supported zoom levels`, async ({ browser }) => {
    const context = await browser.newContext({
      deviceScaleFactor,
      viewport: { width: 1280, height: 900 },
    });
    const page = await context.newPage();
    const fixture = await readyComposerSurface(page);
    const target = fixture.locator('[data-composer-state="multiline"]');
    const surface = target.locator('[data-flare-surface-owner="composer"]');

    for (const zoom of [0.9, 1, 1.1, 1.25]) {
      await target.evaluate((node, nextZoom) => {
        (node as HTMLElement).style.zoom = String(nextZoom);
      }, zoom);

      // The one edge of the input area is the bar's top hairline; it has to survive every scale as a
      // single device line, and the field inside the bar stays borderless.
      const integrity = await surface.evaluate((node) => {
        const style = getComputedStyle(node);
        const bar = getComputedStyle(node.closest(".composer")!);
        const bounds = node.getBoundingClientRect();
        const toolbarBounds = node.querySelector(".composer-toolbar")!.getBoundingClientRect();
        return {
          hairline: Number.parseFloat(bar.borderTopWidth),
          barSides: [bar.borderRightWidth, bar.borderBottomWidth, bar.borderLeftWidth].map(Number.parseFloat),
          fieldBorders: [style.borderTopWidth, style.borderRightWidth, style.borderBottomWidth, style.borderLeftWidth]
            .map(Number.parseFloat),
          radius: style.borderRadius,
          toolbarInside:
            toolbarBounds.left >= bounds.left &&
            toolbarBounds.right <= bounds.right + 0.5 &&
            toolbarBounds.bottom <= bounds.bottom + 0.5,
          noHorizontalOverflow: node.scrollWidth <= node.clientWidth + 1,
        };
      });

      expect(integrity.hairline).toBeGreaterThanOrEqual(0.75);
      expect(integrity.hairline).toBeLessThanOrEqual(1.2);
      expect(integrity.barSides).toEqual([0, 0, 0]);
      expect(integrity.fieldBorders).toEqual([0, 0, 0, 0]);
      expect(integrity.radius).toBe("0px");
      expect(integrity.toolbarInside).toBe(true);
      expect(integrity.noHorizontalOverflow).toBe(true);
    }

    await context.close();
  });
}

for (const state of ["default", "focused", "multiline", "reply", "upload", "disabled", "readonly"] as const) {
  test(`composer ${state} desktop light surface`, async ({ page }) => {
    const fixture = await readyComposerSurface(page);
    const target = fixture.locator(`[data-composer-state="${state}"]`);
    if (state === "focused") await target.locator("textarea").focus();
    await expect(target).toHaveScreenshot(`composer-${state}-desktop-light.png`);
  });
}

test("composer desktop dark surface", async ({ page }) => {
  const fixture = await readyComposerSurface(page, "dark");
  await expect(fixture.locator('[data-composer-state="default"]')).toHaveScreenshot("composer-default-desktop-dark.png");
});

for (const mode of ["light", "dark"] as const) {
  test(`composer H5 ${mode} surface`, async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const fixture = await readyComposerSurface(page, mode);
    await expect(fixture.locator('[data-composer-state="default"]')).toHaveScreenshot(`composer-default-h5-${mode}.png`);
  });
}
