import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { mkdtemp, readFile, rm, symlink, writeFile } from "node:fs/promises";
import { createServer as createHttpServer } from "node:http";
import { tmpdir } from "node:os";
import { dirname, extname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import vue from "@vitejs/plugin-vue";
import { chromium } from "playwright-core";
import { build as viteBuild } from "vite";

const scriptDir = dirname(fileURLToPath(import.meta.url));
const pkgRoot = resolve(scriptDir, "..");
const repoRoot = resolve(pkgRoot, "../..");

function resolveChromeExecutable() {
  const candidates = [
    process.env.FLARE_BROWSER_EXECUTABLE,
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
    "/usr/bin/chromium-browser",
  ].filter(Boolean);
  for (const candidate of candidates) {
    if (existsSync(candidate)) return candidate;
  }
  return undefined;
}

const harnessApp = `
<script setup lang="ts">
import { computed, nextTick, ref } from "vue";
import FlareUiProvider from "${pkgRoot}/src/design-system/provider/FlareUiProvider.vue";
import MessageList from "${pkgRoot}/src/components/messages/MessageList.vue";
import type { FlareMediaResolver } from "${pkgRoot}/src/shared/contracts/media";
import type { MessageLike } from "${pkgRoot}/src/shared/contracts/messageRow";

function svgDataUrl(width: number, height: number, fill: string, label: string): string {
  const svg = \`<svg xmlns="http://www.w3.org/2000/svg" width="\${width}" height="\${height}" viewBox="0 0 \${width} \${height}"><rect width="100%" height="100%" fill="\${fill}"/><text x="50%" y="50%" fill="#ffffff" font-size="32" text-anchor="middle">\${label}</text></svg>\`;
  return \`data:image/svg+xml;charset=utf-8,\${encodeURIComponent(svg)}\`;
}

const mediaMap = new Map<string, string>([
  ["long-1", svgDataUrl(1200, 4800, "#2f54eb", "LONG")],
  ["sq-1", svgDataUrl(800, 800, "#13c2c2", "1")],
  ["sq-2", svgDataUrl(800, 800, "#52c41a", "2")],
  ["sq-3", svgDataUrl(800, 800, "#fa8c16", "3")],
  ["sq-4", svgDataUrl(800, 800, "#eb2f96", "4")],
  ["sq-5", svgDataUrl(800, 800, "#722ed1", "5")],
  ["sq-6", svgDataUrl(800, 800, "#1890ff", "6")],
  ["sq-7", svgDataUrl(800, 800, "#faad14", "7")],
  ["sq-8", svgDataUrl(800, 800, "#2f54eb", "8")],
  ["sq-9", svgDataUrl(800, 800, "#f5222d", "9")],
]);

const mediaResolver: FlareMediaResolver = {
  async resolve(request) {
    const id = request.id || request.url || "sq-1";
    const url = id.startsWith("data:") ? id : (mediaMap.get(id) ?? mediaMap.get("sq-1")!);
    return { url };
  },
};

function makeImageItem(index: number) {
  const fileId = \`sq-\${(index % 9) + 1}\`;
  const dataUrl = mediaMap.get(fileId)!;
  return {
    source: { imageId: fileId, width: 800, height: 800, url: dataUrl },
    thumbnail: { imageId: fileId, width: 400, height: 400, url: dataUrl },
    description: \`pic-\${index + 1}\`,
  };
}

function makeMessage(id: string, minute: number, senderId: "me" | "peer", content: Record<string, unknown>): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: id,
    clientMsgId: \`client-\${id}\`,
    senderId,
    senderDisplayName: senderId === "me" ? "Me" : "Peer",
    conversationSeq: minute,
    createdAt,
    clientCreatedAt: createdAt,
    messageType: 1,
    content: content as MessageLike["content"],
    status: "read",
    isRecalled: false,
    isRead: true,
    timelineKey: \`server:\${id}\`,
    timelineSortTs: createdAt,
    attributes: {},
  };
}

function makeMessages(): MessageLike[] {
  const list: MessageLike[] = [];
  let seq = 1;
  list.push(makeMessage("txt-head", seq++, "peer", { contentType: "text", text: { text: "before" } }));
  for (const side of ["peer", "me"] as const) {
    list.push(makeMessage(\`single-\${side}\`, seq++, side, {
      contentType: "image",
      image: {
        source: { imageId: "long-1", width: 1200, height: 4800, url: mediaMap.get("long-1")! },
        thumbnail: { imageId: "long-1", width: 300, height: 1200, url: mediaMap.get("long-1")! },
        description: \`long-\${side}\`,
      },
    }));
    for (const count of [2, 3, 4, 9]) {
      list.push(makeMessage(\`album-\${count}-\${side}\`, seq++, side, {
        contentType: "image_group",
        image_group: {
          images: Array.from({ length: count }, (_, idx) => makeImageItem(idx)),
          description: "",
        },
      }));
    }
  }
  list.push(makeMessage("txt-tail", seq++, "me", { contentType: "text", text: { text: "after" } }));
  return list;
}

const listHeightPx = ref(167);
const composerExpanded = ref(false);
const effectiveListHeight = computed(() =>
  composerExpanded.value ? Math.max(80, listHeightPx.value - 40) : listHeightPx.value,
);
const messages = ref<MessageLike[]>(makeMessages());

(window as unknown as Record<string, unknown>).__flareHarness = {
  async setListHeight(px: number) {
    composerExpanded.value = false;
    listHeightPx.value = px;
    await nextTick();
  },
  async setComposerExpanded(expanded: boolean) {
    composerExpanded.value = expanded;
    await nextTick();
  },
};
</script>

<template>
  <FlareUiProvider theme-mode="light" locale="zh-CN" layout-mode="pc" :media-resolver="mediaResolver">
    <div class="harness-shell">
      <div class="harness-timeline" :style="{ height: \`\${effectiveListHeight}px\` }">
        <MessageList
          current-user-id="me"
          :has-older="false"
          :messages="messages"
        />
      </div>
      <div class="harness-composer">
        <textarea
          id="harness-composer-input"
          :rows="composerExpanded ? 4 : 1"
          placeholder="Reply..."
        />
      </div>
    </div>
  </FlareUiProvider>
</template>

<style>
html, body, #app {
  margin: 0;
  padding: 0;
  width: 100%;
  height: 100%;
  overflow: hidden;
  font-family: system-ui, -apple-system, sans-serif;
}
.harness-shell {
  display: flex;
  flex-direction: column;
  width: 100%;
  height: 100%;
}
.harness-timeline {
  position: relative;
  flex: 0 0 auto;
  width: 100%;
  overflow: hidden;
}
.harness-timeline > .message-list-root {
  height: 100%;
}
.harness-composer {
  flex: 0 0 auto;
  padding: 6px 12px;
  border-top: 1px solid #d9d9d9;
}
.harness-composer textarea {
  width: 100%;
  box-sizing: border-box;
}
</style>
`;

const harnessMain = `
import { createApp } from "vue";
import "${pkgRoot}/src/design-system/styles/index.css";
import App from "./App.vue";

createApp(App).mount("#app");
`;

const harnessHtml = `<!doctype html>
<html lang="zh-CN">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Flare Album Headroom Regression</title>
  </head>
  <body>
    <div id="app"></div>
    <script type="module" src="/main.ts"></script>
  </body>
</html>
`;

async function waitLayout(page) {
  await page.evaluate(
    () =>
      new Promise((resolveFrame) => {
        requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(resolveFrame, 80)));
      }),
  );
}

