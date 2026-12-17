import assert from 'node:assert/strict';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import vue from '@vitejs/plugin-vue';
import { chromium } from 'playwright';
import { createServer } from 'vite';

const [reference, shots, evidence, end = 'both'] = process.argv.slice(2);
assert(reference && shots && evidence && ['both', 'prototype', 'vue'].includes(end),
  'Usage: node tests/visual/vue/capture-message-samples.mjs <snapshot.html> <screenshots> <evidence> [both|prototype|vue]');
const root = fileURLToPath(new URL('../../../', import.meta.url));
const scenario = JSON.parse(await readFile(resolve(root, 'spec/scenarios/message-samples.json'), 'utf8'));
await Promise.all([mkdir(shots, { recursive: true }), mkdir(evidence, { recursive: true })]);
const referenceUrl = pathToFileURL(resolve(reference)).href;

const server = end === 'prototype' ? null : await createServer({
  root, configFile: false, plugins: [vue()], server: { host: '127.0.0.1', port: 0 },
});
await server?.listen();
const web = server?.resolvedUrls.local[0];
const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || undefined });
try {
  for (const [width, height] of [[375, 812], [1280, 800]]) {
    for (const theme of ['light', 'dark']) {
      const context = await browser.newContext({
        viewport: { width, height }, deviceScaleFactor: 1, locale: 'zh-CN', timezoneId: 'Asia/Shanghai',
        hasTouch: width === 375, colorScheme: theme,
      });
      try {
        const sizes = { width, height };
        const key = `${width}-${theme}`;
        const layoutFile = resolve(evidence, `layout-${key}.json`);
        const layout = end === 'vue'
          ? JSON.parse(await readFile(layoutFile, 'utf8'))
          : await prototype(context, sizes, theme, key);
        if (end !== 'vue') await writeFile(layoutFile, JSON.stringify(layout, null, 2));
        if (end !== 'prototype') await vueStage(context, theme, key, layout);
        console.log(`Captured ${end} ${key}`);
      } finally {
        await context.close();
      }
    }
  }
} finally {
  await browser.close();
  await server?.close();
}

async function prototype(context, { width }, theme, key) {
  const page = await context.newPage();
  await page.goto(`${referenceUrl}#messages-all`);
  const iframe = page.locator('#messageFrame');
  const frame = await (await iframe.elementHandle()).contentFrame();
  await frame.locator('#mixNav').waitFor();
  if (theme === 'dark') await page.locator('[data-a="dark"]').click();
  await frame.locator(theme === 'dark' ? 'body.dark' : 'body:not(.dark)').waitFor();
  await frame.evaluate(() => document.fonts.ready.then(() => true));
  const layout = {};
  const results = {};
  const frameBox = await iframe.boundingBox();
  const phone = width === 375;
  const sceneIds = await frame.locator('#cases option').evaluateAll(options => options.map(option => option.value));
  assert.deepEqual(new Set(sceneIds), new Set(scenario.cases.map(sample => sample.scene)));
  for (const sample of scenario.cases) {
    await frame.evaluate(({ scene, phone, theme }) => window.syncShell({ scene, phone, dark: theme === 'dark' }), {
      scene: sample.scene, phone, theme,
    });
    const box = await frame.locator('#log').boundingBox();
    layout[sample.id] = Object.fromEntries(Object.entries({ left: box.x, top: box.y, width: box.width, height: box.height })
      .map(([name, value]) => [name, Math.round(value)]));
    const ids = sample.rows.map(row => row.id);
    results[sample.id] = await frame.evaluate(measure, { ids, prototype: true, all: sample.scene === 'all', frameTop: frameBox.y });
    assert.equal(results[sample.id].rows.length, ids.length, sample.id);
    const range = await frame.evaluate(({ ids, all }) => {
      const log = document.querySelector('#log');
      const top = log.getBoundingClientRect().top;
      const offset = el => el.getBoundingClientRect().top - top + log.scrollTop;
      const ordinal = id => id.slice(id.lastIndexOf('-') + 1);
      const first = document.querySelector(`[data-block="${ordinal(ids[0])}"]`);
      const last = document.querySelector(`#log [data-index="${ordinal(ids.at(-1))}"]`);
      return [all ? offset(first) - 6 : 0, offset(last) + last.offsetHeight];
    }, { ids, all: sample.scene === 'all' });
    await capture(page, frame, '#log', sample.id, key, 'prototype', range);
  }
  await writeFile(resolve(evidence, `${key}-prototype.json`), JSON.stringify(results));
  await browserAudit(page, frame, true, key);
  await page.close();
  return layout;
}

