// The display panel's layout.js: whatever is dragged, displays never overlap and the pointer can reach all of them
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "bun:test";
import { repo } from "../src/lib/paths.ts";

interface Box {
  name: string;
  x: number;
  y: number;
  w: number;
  h: number;
}

interface Layout {
  overlaps(a: Box, b: Box): boolean;
  moved(boxes: Box[], name: string, x: number, y: number, snap: number): Box[];
  nudged(boxes: Box[], name: string, dx: number, dy: number): Box[];
  resized(boxes: Box[], name: string, size: { w: number; h: number }): Box[];
  normalized(boxes: Box[]): Box[];
}

const source = readFileSync(`${repo}/.config/quickshell/displays/layout.js`, "utf8").replace(/^\.pragma library$/m, "");
const layout = new Function(`${source}\nreturn { overlaps, moved, nudged, resized, normalized };`)() as Layout;

const display = (name: string, x: number, y: number, w = 1920, h = 1080): Box => ({ name, x, y, w, h });
const row = [display("a", 0, 0), display("b", 1920, 0), display("c", 3840, 0, 2560, 1440)];

function touches(a: Box, b: Box): boolean {
  const sharedX = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
  const sharedY = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
  return (sharedX === 0 && sharedY > 0) || (sharedY === 0 && sharedX > 0);
}

function assertValid(boxes: Box[], what: string): void {
  boxes.forEach((box, i) => boxes.slice(i + 1).forEach((other) =>
    assert(!layout.overlaps(box, other), `${what}: ${box.name} overlaps ${other.name}`)));
  const reached = new Set([boxes[0]!]);
  for (const box of reached)
    boxes.filter((other) => touches(box, other)).forEach((other) => reached.add(other));
  assert.equal(reached.size, boxes.length, `${what}: gap in ${JSON.stringify(boxes)}`);
}

test("dragging, nudging and resizing leave no overlaps or gaps", () => {
  for (const { name } of row) {
    for (let x = -3000; x <= 7000; x += 700) {
      for (let y = -2000; y <= 2000; y += 500)
        assertValid(layout.moved(row, name, x, y, 50), `${name} moved to ${x},${y}`);
    }
    for (const [dx, dy] of [[10, 0], [-10, 0], [0, 10], [0, -10]] as const)
      assertValid(layout.nudged(row, name, dx, dy), `${name} nudged ${dx},${dy}`);
    for (const scale of [0.5, 0.8, 1.5, 2])
      assertValid(layout.resized(row, name, { w: 1920 / scale, h: 1080 / scale }), `${name} at scale ${scale}`);
  }
});

test("a nudge gets past the display in its way", () => {
  const [nudged] = layout.nudged([display("a", 0, 0), display("b", 1920, 0)], "a", 10, 0);
  assert(nudged!.x > 0, "a nudge gets past the display in its way");
});

test("the top left corner is the origin", () => {
  const normalized = layout.normalized([display("a", -1920, 300), display("b", 0, -100)]);
  assert.deepEqual(normalized.map(({ x, y }) => [x, y]), [[0, 400], [1920, 0]]);
});
