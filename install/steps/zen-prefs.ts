import { existsSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { $ } from "bun";
import { configDir, home, repo } from "../../src/lib/paths.ts";
import { isLaptop } from "../../src/lib/machine.ts";
import { installFile, writeSystemFile } from "../lib/files.ts";

const files = `${repo}/install/files/zen`;

export default async function zenPrefs(): Promise<void> {
  // Zen keeps using the pre-XDG location on machines that already have it
  const zenDir = existsSync(`${home}/.zen`) ? `${home}/.zen` : `${configDir}/zen`;
  const profiles = `${zenDir}/profiles.ini`;

  // A headless start creates the profile, so the prefs apply from the very first real launch
  if (!existsSync(profiles)) await $`zen-browser --headless --screenshot /dev/null about:blank`.quiet();

  const profile = (await Bun.file(profiles).text()).match(/^\[Install[\s\S]*?^Default=(.*)$/m)?.[1];
  if (!profile) throw new Error(`No default profile in ${profiles}`);
  await Bun.write(`${zenDir}/${profile}/user.js`, Bun.file(`${files}/user.js`));

  // /opt/zen-browser-bin on Arch, /opt/zen on Fedora
  const [channelPrefs] = new Bun.Glob("zen*/defaults/pref/channel-prefs.js").scanSync({ cwd: "/opt", absolute: true });
  if (!channelPrefs) throw new Error("Zen isn't installed in /opt");
  const prefDir = dirname(channelPrefs);
  await installFile("zen/autoconfig.js", `${prefDir}/autoconfig.js`);

  let config = await Bun.file(`${files}/workstation.cfg`).text();
  if (!isLaptop()) config += await Bun.file(`${files}/pinned-tabs.cfg`).text();
  await writeSystemFile(resolve(prefDir, "../../workstation.cfg"), config);
}
