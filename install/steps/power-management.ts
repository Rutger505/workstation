import { $ } from "bun";
import { isLaptop } from "../../src/lib/machine.ts";
import { installPackages } from "../lib/distro.ts";
import { installFile, writeSystemFile } from "../lib/files.ts";
import { enable } from "../lib/units.ts";

async function writeTmpfile(name: string, line: string): Promise<void> {
  const path = `/etc/tmpfiles.d/${name}.conf`;
  await writeSystemFile(path, `${line}\n`);
  await $`sudo systemd-tmpfiles --create ${path}`;
}

export default async function powerManagement(): Promise<void> {
  if (!isLaptop()) return;

  await installPackages(["powerstat", "powertop"]);
  await writeSystemFile("/etc/systemd/logind.conf.d/power-key.conf", "[Login]\nHandlePowerKey=lock\n");

  // Hibernating pushes gigabytes to the encrypted swap first, and kswapd0 can't freeze
  // mid-write. The default 20s then aborts hibernation and the lid falls back to suspend.
  await writeTmpfile("pm-freeze-timeout", "w /sys/power/pm_freeze_timeout - - - - 60000");
  // The default image_size (2/5 of RAM) fills the image with page cache, so writing it
  // through dm-crypt takes minutes. 0 drops the cache and keeps only app memory.
  await writeTmpfile("pm-image-size", "w /sys/power/image_size - - - - 0");

  for (const hook of ["btusb-workaround", "mt7921e-workaround"]) {
    await installFile(`power-management/${hook}`, `/usr/lib/systemd/system-sleep/${hook}`, 0o755);
  }

  // Lower power settings on battery: system/usr/local/bin/workstation-power-tune
  await $`sudo systemctl daemon-reload`;
  await $`sudo udevadm control --reload`;
  enable("workstation-power-tune.service");
  await $`sudo systemctl restart workstation-power-tune.service`;
}
