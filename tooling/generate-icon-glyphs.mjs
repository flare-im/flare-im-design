#!/usr/bin/env node
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import * as lucide from "@lucide/vue";
import { iconPath } from "./icon-path.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const pkg = JSON.parse(readFileSync(join(root, "node_modules/@lucide/vue/package.json"), "utf8"));
if (pkg.version !== "1.44.0") throw new Error(`Expected @lucide/vue 1.44.0, got ${pkg.version}`);

// Export names match the Vue registry, checked by check-icon-registry.mjs.
const nativeGlyphs = {
  back: "ArrowLeft", search: "Search", more: "Ellipsis", phone: "Phone", video: "Video",
  expand: "Expand", collapse: "Shrink", emoji: "FaceSlightlySmiling", mention: "AtSign",
  mic: "Mic", image: "Image", "rich-text": "Type", add: "Plus", send: "SendHorizontal", close: "X",
  layers: "Layers", "list-tree": "ListTree", "calendar-check": "CalendarCheck",
  circle: "Circle", sun: "Sun", receipt: "ReceiptText", waveform: "AudioLines",
};
const names = {
  ...nativeGlyphs,
  check: "Check", remove: "Minus", edit: "Pencil", delete: "Trash", heart: "Heart",
  comment: "MessageCircle", chats: "MessagesSquare", moments: "Compass", share: "Share2",
  camera: "Camera", location: "MapPin", settings: "Settings", person: "UserRound", people: "Users",
  "person-add": "UserPlus", star: "Star", download: "Download", link: "Link", file: "File",
  folder: "Folder", notification: "Bell", mute: "BellOff", copy: "Copy", forward: "Forward",
  reply: "Reply", refresh: "RefreshCw", "chevron-down": "ChevronDown",
  "chevron-right": "ChevronRight", "arrow-down": "ArrowDown", warning: "TriangleAlert", info: "Info",
  success: "CircleCheck", error: "CircleAlert", calendar: "Calendar", clock: "Clock", eye: "Eye",
  "eye-off": "EyeOff", lock: "LockKeyhole", qr: "QrCode", block: "Ban", tag: "Tag",
  announcement: "Megaphone", theme: "Moon", language: "Globe", devices: "MonitorSmartphone",
  logout: "LogOut", pin: "Pin", poll: "ChartColumn", recall: "Undo2", unpin: "PinOff",
  "merge-forward": "Merge", "multi-select": "ListChecks", quote: "Quote",
  reaction: "FaceSlightlySmiling", translate: "Languages", read: "CheckCheck", mark: "BookmarkPlus",
  attachment: "Paperclip", "mark-unread": "MessageSquareDot", archive: "Archive",
  unarchive: "ArchiveRestore", "clear-history": "Eraser", "mic-off": "MicOff",
  "camera-off": "VideoOff", speaker: "Volume2", "speaker-off": "VolumeX", "end-call": "PhoneOff",
  "switch-camera": "SwitchCamera", "screen-share": "ScreenShare", play: "Play", pause: "Pause",
  "zoom-in": "ZoomIn", "zoom-out": "ZoomOut", rotate: "RotateCw", group: "UsersRound",
  admin: "ShieldCheck", "remove-member": "UserMinus", "transfer-owner": "KeyRound",
  silence: "MessageSquareOff", report: "Flag", reports: "OctagonAlert", "chevron-up": "ChevronUp",
  "chevron-left": "ChevronLeft", keyboard: "Keyboard", "mini-app": "LayoutGrid",
  "pin-self": "Bookmark", diagnostics: "Bug", card: "Contact", id: "Hash", "join-request": "Inbox",
  storage: "HardDrive", plugin: "Puzzle", locate: "LocateFixed", wallet: "Wallet", scan: "ScanLine",
  flashlight: "Flashlight", chart: "ChartColumn", gift: "Gift", images: "Images", key: "KeyRound",
  sliders: "SlidersHorizontal", help: "CircleQuestionMark", tags: "Tags", compose: "SquarePen",
  "cloud-off": "CloudOff", "message-circle-plus": "MessageCirclePlus", globe: "Globe", flag: "Flag",
  "user-round": "UserRound", smile: "FaceSlightlySmiling", "list-filter": "ListFilter",
  "pencil-line": "PencilLine",
};
const data = { source: `lucide@${pkg.version}`, license: "ISC", viewBox: 24, stroke: 1.75, glyphs: {} };
function output(file, content) {
  const path = join(root, file);
  if (process.argv.includes("--check")) {
    if (readFileSync(path, "utf8") !== content) throw new Error(`Stale ${file}. Run node tooling/generate-icon-glyphs.mjs`);
  } else {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content);
  }
}