async function vueStage(context, theme, key, layout) {
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.route('https://media.example.invalid/**', route => route.abort());
  await page.route('**/sample-voice.wav?*', route => {
    const seconds = Number(new URL(route.request().url()).searchParams.get('seconds'));
    return route.fulfill({ contentType: 'audio/wav', body: sampleTone(seconds) });
  });
  const results = {};
  await page.goto(`${web}tests/visual/vue/message-samples.html`, { waitUntil: 'commit' });
  await page.locator('main[data-case]').waitFor({ timeout: 60_000 });
  for (const sample of scenario.cases) {
    const query = new URLSearchParams({ case: sample.id, theme, ...layout[sample.id] });
    await page.evaluate(search => {
      history.replaceState(null, '', search);
      dispatchEvent(new PopStateEvent('popstate'));
    }, `?${query}`);
    await page.locator(`main[data-case="${sample.id}"]`).waitFor();
    const ids = sample.rows.filter(row => !row.unreadDivider).map(row => row.id);
    const entries = new Map();
    const measured = await capture(page, page, '.message-list-virtual', sample.id, key, 'vue', null, async () => {
      const failures = await page.evaluate(() => {
        const scroller = document.querySelector(".message-list-virtual");
        const pane = scroller.getBoundingClientRect();
        const failures = [];
        for (const row of scroller.querySelectorAll("[data-message-id]")) {
          const time = row.querySelector(".message-meta-row__text");
          const glyph = row.querySelector(".message-meta-row__ring-glyph, .message-meta-row .status-icon, .message-meta-row .status-badge");
          if (time && glyph) {
            const a = time.getBoundingClientRect();
            const b = glyph.getBoundingClientRect();
            if (Math.abs(a.top + a.height / 2 - b.top - b.height / 2) > 2 || b.left < a.right - 1) {
              failures.push(`${row.dataset.messageId}: receipt overlaps or leaves the timestamp line`);
            }
          }
          const link = row.querySelector(".im-link-card .fm-link")?.getBoundingClientRect();
          if (link && (link.left < pane.left - 1 || link.right > pane.right + 1)) {
            failures.push(`${row.dataset.messageId}: link card leaves its pane`);
          }
        }
        return failures;
      });
      assert.deepEqual(failures, [], sample.id);
      const state = await page.evaluate(measure, { ids, prototype: false });
      for (const row of state.rows) entries.set(row.id, row);
      return state;
    });
    assert.deepEqual(errors, [], sample.id);
    assert.deepEqual(new Set(entries.keys()), new Set(ids), sample.id);
    if (sample.id === 'all-chat') {
      assert.ok(entries.get('all-2').images.some(image => image.loaded),
        'The shared fixture photo must load in the chat timeline');
    }
    results[sample.id] = { ...measured, rows: ids.map(id => entries.get(id)) };
  }
  await writeFile(resolve(evidence, `${key}-vue.json`), JSON.stringify(results));
  await page.goto(`${web}tests/visual/vue/message-samples.html?case=all-chat&theme=${theme}`);
  await browserAudit(page, page, false, key);
  await page.close();
}

// The sample timeline uses a deterministic original tone with the declared duration.
function sampleTone(seconds) {
  assert(Number.isInteger(seconds) && seconds > 0 && seconds <= 60);
  const rate = 8000;
  const count = rate * seconds;
  const wav = Buffer.alloc(44 + count);
  wav.write('RIFF', 0);
  wav.writeUInt32LE(wav.length - 8, 4);
  wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(rate, 24);
  wav.writeUInt32LE(rate, 28);
  wav.writeUInt16LE(1, 32);
  wav.writeUInt16LE(8, 34);
  wav.write('data', 36);
  wav.writeUInt32LE(count, 40);
  for (let i = 0; i < count; i++) {
    wav[i + 44] = 128 + Math.round(20 * Math.sin(2 * Math.PI * 233 * i / rate));
  }
  return wav;
}

