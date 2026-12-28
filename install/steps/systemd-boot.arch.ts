import { existsSync } from "node:fs";
import { $ } from "bun";
import { run, succeeds } from "../../src/lib/shell.ts";
import { writeSystemFile } from "../lib/files.ts";
import { enable } from "../lib/units.ts";

const mkinitcpioConf = "/etc/mkinitcpio.conf";
const dropped = /^(quiet|splash|(BOOT_IMAGE|initrd|resume|resume_offset|rtc_cmos\.use_acpi_alarm)=.*)$/;

/** sd-encrypt ignores cryptdevice=<device>:<name>, rd.luks.name= wants the LUKS UUID (archinstall writes a PARTUUID) */
async function luksArgument(argument: string): Promise<string> {
  const [spec = "", name = ""] = argument.slice("cryptdevice=".length).split(":");
  const device = spec.startsWith("/") ? spec : (await $`findfs ${spec}`.text()).trim();
  const uuid = (await $`sudo blkid -s UUID -o value ${device}`.text()).trim();
  return `rd.luks.name=${uuid}=${name}`;
}

/** Entries are built from /etc/kernel/cmdline: /proc/cmdline is a snapshot's when booted into one */
async function writeCmdline(): Promise<void> {
  const args = (await Bun.file("/proc/cmdline").text()).trim().split(/\s+/).filter((arg) => !dropped.test(arg));
  const cmdline = await Promise.all(args.map((arg) => arg.startsWith("cryptdevice=") ? luksArgument(arg) : arg));
  await writeSystemFile("/etc/kernel/cmdline", `${cmdline.join(" ")}\n`);
}

/** archinstall writes a udev initramfs; systemd's resumes by itself and sd-volatile boots read-only snapshots */
function systemdHooks(line: string): string {
  const hooks = line
    .replace(/([( ])udev([ )])/, "$1systemd$2")
    .replace(/([( ])keymap consolefont([ )])/, "$1sd-vconsole$2")
    .replace(/([( ])encrypt([ )])/, "$1sd-encrypt$2");
  return /[( ]sd-volatile[ )]/.test(hooks) ? hooks : hooks.replace(/([( ])filesystems([ )])/, "$1filesystems sd-volatile$2");
}

export default async function systemdBoot(): Promise<void> {
  if (!existsSync("/etc/kernel/cmdline")) await writeCmdline();

  const conf = await Bun.file(mkinitcpioConf).text();
  const hooksChanged = await writeSystemFile(mkinitcpioConf, conf.replace(/^HOOKS=.*$/gm, systemdHooks));

  if (await succeeds($`sudo bootctl is-installed`)) {
    await $`sudo bootctl update --graceful`;
  } else {
    await $`sudo bootctl install`;
  }
  enable("systemd-boot-update.service");

  await $`sudo /usr/local/bin/workstation-boot-sync`;
  // /boot is only readable by root, so no comparing first
  await $`sudo tee /boot/loader/loader.conf < ${Buffer.from("default workstation-linux.conf\ntimeout 0\n")}`.quiet();
  await $`sudo find /boot/loader/entries -maxdepth 1 -name ${"*.conf"} ! -name ${"workstation-*"} -delete`;

  if (hooksChanged) await run`sudo mkinitcpio -P`;
}