async function measureSnapshot(page) {
  return page.evaluate(() => {
    const list = document.querySelector(".message-list");
    if (!list) throw new Error(".message-list not found");
    const listRect = list.getBoundingClientRect();
    const listStyle = getComputedStyle(list);
    const root = document.querySelector(".message-list-root");
    const cssMaxH = root ? getComputedStyle(root).getPropertyValue("--flare-timeline-image-max-height").trim() : "";

    const rows = Array.from(document.querySelectorAll("[data-message-id]"));
    const items = [];
    for (const row of rows) {
      const id = row.getAttribute("data-message-id") || "";
      const album = row.querySelector(".fm-album");
      const grid = row.querySelector(".fm-album__grid");
      const singleImg = row.querySelector(".fm-img");
      if (album && grid) {
        const albumRect = album.getBoundingClientRect();
        const gridRect = grid.getBoundingClientRect();
        const albumStyle = getComputedStyle(album);
        const gridStyle = getComputedStyle(grid);
        const tiles = Array.from(grid.querySelectorAll(".fm-album__tile")).map((tile, idx) => {
          const r = tile.getBoundingClientRect();
          const s = getComputedStyle(tile);
          return {
            idx,
            w: Number(r.width.toFixed(3)),
            h: Number(r.height.toFixed(3)),
            minHeight: s.minHeight,
          };
        });
        items.push({
          id,
          kind: "album",
          self: album.classList.contains("is-self"),
          tileCount: tiles.length,
          albumW: Number(albumRect.width.toFixed(3)),
          albumH: Number(albumRect.height.toFixed(3)),
          gridW: Number(gridRect.width.toFixed(3)),
          gridH: Number(gridRect.height.toFixed(3)),
          albumVarWidth: albumStyle.getPropertyValue("--fm-album-width").trim(),
          rowGap: gridStyle.rowGap,
          columnGap: gridStyle.columnGap,
          gridPadding: `${gridStyle.paddingTop}/${gridStyle.paddingBottom}`,
          gridBorder: `${gridStyle.borderTopWidth}/${gridStyle.borderBottomWidth}`,
          headroomGrid: Number((listRect.height - gridRect.height).toFixed(3)),
          headroomAlbum: Number((listRect.height - albumRect.height).toFixed(3)),
          tiles,
        });
      } else if (singleImg) {
        const imgRect = singleImg.getBoundingClientRect();
        items.push({
          id,
          kind: "single",
          self: row.classList.contains("message-row--self") || row.classList.contains("is-self"),
          w: Number(imgRect.width.toFixed(3)),
          h: Number(imgRect.height.toFixed(3)),
          headroom: Number((listRect.height - imgRect.height).toFixed(3)),
        });
      }
    }

    return {
      viewport: { w: window.innerWidth, h: window.innerHeight, dpr: window.devicePixelRatio },
      list: {
        w: Number(listRect.width.toFixed(3)),
        h: Number(listRect.height.toFixed(3)),
        clientW: list.clientWidth,
        clientH: list.clientHeight,
        paddingTop: listStyle.paddingTop,
        paddingBottom: listStyle.paddingBottom,
        cssMaxH,
      },
      items,
    };
  });
}

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".svg": "image/svg+xml",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".woff2": "font/woff2",
};

