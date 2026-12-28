#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// workstation-webapp-install NAME URL ICON_URL: launcher entry opening URL as a Chromium app window
import { mkdirSync } from "node:fs";
import { $ } from "bun";
import { dataDir } from "../lib/paths.ts";
import { die } from "../lib/shell.ts";

const [name, url, iconUrl] = process.argv.slice(2);
if (!name || !url || !iconUrl || process.argv.length !== 5) die("usage: workstation-webapp-install NAME URL ICON_URL");

const apps = `${dataDir}/applications`;
const icon = `${apps}/icons/${name}.png`;
mkdirSync(`${apps}/icons`, { recursive: true });
await $`curl -fsSL ${iconUrl} -o ${icon}`;

// Without the feature Chromium keeps a 60 Hz frame timer running while its window is hidden, which costs battery
await Bun.write(`${apps}/${name}.desktop`, `[Desktop Entry]
Type=Application
Name=${name}
Exec=chromium --enable-features=WaylandExternalBeginFrameSource --app=${url.replaceAll("%", "%%")}
Icon=${icon}
Terminal=false
StartupNotify=true
`);
