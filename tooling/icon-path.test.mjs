import assert from "node:assert/strict";
import { test } from "node:test";
import { iconPath } from "./icon-path.mjs";

test("relative quarter arc with adjacent SVG flags", () => {
  assert.equal(iconPath(["path", { d: "M1 0a1 1 0 01-1 1" }]), "M 1 0 C 1 0.552285 0.552285 1 0 1");
});

test("circle uses four cubic quarters", () => {
  assert.equal(iconPath(["circle", { cx: "1", cy: "1", r: "1" }]),
    "M 2 1 C 2 1.552285 1.552285 2 1 2 C 0.447715 2 0 1.552285 0 1 " +
    "C 0 0.447715 0.447715 0 1 0 C 1.552285 0 2 0.447715 2 1 Z");
});

test("rounded rect clamps its radius", () => {
  assert.equal(iconPath(["rect", { width: "4", height: "2", rx: "1", ry: "3" }]),
    "M 1 0 L 3 0 C 3.552285 0 4 0.447715 4 1 L 4 1 C 4 1.552285 3.552285 2 3 2 " +
    "L 1 2 C 0.447715 2 0 1.552285 0 1 L 0 1 C 0 0.447715 0.447715 0 1 0 Z");
});

test("implicit lines, close, smooth cubic and quadratic reflection", () => {
  assert.equal(iconPath(["path", { d: "m1 1 0 2zh3v1q3 3 6 0t6 0s1 1 2 2S21 6 22 4" }]),
    "M 1 1 L 1 3 Z L 4 1 L 4 2 C 6 4 8 4 10 2 C 12 0 14 0 16 2 C 16 2 17 3 18 4 C 19 5 21 6 22 4");
});

test("line, polygon, polyline, plain rect and ellipse", () => {
  assert.equal(iconPath(["line", { x2: 1, y2: 2 }]), "M 0 0 L 1 2");
  assert.equal(iconPath(["polyline", { points: "1,2 3,4" }]), "M 1 2 L 3 4");
  assert.equal(iconPath(["polygon", { points: "1 2 3 4 5 6" }]), "M 1 2 L 3 4 L 5 6 Z");
  assert.equal(iconPath(["rect", { width: 2, height: 3 }]), "M 0 0 L 2 0 L 2 3 L 0 3 Z");
  assert.equal(iconPath(["ellipse", { rx: 2, ry: 1 }]),
    "M 2 0 C 2 0.552285 1.104569 1 0 1 C -1.104569 1 -2 0.552285 -2 0 " +
    "C -2 -0.552285 -1.104569 -1 0 -1 C 1.104569 -1 2 -0.552285 2 0 Z");
});

test("reject unsupported or truncated geometry", () => {
  for (const d of ["M1", "M 0 0 R1", "M0 0a1 1 0 22 1 1", "M0 0z5"]) {
    assert.throws(() => iconPath(["path", { d }]));
  }
  assert.throws(() => iconPath(["text", {}]));
});