const workDir = await mkdtemp(join(tmpdir(), "flare-album-headroom-"));
const outDir = join(workDir, "dist");
let httpServer;
let browser;

try {
  await symlink(resolve(repoRoot, "node_modules"), join(workDir, "node_modules"));
  await writeFile(join(workDir, "index.html"), harnessHtml, "utf8");
  await writeFile(join(workDir, "main.ts"), harnessMain, "utf8");
  await writeFile(join(workDir, "App.vue"), harnessApp, "utf8");

  await viteBuild({
    root: workDir,
    configFile: false,
    logLevel: "error",
    plugins: [vue()],
    resolve: {
      dedupe: ["vue"],
      alias: {
        "@flareim/design-tokens/tokens.css": resolve(repoRoot, "tokens/dist/tokens.css"),
        "@flareim/design-tokens/theme": resolve(repoRoot, "tokens/theme.js"),
        "@flareim/design-tokens": resolve(repoRoot, "tokens/dist/tokens.js"),
        "@flareim/design-vue": pkgRoot,
      },
    },
    build: {
      outDir,
      emptyOutDir: true,
      minify: false,
    },
  });

  httpServer = createHttpServer(async (req, res) => {
    try {
      const urlPath = (req.url || "/").split("?")[0];
      const rel = urlPath === "/" ? "index.html" : urlPath.replace(/^\/+/, "");
      const filePath = resolve(outDir, rel);
      if (!filePath.startsWith(outDir) || !existsSync(filePath)) {
        res.statusCode = 404;
        res.end("not found");
        return;
      }
      const body = await readFile(filePath);
      res.setHeader("content-type", MIME[extname(filePath)] || "application/octet-stream");
      res.end(body);
    } catch (err) {
      res.statusCode = 500;
      res.end(String(err));
    }
  });
  await new Promise((resolveListen) => httpServer.listen(0, "127.0.0.1", resolveListen));
  const address = httpServer.address();
  assert.ok(address && typeof address === "object", "http server failed to bind");
  const baseUrl = `http://127.0.0.1:${address.port}/`;

  const executablePath = resolveChromeExecutable();
  browser = await chromium.launch({
    ...(executablePath ? { executablePath } : {}),
    headless: true,
    args: ["--no-sandbox", "--disable-gpu"],
  });

  const context = await browser.newContext({
    viewport: { width: 844, height: 316 },
    deviceScaleFactor: 1,
  });
  const page = await context.newPage();
  const pageErrors = [];
  page.on("pageerror", (err) => pageErrors.push(err.message));

  await page.goto(baseUrl, { waitUntil: "networkidle" });
  await waitLayout(page);

  const failures = [];
  const report = { browser: browser.version(), scenarios: [] };

  // Scenario 1: Exact QA LI-02 viewport (844x316, .message-list = 167px) and short edge heights
  const shortHeights = [167, 166, 167.3, 168, 240];
  for (const h of shortHeights) {
    await page.evaluate((px) => window.__flareHarness.setListHeight(px), h);
    await waitLayout(page);
    const snap = await measureSnapshot(page);
    report.scenarios.push({ name: `short-list-${h}px`, snap });

    const maxAllowed = Math.max(48, Math.floor(snap.list.h - 72));
    const minRequiredHeadroom = 72;
    for (const item of snap.items) {
      if (item.kind === "album") {
        if (item.gridH > maxAllowed + 0.01) {
          failures.push(
            `[list=${snap.list.h}px] ${item.id} (${item.tileCount} imgs, self=${item.self}): gridH=${item.gridH}px > maxAllowed=${maxAllowed}px (headroom=${item.headroomGrid}px < ${minRequiredHeadroom}px, tiles=${JSON.stringify(item.tiles)})`,
          );
        }
        if (item.albumH > maxAllowed + 0.01) {
          failures.push(
            `[list=${snap.list.h}px] ${item.id}: albumH=${item.albumH}px > maxAllowed=${maxAllowed}px (headroom=${item.headroomAlbum}px)`,
          );
        }
      } else if (item.kind === "single") {
        if (item.h > maxAllowed + 0.01) {
          failures.push(
            `[list=${snap.list.h}px] ${item.id}: singleH=${item.h}px > maxAllowed=${maxAllowed}px`,
          );
        }
      }
    }
  }

  // Scenario 2: Interactive gallery open/close + focus return + scroll anchor at 167px
  await page.evaluate(() => window.__flareHarness.setListHeight(167));
  await waitLayout(page);
  const interactive = await (async () => {
    const tileBtn = page.locator('[data-message-id="album-3-me"] .fm-album__open').first();
    await tileBtn.scrollIntoViewIfNeeded();
    await waitLayout(page);
    const scrollBefore = await page.evaluate(() => document.querySelector(".message-list")?.scrollTop ?? -1);
    const gridBefore = await page.locator('[data-message-id="album-3-me"] .fm-album__grid').boundingBox();
    await tileBtn.click();
    await page.locator(".image-preview-modal__img").waitFor({ state: "visible", timeout: 5000 });
    const previewImgCount = await page.locator(".image-preview-modal__img").count();
    await page.keyboard.press("Escape");
    await page.locator(".image-preview-modal").waitFor({ state: "detached", timeout: 5000 });
    await waitLayout(page);
    const previewAfterClose = await page.locator(".image-preview-modal").count();
    const scrollAfter = await page.evaluate(() => document.querySelector(".message-list")?.scrollTop ?? -1);
    const focusReturned = await page.evaluate(() => {
      const target = document.querySelector('[data-message-id="album-3-me"] .fm-album__open');
      return document.activeElement === target;
    });

    // Focus composer and expand composer (simulating transient multi-line input shrink)
    await page.locator("#harness-composer-input").focus();
    await page.evaluate(() => window.__flareHarness.setComposerExpanded(true));
    await waitLayout(page);
    const gridDuringComposer = await page.locator('[data-message-id="album-3-me"] .fm-album__grid').boundingBox();
    await page.evaluate(() => window.__flareHarness.setComposerExpanded(false));
    await waitLayout(page);

    return {
      scrollBefore,
      scrollAfter,
      previewImgCount,
      previewAfterClose,
      focusReturned,
      gridHBeforeComposer: gridBefore ? Number(gridBefore.height.toFixed(3)) : null,
      gridHDuringComposer: gridDuringComposer ? Number(gridDuringComposer.height.toFixed(3)) : null,
    };
  })();
  report.interactive = interactive;

  if (interactive.previewImgCount < 1) {
    failures.push(`[interactive] gallery preview did not open full image (count=${interactive.previewImgCount})`);
  }
  if (interactive.previewAfterClose !== 0) {
    failures.push(`[interactive] gallery preview did not close on Escape (count=${interactive.previewAfterClose})`);
  }
  if (Math.abs(interactive.scrollAfter - interactive.scrollBefore) > 2) {
    failures.push(`[interactive] scrollTop drifted after preview close: ${interactive.scrollBefore} -> ${interactive.scrollAfter}`);
  }
  if (!interactive.focusReturned) {
    failures.push("[interactive] focus did not return to album tile button after preview close");
  }
  if (interactive.gridHBeforeComposer !== interactive.gridHDuringComposer) {
    failures.push(
      `[interactive] album height jumped during focused composer expansion: ${interactive.gridHBeforeComposer} -> ${interactive.gridHDuringComposer}`,
    );
  }

  // Scenario 3: Normal desktop viewport (1440x900, .message-list = 680px) regression
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.evaluate(() => window.__flareHarness.setListHeight(680));
  await waitLayout(page);
  const desktopSnap = await measureSnapshot(page);
  report.scenarios.push({ name: "desktop-list-680px", snap: desktopSnap });
  for (const item of desktopSnap.items) {
    if (item.kind === "album" && item.gridW < 220) {
      failures.push(`[desktop 680px] ${item.id}: over-shrunk gridW=${item.gridW}px (expected >= 220px)`);
    }
  }

  // Scenario 4: High-DPR fractional scale (dpr=1.5) short-viewport check at 167px
  const hiDprContext = await browser.newContext({
    viewport: { width: 844, height: 316 },
    deviceScaleFactor: 1.5,
  });
  try {
    const hiPage = await hiDprContext.newPage();
    hiPage.on("pageerror", (err) => pageErrors.push(err.message));
    await hiPage.goto(baseUrl, { waitUntil: "networkidle" });
    await hiPage.evaluate(() => window.__flareHarness.setListHeight(167));
    await waitLayout(hiPage);
    const hiSnap = await measureSnapshot(hiPage);
    report.scenarios.push({ name: "short-list-167px-dpr1.5", snap: hiSnap });
    const hiMaxAllowed = Math.max(48, Math.floor(hiSnap.list.h - 72));
    for (const item of hiSnap.items) {
      if (item.kind === "album" && item.gridH > hiMaxAllowed + 0.01) {
        failures.push(`[dpr=1.5 list=${hiSnap.list.h}px] ${item.id}: gridH=${item.gridH}px > ${hiMaxAllowed}px`);
      }
    }
  } finally {
    await hiDprContext.close();
  }

  if (pageErrors.length) {
    failures.push(`[pageerror] ${pageErrors.join("; ")}`);
  }

  console.log(JSON.stringify(report, null, 2));
  if (failures.length) {
    console.error("\nFAILURES:\n" + failures.map((line) => `- ${line}`).join("\n"));
    process.exitCode = 1;
  } else {
    console.log("\nALL REAL-BROWSER ALBUM HEADROOM CHECKS PASSED.");
  }
} finally {
  if (browser) await browser.close();
  if (httpServer) await new Promise((resolveClose) => httpServer.close(resolveClose));
  await rm(workDir, { recursive: true, force: true });
}