async function capture(page, surface, selector, id, key, engine, range, beforeShot) {
  const scroller = surface.locator(selector);
  // Settle fonts and virtual row measurements without changing the kit's motion settings.
  const scroll = async y => scroller.evaluate(async (el, { offset, browsing }) => {
    const frames = () => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)));
    await document.fonts.ready;
    await frames();
    for (let attempt = 0; attempt < 10; attempt++) {
      if (browsing) el.dispatchEvent(new WheelEvent('wheel', { deltaY: -1, bubbles: true }));
      const target = Math.max(0, Math.min(offset, el.scrollHeight - el.clientHeight));
      el.scrollTo({ top: target, behavior: 'instant' });
      await frames();
      await Promise.all([...el.querySelectorAll('img')].map(img => img.decode().catch(() => {})));
      await frames();
      // A measured image may change the virtual list's scroll anchor.
      if (Math.abs(el.scrollTop - target) <= 1) {
        return { top: el.scrollTop, viewport: el.clientHeight, end: el.scrollHeight };
      }
    }
    throw Error(`Cannot reach scroll offset ${offset}; last offset ${el.scrollTop}`);
  }, { offset: y, browsing: engine === 'vue' });
  let state = await scroll(range?.[0] ?? 0);
  let measured;
  for (let index = 0; index < 20; index++) {
    const current = await beforeShot?.();
    measured ??= current;
    const suffix = index === 0 ? '' : `-${String(index + 1).padStart(2, '0')}`;
    await page.screenshot({ path: resolve(shots, `${id}${suffix}-${key}-${engine}.png`), animations: 'disabled' });
    const actual = await scroller.evaluate(el => el.scrollTop);
    if (Math.abs(actual - state.top) > 1) {
      const expected = state.top;
      state = await scroll(expected);
      await page.screenshot({ path: resolve(shots, `${id}${suffix}-${key}-${engine}.png`), animations: 'disabled' });
      assert.ok(Math.abs(await scroller.evaluate(el => el.scrollTop) - state.top) <= 1,
        `${id} ${key} ${engine} did not stay at scroll offset ${expected}`);
    }
    if (state.top + state.viewport >= Math.min(range?.[1] ?? Infinity, state.end) - 2) return measured;
    const next = await scroll(state.top + Math.floor(state.viewport * 0.8));
    if (next.top <= state.top) return measured;
    state = next;
  }
  throw Error(`Screenshot limit exceeded for ${id} ${key} ${engine}`);
}

