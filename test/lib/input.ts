// Keyboard and mouse of the test VM
import type { Qmp } from "./qmp.ts";

const symbols: Record<string, string> = {
  " ": "spc", "-": "minus", ".": "dot", "/": "slash", _: "shift-minus", ":": "shift-semicolon", "=": "equal",
};

export type MouseAction = { kind: "move" | "click" | "right" | "up" | "down" | "drag"; points: [number, number][] };

/** One combo, e.g. meta_l-ret */
export async function pressKeys(qmp: Qmp, combo: string): Promise<void> {
  await qmp.run({ execute: "send-key", arguments: { keys: combo.split("-").map((data) => ({ type: "qcode", data })) } });
  // send-key holds the keys for 100 ms, a next one before that would be the same press
  await Bun.sleep(150);
}

function keyFor(character: string): string {
  if (/[a-z0-9]/.test(character)) return character;
  if (/[A-Z]/.test(character)) return `shift-${character.toLowerCase()}`;
  const key = symbols[character];
  if (!key) throw new Error(`can't type '${character}'`);
  return key;
}

export async function typeText(qmp: Qmp, text: string): Promise<void> {
  for (const key of [...text].map(keyFor)) await pressKeys(qmp, key);
}

export function parseMouse(args: string[]): MouseAction[] {
  const text = args.join(" ");
  const action = String.raw`(?:(?:move|click|right|up|down)(?: \d+){2}|drag(?: \d+){4})`;
  if (!new RegExp(`^${action}(?: ${action})*$`).test(text)) throw new Error(`mouse: bad action or coordinates in '${text}'`);
  return [...text.matchAll(/([a-z]+)((?: \d+)+)/g)].map(([, kind, coordinates]) => {
    const numbers = coordinates!.trim().split(" ").map(Number);
    const points: [number, number][] = [];
    for (let index = 0; index < numbers.length; index += 2) points.push([numbers[index]!, numbers[index + 1]!]);
    return { kind: kind as MouseAction["kind"], points };
  });
}

async function sendEvents(qmp: Qmp, events: unknown[]): Promise<void> {
  await qmp.run({ execute: "input-send-event", arguments: { events } });
  await Bun.sleep(100);
}

/** Screenshot pixels */
async function movePointer(qmp: Qmp, [x, y]: [number, number]): Promise<void> {
  const axis = (name: string, value: number, size: number) =>
    ({ type: "abs", data: { axis: name, value: Math.floor((value * 32767 + size / 2) / size) } });
  await sendEvents(qmp, [axis("x", x, 1920), axis("y", y, 1080)]);
}

const pressButton = (qmp: Qmp, button: string, down: boolean): Promise<void> =>
  sendEvents(qmp, [{ type: "btn", data: { button, down } }]);

async function click(qmp: Qmp, button: string): Promise<void> {
  await pressButton(qmp, button, true);
  await pressButton(qmp, button, false);
}

export async function moveMouse(qmp: Qmp, actions: MouseAction[]): Promise<void> {
  for (const { kind, points: [from, to] } of actions) {
    await movePointer(qmp, from!);
    if (kind === "click") await click(qmp, "left");
    if (kind === "right") await click(qmp, "right");
    if (kind === "up" || kind === "down") await click(qmp, `wheel-${kind}`);
    if (kind === "drag") {
      await pressButton(qmp, "left", true);
      await movePointer(qmp, [Math.floor((from![0] + to![0]) / 2), Math.floor((from![1] + to![1]) / 2)]);
      await movePointer(qmp, to!);
      await pressButton(qmp, "left", false);
    }
  }
}
