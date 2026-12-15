import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { after, test } from "node:test";

const { chromium } = createRequire(process.argv[2])("@playwright/test");
const browser = await chromium.launch({ args: ["--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream"] });
after(() => browser.close());

async function hold(t, { width, height = 800, mouse = false, reduced = false, offline = false }) {
  const context = await browser.newContext({ permissions: ["microphone"], hasTouch: !mouse, viewport: { width, height: 800 } });
  t.after(() => context.close());
  const page = await context.newPage();
  const cdp = await context.newCDPSession(page);
  if (reduced) await cdp.send("Emulation.setEmulatedMedia", {
    features: ["prefers-reduced-transparency", "prefers-reduced-motion"].map(name => ({ name, value: "reduce" })),
  });
  await page.goto("http://127.0.0.1:5173/embed/composer-frame");
  if (offline) await page.locator(".chat-frame__controls select").selectOption("offline");
  // A short pane in a tall window must follow its own height.
  await page.locator(".chat-frame").evaluate((pane, h) => { pane.style.height = h + "px"; }, height);
  const key = page.locator(".composer-toolbar__voice");
  await key.click({ trial: true });
  const mic = await key.boundingBox();
  const x = mic.x + mic.width / 2, y = mic.y + mic.height / 2;
  const touch = (type, dy = 0) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: [{ x, y: y - dy }] });
  if (mouse) {
    await page.mouse.move(x, y);
    await page.mouse.down();
  } else await touch("touchStart");
  await page.locator(".voice-orb").waitFor({ timeout: 4000 });
  const cue = page.locator(".voice-cue");
  if (reduced) assert.equal(await cue.evaluate(n => n.getAnimations({ subtree: true }).length), 0);
  else await cue.evaluate(node => Promise.all(node.getAnimations({ subtree: true }).map(animation => animation.finished)));
  const cancel = async () => {
    if (mouse) await page.mouse.move(x, y - 49);
    else await touch("touchMove", 81);
    await page.locator(".voice-cue.is-cancel").waitFor({ timeout: 2000 });
  };
  return { page, cue, mic, cancel };
}

const center = box => box.x + box.width / 2;
const near = (actual, expected) => assert.ok(Math.abs(actual - expected) <= 1, `${actual} ≠ ${expected} ± 1`);

async function line(cue, middle, text, size) {
  const result = cue.locator("strong"), move = cue.locator(".voice-instruction > span");
  const a = await result.boundingBox(), b = await move.boundingBox();
  near(a.y + a.height / 2, b.y + b.height / 2);
  near((a.x + b.x + b.width) / 2, middle);
  assert.equal(await result.evaluate(n => getComputedStyle(n).fontSize), size + "px");
  assert.equal(await move.evaluate(n => getComputedStyle(n).fontSize), size === 13 ? "13px" : "15px");
  assert.equal((await cue.locator(".voice-instruction").innerText()).replace(/\s/g, ""), text);
}

for (const width of [390, 1280]) test(`touch centres the cue and covers the composer at ${width}`, async t => {
  const { page, cue, cancel } = await hold(t, { width });
  const orb = cue.locator(".voice-orb"), grip = cue.locator(".voice-grip");
  const rect = await orb.boundingBox();
  near(center(rect), width / 2);
  near(await orb.evaluate(n => parseFloat(getComputedStyle(n, "::after").left)), rect.width / 2);
  assert.deepEqual([rect.width, rect.height], [246, 68]);
  assert.deepEqual(await cue.boundingBox(), await page.locator(".chat-frame").boundingBox());
  assert.equal(await cue.evaluate(n => getComputedStyle(n).backdropFilter), "blur(2px)");
  const floor = await cue.locator(".voice-floor").boundingBox();
  assert.deepEqual([floor.x, floor.width, floor.y + floor.height], [0, width, 800]);
  assert.ok(floor.y <= (await page.locator(".composer").boundingBox()).y);
  near(floor.y - rect.y - rect.height, 28);
  const circle = await grip.boundingBox();
  near(center(circle), width / 2);
  assert.deepEqual([circle.width, circle.height], [52, 52]);
  await line(cue, width / 2, "松开发送↑上滑取消", 17);
  const glyph = await grip.locator("svg").innerHTML();
  const tint = await grip.evaluate(n => getComputedStyle(n).backgroundColor);
  await cancel();
  assert.deepEqual(await orb.boundingBox(), rect);
  assert.notEqual(await grip.locator("svg").innerHTML(), glyph);
  assert.notEqual(await grip.evaluate(n => getComputedStyle(n).backgroundColor), tint);
  assert.equal(await orb.evaluate(n => getComputedStyle(n).backgroundColor), "rgb(198, 40, 40)");
  assert.equal(await grip.evaluate(n => getComputedStyle(n).color), "rgb(198, 40, 40)");
  await line(cue, width / 2, "松开取消↓滑回继续录音", 17);
});