// icon-path.mjs normalizes SVG to explicit absolute commands.
const arity = { M: 2, L: 2, C: 6, Z: 0 };
function pathCommands(d) {
  assert.match(d, /^M /);
  return d.split(/ (?=[MLCZ])/).map(segment => {
    const [op, ...args] = segment.split(" ");
    assert.equal(args.length, arity[op], segment);
    for (const value of args) {
      assert(/^-?\d+(?:\.\d+)?$/.test(value) && Number.isFinite(Number(value)), `Invalid coordinate in ${d}`);
    }
    return [op, ...args];
  });
}

// Vue's PinSlantedOutline rotates Lucide Pin 45 degrees about the grid centre.
function slantPin(d) {
  return pathCommands(d).map(([op, ...args]) => {
    const values = [op];
    for (let i = 0; i < args.length; i += 2) {
      const x = args[i] - 12, y = args[i + 1] - 12;
      values.push(12 + (x - y) * Math.SQRT1_2, 12 + (x + y) * Math.SQRT1_2);
    }
    return values.map(v => typeof v === "number" ? Number(v.toFixed(6)) : v).join(" ");
  }).join(" ");
}

for (const [name, glyph] of Object.entries(names)) {
  const { icon } = lucide[glyph]({}, { slots: {} }).props;
  if (icon.size !== data.viewBox || !icon.node.length) throw new Error(`Invalid Lucide icon: ${glyph}`);
  const paths = icon.node.map(iconPath);
  const entry = { lucide: glyph, paths: name === "pin" ? paths.map(slantPin) : paths };
  for (const [tag, attrs] of icon.node) {
    if (!attrs.fill) continue;
    assert(tag === "circle" && attrs.fill === "currentColor" && !entry.dot, `Unsupported fill in ${glyph}`);
    entry.dot = [+attrs.cx, +attrs.cy, +attrs.r];
  }
  data.glyphs[name] = entry;
}

// The kit's envelope and solid seal match Vue's icon-custom.ts.
data.glyphs["red-packet"] = {
  custom: "RedPacket",
  paths: [
    iconPath(["rect", { x: 4.5, y: 2.25, width: 15, height: 19.5, rx: 2.7 }]),
    iconPath(["path", { d: "M4.5 7.98Q12 12.9 19.5 7.98" }]),
  ],
  dot: [12, 10.44, 2.6],
};

const { source, license, viewBox, stroke, glyphs } = data;
assert.deepEqual([source, license, viewBox, stroke], ["lucide@1.44.0", "ISC", 24, 1.75]);
const entries = Object.entries(glyphs).map(([name, { lucide, custom, paths, dot }]) => {
  assert.match(name, /^[a-z]+(?:-[a-z]+)*$/);
  assert(Array.isArray(paths) && paths.length, `Invalid glyph ${name}`);
  return { name, glyph: lucide ?? custom, dot, commands: paths.flatMap(pathCommands) };
});
assert(entries.length, "Empty icon set");

output("tokens/icons/glyphs.json", JSON.stringify(data, null, 2) + "\n");

// Several semantic names deliberately share the same Lucide path.
const unique = [...new Map(entries.map(entry => [entry.glyph, entry])).values()];
const methodName = glyph => "_" + glyph[0].toLowerCase() + glyph.slice(1);
const methods = { M: "moveTo", L: "lineTo", C: "cubicTo", Z: "close" };
function dartCommand([op, ...args]) {
  const values = args.map(value => `${value} * s`);
  const call = `  ..${methods[op]}(${values.join(", ")})`;
  if (call.length <= 80) return call;
  return `  ..${methods[op]}(\n    ${values.join(",\n    ")},\n  )`;
}

