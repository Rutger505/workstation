#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// The interface with the default route as bar JSON: wifi signal + SSID, ethernet, or disconnected
import { existsSync } from "node:fs";
import { $ } from "bun";

const [route] = await $`ip -j route show default`.json() as { dev: string }[];
if (!route) {
  console.log(JSON.stringify({ text: "󰖪", tooltip: "Disconnected", class: "disconnected" }));
  process.exit(0);
}

const [link] = await $`ip -j -4 addr show dev ${route.dev}`.json() as { addr_info?: { local: string }[] }[];
const address = link?.addr_info?.[0]?.local ?? "";

if (existsSync(`/sys/class/net/${route.dev}/wireless`)) {
  const connection = (await $`iw dev ${route.dev} link`.quiet().nothrow()).stdout.toString();
  const ssid = connection.match(/SSID: (.*)/)?.[1] ?? "";
  const dbm = Number(connection.match(/signal: (-?\d+)/)?.[1] ?? -90);
  // Signal: -90 dBm (0%) to -30 dBm (100%)
  const percent = Math.round(Math.max(0, Math.min(100, (dbm + 90) * 100 / 60)));
  console.log(JSON.stringify({ text: `󰖩 ${percent}%`, tooltip: `${ssid} ${address}` }));
} else {
  console.log(JSON.stringify({ text: "󰈀", tooltip: `${route.dev} ${address}` }));
}