test("320px pane uses a compact row without a grip", async t => {
  const { page, cue } = await hold(t, { width: 390, height: 320 });
  const orb = await cue.locator(".voice-orb").boundingBox();
  assert.equal(orb.height, 54);
  const floor = await cue.locator(".voice-floor").boundingBox();
  near(floor.y - orb.y - orb.height, 16);
  assert.equal(floor.y + floor.height, 320);
  assert.ok(floor.y <= (await page.locator(".composer").boundingBox()).y);
  assert.equal(await cue.locator(".voice-grip").isVisible(), false);
  await line(cue, 195, "松开发送↑上滑取消", 16);
});

test("the offline floor covers the extra status line", async t => {
  const { page, cue } = await hold(t, { width: 390, offline: true });
  await line(cue, 195, "松开保留↑上滑取消", 17);
  const floor = await cue.locator(".voice-floor").boundingBox();
  assert.ok(floor.y <= (await page.locator(".composer").boundingBox()).y);
});

test("reduced transparency and motion keep the full layout at 321px", async t => {
  const { cue } = await hold(t, { width: 390, height: 321, reduced: true });
  const surface = await cue.evaluate(n => {
    const { backgroundImage, backdropFilter, backgroundColor } = getComputedStyle(n);
    return [backgroundImage, backdropFilter, backgroundColor];
  });
  assert.deepEqual(surface, ["none", "none", "rgb(247, 248, 250)"]);
  assert.equal(await cue.locator(".voice-meter i").first().evaluate(n => getComputedStyle(n).transitionDuration), "0s");
  assert.equal(await cue.locator(".voice-grip").isVisible(), true);
  near(center(await cue.locator(".voice-orb").boundingBox()), 195);
});

test("mouse keeps both rows in a small bubble pointing at the key", async t => {
  const { page, cue, mic, cancel } = await hold(t, { width: 1280, mouse: true });
  const box = await cue.boundingBox();
  near(center(box), center(mic));
  near(box.x + await cue.evaluate(n => parseFloat(getComputedStyle(n, "::after").left)), center(mic));
  const key = page.locator(".composer-toolbar__voice");
  const padding = await key.evaluate(n => {
    const style = getComputedStyle(n);
    return { x: parseFloat(style.paddingLeft), y: parseFloat(style.paddingTop) };
  });
  assert.deepEqual([mic.width, mic.height], [44, 44]);
  assert.deepEqual([mic.width - padding.x * 2, mic.height - padding.y * 2], [34, 36]);
  near(mic.y + padding.y - box.y - box.height, 10);
  assert.equal(box.width, 226);
  near(box.height, 83);
  assert.equal(await cue.locator(".voice-floor, .voice-grip").count(), 0);
  await line(cue, center(box), "松开发送↑上移取消", 13);
  assert.notEqual(await key.evaluate(n => getComputedStyle(n).backgroundColor), "rgba(0, 0, 0, 0)");
  await cancel();
  assert.equal(await key.evaluate(n => getComputedStyle(n).color), "rgb(198, 40, 40)");
  await line(cue, center(box), "松开取消↓移回继续录音", 13);
});