output("packages/flutter-im-ui/lib/src/generated/icon_glyphs.dart", `// Generated by tooling/generate-icon-glyphs.mjs. Do not edit.
// ${source} — see THIRD_PARTY_NOTICES.md.
import 'dart:ui';

const double flareGlyphGrid = ${viewBox};
const double flareGlyphStroke = ${stroke};

const flareGlyphPaths = <String, Path Function(double)>{
${entries.map(({ name, glyph }) => `  '${name}': ${methodName(glyph)},`).join("\n")}
};

const flareGlyphDots = <String, (double, double, double)>{
${entries.filter(entry => entry.dot).map(({ name, dot }) => `  '${name}': (${dot.join(", ")}),`).join("\n")}
};

${unique.map(({ glyph, commands }) =>
    `Path ${methodName(glyph)}(double s) => Path()\n${commands.map(dartCommand).join("\n")};`).join("\n\n")}
`);

function swiftCommand([op, x, y, x2, y2, endX, endY]) {
  const point = (x, y) => `.init(x: ${x}, y: ${y})`;
  switch (op) {
    case "M": return `path.move(to: ${point(x, y)})`;
    case "L": return `path.addLine(to: ${point(x, y)})`;
    case "C": return [
      "path.addCurve(",
      `    to: ${point(endX, endY)},`,
      `    control1: ${point(x, y)},`,
      `    control2: ${point(x2, y2)}`,
      ")",
    ];
    case "Z": return "path.closeSubpath()";
    default: throw new Error(`Unexpected command ${op}`);
  }
}

if (process.argv.includes("--check")) {
  assert.deepEqual(pathCommands("M 1 2 L 3 4 C 5 6 7 8 9 10 Z").flatMap(swiftCommand), [
    "path.move(to: .init(x: 1, y: 2))",
    "path.addLine(to: .init(x: 3, y: 4))",
    "path.addCurve(",
    "    to: .init(x: 9, y: 10),",
    "    control1: .init(x: 5, y: 6),",
    "    control2: .init(x: 7, y: 8)",
    ")",
    "path.closeSubpath()",
  ]);
  for (const d of ["L 1 2", "M 1", "M 0 0 A 1", "M 0 0 L NaN 2", "M 0 0 C 1 2 3 4"]) {
    assert.throws(() => pathCommands(d));
  }
}

// SwiftUI consumes every key in paths automatically. Only expose the keys
// adopted by the native kits there. They draw their own red packet.
const native = entries.filter(({ name }) => name !== "red-packet");
const swiftPaths = list => list.map(({ name, commands }) => `        "${name}": Path { path in
            ${commands.flatMap(swiftCommand).join("\n            ")}
        },`);
output("packages/ios-im-ui/Sources/FlareIMUI/generated/StrokeGlyphs.swift", `// Generated by tooling/generate-icon-glyphs.mjs from tokens/icons/glyphs.json. Do not edit.
// ${source} — see THIRD_PARTY_NOTICES.md.
import SwiftUI

enum StrokeGlyphs {
    static let viewBox: CGFloat = ${viewBox}
    static let stroke: CGFloat = ${stroke}
    static let paths: [String: Path] = [
${swiftPaths(native.filter(({ name }) => name in nativeGlyphs)).join("\n")}
    ]
    static let additionalPaths: [String: Path] = [
${swiftPaths(native.filter(({ name }) => !(name in nativeGlyphs))).join("\n")}
    ]
}
`);

function kotlinCommand([op, ...args]) {
  const method = op === "C" ? "curveTo" : methods[op];
  return `        ${method}(${args.map(value => value + "f").join(", ")})`;
}

const vectors = native.map(({ name, commands }) => {
  const key = name.replace(/-([a-z])/g, (_, letter) => letter.toUpperCase());
  return `    val ${key} = strokeGlyph("${name}") {
${commands.map(kotlinCommand).join("\n")}
    }`;
});
output("packages/android-im-ui/src/main/kotlin/com/flare/im/ui/generated/FlareGlyphs.kt", `// Generated by tooling/generate-icon-glyphs.mjs from tokens/icons/glyphs.json. Do not edit.
// Lucide and Feather notices are packaged in META-INF/flare-im-ui/THIRD-PARTY-NOTICES.txt.
package com.flare.im.ui

internal object FlareGlyphs {
    const val grid = ${viewBox}f
    const val stroke = ${stroke}f

${vectors.join("\n\n")}
}
`);
