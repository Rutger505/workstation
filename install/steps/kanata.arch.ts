import { installFile } from "../lib/files.ts";
import { enable } from "../lib/units.ts";

export default async function kanata(): Promise<void> {
  await installFile("kanata/kanata.service", "/etc/systemd/system/kanata.service");
  await installFile("kanata/kanata.conf", "/etc/kanata/kanata.conf");
  // kanata's grab surviving suspend leaves the keyboard dead for seconds after resume, so it stops before sleep
  // and hypridle's lock_cmd starts it again once the lock exits (unlocked). systemd-sleep only runs hooks from /usr/lib.
  await installFile("kanata/sleep-hook", "/usr/lib/systemd/system-sleep/kanata", 0o755);
  // That start comes from the user's hypridle, without a password prompt
  await installFile("kanata/polkit.rules", "/etc/polkit-1/rules.d/50-kanata.rules");
  enable("kanata.service");
}
