import { existsSync } from "node:fs";
import { totalmem } from "node:os";
import { $ } from "bun";
import { isLaptop } from "../../src/lib/machine.ts";
import { succeeds } from "../../src/lib/shell.ts";
import { appendSystemFile, writeSystemFile } from "../lib/files.ts";

// Laptop only: lid suspend-then-hibernate, which needs swap the size of RAM. workstation-boot-sync adds the resume args.
export default async function hibernate(): Promise<void> {
  if (!isLaptop()) return;

  await writeSystemFile("/etc/systemd/logind.conf.d/lid.conf", "[Login]\nHandleLidSwitch=suspend-then-hibernate\n");
  await writeSystemFile("/etc/systemd/sleep.conf.d/hibernate.conf", "[Sleep]\nHibernateDelaySec=2h\nHibernateOnACPower=no\n");

  // Its own subvolume keeps the swapfile out of root snapshots
  if (!(await succeeds($`sudo btrfs subvolume show /swap`))) await $`sudo btrfs subvolume create /swap`;
  if (!existsSync("/swap/swapfile")) {
    await $`sudo btrfs filesystem mkswapfile --size ${Math.ceil(totalmem() / 1024 ** 3)}g /swap/swapfile`;
  }
  if (!/^\/swap\/swapfile /m.test(await Bun.file("/etc/fstab").text())) {
    await appendSystemFile("/etc/fstab", "/swap/swapfile none swap defaults 0 0\n");
  }
}
