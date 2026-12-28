import { expect, test } from "bun:test";
import { Variant, decode, encode } from "../src/lib/dbus.ts";

test("messages survive a round trip, also when they arrive glued together", () => {
  const header = { path: "/a", interface: "a.b", member: "Call", destination: "c.d" };
  // A body that isn't a multiple of 8 bytes: the next message starts right after it
  const first = encode(1, 0, 7, header, "ssv", ["é", "xyz", new Variant("b", true)]);
  const second = encode(1, 0, 8, { ...header, path: "/longer" });
  const stream = Buffer.concat([first, second]);

  const decoded = decode(stream)!;
  expect(decoded.message).toMatchObject({ type: 1, serial: 7, path: "/a", interface: "a.b", member: "Call", body: ["é", "xyz", true] });
  expect(decoded.size).toBe(first.length);
  expect(decode(stream.subarray(decoded.size))!.message).toMatchObject({ serial: 8, path: "/longer", body: [] });
  expect(decode(stream.subarray(0, first.length - 1))).toBeNull();
});