function measure({ ids, prototype, all, frameTop = 0 }) {
  const canvas = document.querySelector(prototype ? '#log' : '.message-list-virtual');
  const b = canvas.getBoundingClientRect();
  const single = selector => canvas.querySelector(selector);
  const style = (el, pseudo) => {
    const css = getComputedStyle(el, pseudo);
    const rect = el.getBoundingClientRect();
    const round = value => +value.toFixed(2);
    return {
      cls: el.getAttribute('class') || el.localName,
      box: [round(rect.x - b.x), round(rect.y - b.y + canvas.scrollTop), round(rect.width), round(rect.height)],
      color: css.color, bg: css.backgroundColor, font: css.fontSize, weight: css.fontWeight, lh: css.lineHeight,
      radius: [css.borderTopLeftRadius, css.borderTopRightRadius, css.borderBottomRightRadius, css.borderBottomLeftRadius],
      margin: css.margin, pad: css.padding, gap: css.gap, max: css.maxWidth,
      border: `${css.borderTopWidth} ${css.borderTopColor}`, dimensions: [css.width, css.height], shadow: css.boxShadow,
      text: el.getAttribute('aria-label') || (el.children.length === 0 ? el.textContent.trim().slice(0, 160) : ''),
      overflow: [el.scrollWidth - el.clientWidth, el.scrollHeight - el.clientHeight],
    };
  };
  const selectors = prototype
    ? '.payload,.ux-author,.ux-unit,.ux-main,.ux-content,.ux-meta,.ux-small,.ux-plain,.ux-doc-card,.safe-card,.sampleBlock,.sampleFallback,.ux-audio,.ux-album,.ux-visual,.ux-caption,.tag,.ux-read,.ux-label,.bubble,.card,.ux-photo,.ux-voice,.ux-sound,.vf-doc,.cr-card,.rp-card,.system,.sampleMissing,.safe-transfer,[role=button],button,time,h2,h3,p,small,pre'
    : '.message-layout,.message-bubble,.message-bubble-body,.message-bubble-host,.message-meta,.message-meta__name,.message-time,.message-status,.message-meta-row,.im-image,.fm-img,.im-media-caption,.im-video,.im-file,.im-audio,.im-placeholder,.im-contact-card,.message-recalled-hint,.im-rich-message-card,.flare-message-card-shell,.flare-red-packet,.flare-call-record-card,.im-file-message,.im-audio,.im-rich-text,.im-image-group,.message-avatar,[role=button],button,time,h2,h3,p,small,pre';
  const rows = ids.flatMap(id => {
    const ordinal = id.slice(id.lastIndexOf('-') + 1);
    const e = single(prototype ? `[data-index="${ordinal}"]` : `[data-message-id="${id}"]`);
    return e ? [{
      id, row: style(e),
      images: [...e.querySelectorAll('img')].map(img => ({ alt: img.alt, loaded: img.naturalWidth > 0 })),
      content: [...e.querySelectorAll(selectors)].filter(node => {
        const css = getComputedStyle(node);
        return css.display !== 'none' && css.visibility !== 'hidden';
      }).map(node => style(node)),
    }] : [];
  });
  const ordinal = ids[0].slice(ids[0].lastIndexOf('-') + 1);
  let background = canvas;
  while (background.parentElement && getComputedStyle(background).backgroundColor === 'rgba(0, 0, 0, 0)') {
    background = background.parentElement;
  }
  const separator = single(prototype ? (all ? `[data-block="${ordinal}"]` : '.dateTitle') : '.message-date-pill,.flare-date-pill');
  return {
    canvas: { ...style(canvas), fill: getComputedStyle(background).backgroundColor }, frameTop, rows,
    separator: separator ? { ...style(separator), before: style(separator, '::before'), after: style(separator, '::after') } : null,
  };
}

async function browserAudit(page, surface, prototype, key) {
  const results = {};
  for (const mode of ['normal', 'large', 'narrow', 'reduce']) {
    if (mode === 'large') {
      if (prototype) await surface.locator('#heading [data-act="size"]').click();
      else {
        await page.evaluate(() => document.documentElement.style.fontSize = '200%');
      }
    }
    if (mode === 'narrow') await page.setViewportSize({ width: 320, height: 640 });
    if (mode === 'reduce') await page.emulateMedia({ reducedMotion: 'reduce' });
    results[mode] = await surface.evaluate(prototype => {
      const log = document.querySelector(prototype ? '#log' : '.message-list-virtual');
      return {
        width: log.clientWidth, scrollWidth: log.scrollWidth, docWidth: document.documentElement.clientWidth,
        docScrollWidth: document.documentElement.scrollWidth,
        text: [...log.querySelectorAll(prototype ? '.bubble,.ux-plain,.ux-unit' : '.message-bubble-body,.message-meta__name')].slice(0, 6)
          .map(el => ({ font: getComputedStyle(el).fontSize, width: el.clientWidth, scrollWidth: el.scrollWidth,
            height: el.clientHeight, scrollHeight: el.scrollHeight })),
        reducedMotion: matchMedia('(prefers-reduced-motion: reduce)').matches,
        controls: [...log.querySelectorAll('button,[role=button]')].map(el => ({
          name: el.getAttribute('aria-label') || el.textContent.trim(),
          box: [el.getBoundingClientRect().width, el.getBoundingClientRect().height],
          duration: getComputedStyle(el).transitionDuration,
        })).filter(x => x.box.every(Boolean)),
      };
    }, prototype);
  }
  await writeFile(resolve(evidence, `${key}-${prototype ? 'prototype' : 'vue'}-access.json`), JSON.stringify(results));
}
