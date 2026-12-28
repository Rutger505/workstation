import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dataDir } from "../../src/lib/paths.ts";

const keyrings = `${dataDir}/keyrings`;

// Login is autologin, so no password ever reaches PAM to unlock a keyring.
// An unencrypted default keyring lets apps (Discord, Chromium) store secrets without a prompt.
export default async function keyring(): Promise<void> {
  if (existsSync(`${keyrings}/default`)) return;
  mkdirSync(keyrings, { recursive: true, mode: 0o700 });
  writeFileSync(`${keyrings}/Default_keyring.keyring`, `[keyring]
display-name=Default keyring
ctime=${Math.floor(Date.now() / 1000)}
mtime=0
lock-on-idle=false
lock-after=false
`, { mode: 0o600 });
  writeFileSync(`${keyrings}/default`, "Default_keyring\n", { mode: 0o600 });
}
