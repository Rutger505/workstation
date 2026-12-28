import { existsSync } from "node:fs";
import { $ } from "bun";
import { isLaptop } from "../../src/lib/machine.ts";
import { run } from "../../src/lib/shell.ts";
import { writeSystemFile } from "../lib/files.ts";

const conf = "/etc/mkinitcpio.conf.d/nvidia.conf";

export default async function nvidia(): Promise<void> {
  // Not on the laptop: loaded in the initramfs, nvidia refuses the freeze before a hibernation image is restored
  // (PreserveVideoMemoryAllocations without nvidia-sleep), so every resume ends in a cold boot
  if (isLaptop()) {
    if (!existsSync(conf)) return;
    await $`sudo rm ${conf}`;
    await run`sudo mkinitcpio -P`;
    return;
  }
  // Early KMS, as Omarchy does: nvidia binds before nouveau can (modeset=1 is nvidia-utils' default now)
  if (await writeSystemFile(conf, "MODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)\n")) await run`sudo mkinitcpio -P`;
}
