#!/usr/bin/env -S bun --no-env-file --config=/dev/null
import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, openSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { resolve } from "node:path";
import { $ } from "bun";
import { manifest } from "../install/lib/manifest.ts";
import { readText } from "../src/lib/files.ts";
import { home, repo } from "../src/lib/paths.ts";
import { die as exit, succeeds } from "../src/lib/shell.ts";
import { moveMouse, parseMouse, pressKeys, typeText } from "./lib/input.ts";
import { patchedSdlDir } from "./lib/qemu-sdl.ts";
import { Qmp } from "./lib/qmp.ts";

const maxImageDays = 7;

const usage = `Headless test VM for workstation: KVM + OVMF (UEFI, Secure Boot in setup mode) + swtpm TPM 2.0 + Intel IOMMU, no GPU, Hyprland renders in software (llvmpipe); VM_GUI=1 adds a virgl GPU.
Screen and input via QMP, shell via SSH, serial console in $VM_DIR/<distro>.serial.log.

  test/vm <distro> install          build the system image from scratch: archinstall from the latest ISO, install.sh from this tree, reboot, check
  test/vm <distro> refresh          install, only when the image is from another tree or older than ${maxImageDays} days
  test/vm <distro> up               boot a throwaway layer on the system image, wait for SSH; up, sync and status end with when install.sh last finished
  test/vm <distro> ssh [CMD...]     shell / command in the guest (user arch, key auth, passwordless sudo)
  test/vm <distro> sync             copy the working tree (uncommitted changes too) to ~/.local/share/workstation
  test/vm <distro> shot [FILE]      screenshot as PNG (default $VM_DIR/<distro>.png)
  test/vm <distro> key COMBO...     press keys, QEMU names: meta_l-ret, ctrl-alt-f2, a, spc
  test/vm <distro> type TEXT        type text (a-z, 0-9, space, a few symbols)
  test/vm <distro> mouse ACTION...  move|click|right|up|down X Y (screenshot pixels, up/down = wheel), drag X Y X2 Y2; one screen only
  test/vm <distro> down             stop and throw the layer away; a guest that powered itself off keeps it until then (up continues it)
  test/vm <distro> status

Distros: arch (btrfs, systemd-boot), arch-luks (same, root in LUKS, passphrase arch). fedora: TODO.
Env: VM_DIR (~/.cache/workstation-vm), VM_MEM (2048), VM_CPUS (2), VM_DISK (GiB, 20; install only),
     VM_SSH_PORT (2222 arch, 2223 arch-luks), VM_SCREENS (1): guest outputs Virtual-1..N,
     VM_GUI=1: SDL window per output, guest GPU via virgl (host OpenGL); a click grabs mouse + keyboard (Super reaches the guest),
     Ctrl+Alt+G releases. Closing a window does nothing: test/vm down. More than 1 screen: relative mouse.`;

const die = (message: string): never => exit(`vm: ${message}`);

const distros = { arch: { port: "2222", luks: "" }, "arch-luks": { port: "2223", luks: "arch" } };
const [distro = "", command = "", ...args] = process.argv.slice(2);
if (command === "") exit(usage);
if (!(distro in distros)) die(`unknown distro '${distro}' (${Object.keys(distros).join(", ")})`);
const { port: defaultPort, luks } = distros[distro as keyof typeof distros];

const env = process.env;
const vmDir = env.VM_DIR || `${home}/.cache/workstation-vm`;
const port = env.VM_SSH_PORT || defaultPort;
const screens = Number(env.VM_SCREENS || 1);
const diskGib = Number(env.VM_DISK || 20);
const guest = { user: "arch", password: "arch" };
const isoUrl = "https://geo.mirror.pkgbuild.com/iso/latest";
const ovmf = "/usr/share/edk2/x64";

const file = (name: string): string => `${vmDir}/${distro}.${name}`;
/** The only disk that stays: a finished install, never booted itself */
const image = { disk: file("qcow2"), vars: file("vars.fd"), tpm: file("tpm"), installed: file("installed") };
/** What the VM runs on: a layer on the image, or a new image while install builds it */
const layer = { disk: file("layer.qcow2"), vars: file("layer.vars.fd"), tpm: file("layer.tpm") };
const serial = file("serial.log");
const pidFile = file("pid");
const tpmPidFile = file("tpm.pid");
const iso = `${vmDir}/archlinux-x86_64.iso`;
mkdirSync(vmDir, { recursive: true });

function isRunning(): boolean {
  try {
    process.kill(Number(readFileSync(pidFile, "utf8")), 0);
    return true;
  } catch {
    return false;
  }
}

function mustBeDown(): void {
  if (isRunning()) die(`${command} needs the VM down`);
}

async function withQmp(use: (qmp: Qmp) => Promise<void>): Promise<void> {
  if (!isRunning()) die(`${distro} is not running`);
  const qmp = await Qmp.connect(file("qmp"));
  try {
    await use(qmp);
  } finally {
    qmp.close();
  }
}

/** Retries every 2s, false after the deadline */
async function waitFor(seconds: number, ready: () => Promise<boolean> | boolean): Promise<boolean> {
  const deadline = Date.now() + seconds * 1000;
  while (!(await ready())) {
    if (Date.now() >= deadline) return false;
    if (!isRunning()) die(`${distro} died, see ${serial}`);
    await Bun.sleep(2000);
  }
  return true;
}

// Guest shell

const sshOptions = ["-p", port, "-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR", "-o", "ConnectTimeout=5"];
const sshGuest = ["ssh", ...sshOptions, `${guest.user}@127.0.0.1`];
const sshLive = ["ssh", ...sshOptions, "-o", "BatchMode=yes", "root@127.0.0.1"];
const sshPassword = ["sshpass", "-p", guest.password, "ssh", ...sshOptions, "-o", "PubkeyAuthentication=no", `${guest.user}@127.0.0.1`];
const publicKey = (): string => readFileSync(`${home}/.ssh/id_ed25519.pub`, "utf8").trim();

async function prepareGuest(): Promise<void> {
  const key = publicKey();
  await $`${sshPassword} ${`mkdir -p ~/.ssh && chmod 700 ~/.ssh && grep -qxF '${key}' ~/.ssh/authorized_keys 2>/dev/null || echo '${key}' >> ~/.ssh/authorized_keys`}`;
  await $`${sshGuest} ${`echo ${guest.password} | sudo -S -p '' sh -c 'echo "${guest.user} ALL=(ALL) NOPASSWD: ALL" >/etc/sudoers.d/test-vm'`}`;
  // install/steps/firewall.ts denies incoming traffic; QEMU's user network forwards SSH from 10.0.2.2
  const allowSsh = "[Service]\nExecStartPost=/usr/bin/ufw allow from 10.0.2.2 to any port 22 proto tcp comment test-vm\n";
  await $`${sshGuest} ${"sudo mkdir -p /etc/systemd/system/ufw.service.d && sudo tee /etc/systemd/system/ufw.service.d/test-vm.conf >/dev/null && sudo systemctl daemon-reload"} < ${Buffer.from(allowSsh)}`;
}

/** When install.sh finished in the guest, then what it applied */
const readInstallState = (): Promise<string> =>
  $`${sshGuest} ${'f=~/.local/state/workstation/installed; [ ! -f $f ] || { date -r $f "+%F %H:%M"; cat $f; }'}`.text();

/** Files install.sh applies that differ between that run and this tree */
async function changedSince(state: string): Promise<string[]> {
  const applied = state.trim().split("\n").slice(1);
  const current = (await manifest()).trim().split("\n");
  return [...new Set([...applied.filter((line) => !current.includes(line)), ...current.filter((line) => !applied.includes(line))]
    .map((line) => line.split(/\s+/)[1]!))].sort();
}

/** One line, so it survives `up | tail -1` */
async function printInstallAge(state: string): Promise<void> {
  if (state.trim() === "") {
    console.log("last install.sh: NONE on record");
    return;
  }
  const installedAt = state.split("\n")[0];
  const changed = await changedSince(state);
  console.log(changed.length === 0
    ? `last install.sh: ${installedAt}, up to date with this tree`
    : `last install.sh: ${installedAt}, STALE: ${changed.length} files changed since (${changed.slice(0, 5).join(" ")}), rerun install.sh`);
}

async function sync(): Promise<void> {
  const unpack = "rm -rf ~/.local/share/workstation && mkdir -p ~/.local/share/workstation && tar -xf - -C ~/.local/share/workstation";
  await $`tar -C ${repo} --exclude-vcs --exclude-vcs-ignores --exclude=./node_modules -cf - . | ${sshGuest} ${unpack}`;
  console.log(`synced to ~/.local/share/workstation: test/vm ${distro} ssh '~/.local/share/workstation/install.sh'`);
}

// Machine

/** swtpm exits with qemu (ctrl terminate); the kill covers a qemu that never connected */
function stopTpm(): void {
  try {
    process.kill(Number(readFileSync(tpmPidFile, "utf8")));
  } catch {}
  for (const path of [tpmPidFile, file("tpm.sock")]) rmSync(path, { force: true });
}

async function displayArguments(): Promise<{ args: string[]; audio: string; env: Record<string, string> }> {
  const outputs = Array.from({ length: screens }, (_, index) => ({ name: `Virtual-${index + 1}`, xres: 1920, yres: 1080 }));
  const device = (driver: string) => JSON.stringify({ driver, max_outputs: screens, outputs });
  if (!env.VM_GUI) return { args: ["-device", device("virtio-vga"), "-display", "none"], audio: "none", env: {} };
  return {
    args: ["-device", device("virtio-vga-gl"), "-display", "sdl,gl=on,window-close=off"],
    audio: "pipewire",
    env: {
      // virgl on Mesa: NVIDIA's EGL on hybrid laptops gives black windows
      __EGL_VENDOR_LIBRARY_FILENAMES: "/usr/share/glvnd/egl_vendor.d/50_mesa.json",
      DRI_PRIME: "0",
      QEMU_MODULE_DIR: await patchedSdlDir(vmDir),
    },
  };
}

async function startVm(...extra: string[]): Promise<void> {
  const display = await displayArguments();
  const tpmSocket = file("tpm.sock");
  writeFileSync(serial, "");
  rmSync(pidFile, { force: true });
  stopTpm();
  mkdirSync(layer.tpm, { recursive: true });
  await $`swtpm socket --tpm2 --daemon --tpmstate dir=${layer.tpm} --ctrl type=unixio,path=${tpmSocket},terminate --pid file=${tpmPidFile}`;

  const log = openSync(file("qemu.log"), "a");
  Bun.spawn([
    "qemu-system-x86_64",
    "-name", `workstation-${distro}`, "-machine", "q35,accel=kvm,smm=on", "-cpu", "host", "-smp", env.VM_CPUS || "2", "-m", env.VM_MEM || "2048",
    "-global", "driver=cfi.pflash01,property=secure,value=on", "-device", "intel-iommu",
    "-drive", `if=pflash,format=raw,readonly=on,file=${ovmf}/OVMF_CODE.secboot.4m.fd`,
    "-drive", `if=pflash,format=raw,file=${layer.vars}`,
    "-drive", `file=${layer.disk},format=qcow2,if=virtio,discard=unmap`,
    ...display.args,
    "-audiodev", `${display.audio},id=snd0`, "-device", "ich9-intel-hda", "-device", "hda-duplex,audiodev=snd0",
    "-chardev", `socket,id=chrtpm,path=${tpmSocket}`, "-tpmdev", "emulator,id=tpm0,chardev=chrtpm", "-device", "tpm-tis,tpmdev=tpm0",
    "-device", "virtio-keyboard-pci",
    // An absolute tablet maps onto the whole guest layout, not onto the window it came from
    "-device", screens > 1 ? "virtio-mouse-pci" : "virtio-tablet-pci",
    "-device", "virtio-balloon-pci,free-page-reporting=on",
    "-netdev", `user,id=net0,hostfwd=tcp:127.0.0.1:${port}-:22`, "-device", "virtio-net-pci,netdev=net0",
    "-serial", `file:${serial}`,
    "-qmp", `unix:${file("qmp")},server,nowait`,
    "-pidfile", pidFile,
    ...extra,
  ], { detached: true, stdio: ["ignore", log, log], env: { ...env, SDL_GRAB_KEYBOARD: "1", ...display.env } }).unref();

  for (let attempt = 0; attempt < 150; attempt++) {
    if (readText(pidFile) !== "") return;
    await Bun.sleep(200);
  }
  die(`qemu didn't start, see ${file("qemu.log")}`);
}

async function quit(): Promise<void> {
  await withQmp((qmp) => qmp.run({ execute: "quit" }));
  await cleanUpStopped(10);
}

/** A disk that becomes the image must be unmounted cleanly */
async function waitPoweredOff(seconds: number): Promise<void> {
  if (!(await stopped(seconds))) die(`${distro} didn't power off in ${seconds}s, see test/vm ${distro} shot`);
  await cleanUpStopped(0);
}

async function stopped(seconds: number): Promise<boolean> {
  for (let attempt = 0; attempt < seconds * 5 && isRunning(); attempt++) await Bun.sleep(200);
  return !isRunning();
}

async function cleanUpStopped(seconds: number): Promise<void> {
  if (!(await stopped(seconds))) die(`qemu doesn't stop (pid ${readText(pidFile)})`);
  for (const path of [pidFile, file("qmp")]) rmSync(path, { force: true });
  stopTpm();
}

/**
 * The encrypt hook prompts on tty0 only and cryptsetup flushes input typed too early.
 * The kernel log on serial (loglevel=7, VM only) shows dm-crypt loading right before the prompt
 * and btrfs mounting dm-0 after it; retype until that shows up.
 */
async function unlock(): Promise<void> {
  const logged = (text: string) => () => readFileSync(serial, "latin1").includes(text);
  for (let attempt = 0; attempt < 5; attempt++) {
    if (!(await waitFor(120, logged("device-mapper: ioctl")))) die(`no LUKS prompt after 2 minutes, see ${serial}`);
    await Bun.sleep(2000);
    await withQmp(async (qmp) => {
      await typeText(qmp, luks);
      await pressKeys(qmp, "ret");
    });
    if (await waitFor(20, logged("BTRFS info (device dm-0)"))) return;
  }
  die(`LUKS unlock failed, see ${serial} and test/vm ${distro} shot`);
}

async function boot(): Promise<void> {
  await startVm();
  console.log(`booting ${distro}`);
  if (luks) {
    console.log("waiting for the LUKS prompt");
    await unlock();
  }
  console.log(`waiting for SSH on port ${port}`);
  if (!(await waitFor(180, () => succeeds($`${sshPassword} true`)))) die("no SSH after 3 minutes");
  await prepareGuest();
}

function discardLayer(): void {
  for (const path of Object.values(layer)) rmSync(path, { recursive: true, force: true });
}

// Installation

async function hasChecksum(path: string, checksum: string): Promise<boolean> {
  if (!existsSync(path)) return false;
  const hasher = new Bun.CryptoHasher("sha256");
  for await (const chunk of Bun.file(path).stream()) hasher.update(chunk);
  return hasher.digest("hex") === checksum;
}

async function fetchIso(): Promise<void> {
  const checksums = await $`curl -fsSL ${isoUrl}/sha256sums.txt`.text();
  const checksum = checksums.match(/^(\S+) +archlinux-x86_64\.iso$/m)?.[1] ?? die("no checksum for archlinux-x86_64.iso");
  if (await hasChecksum(iso, checksum)) return;
  console.log(`downloading ${isoUrl}/archlinux-x86_64.iso`);
  await $`curl -fL --progress-bar ${isoUrl}/archlinux-x86_64.iso -o ${iso}.part`;
  if (!(await hasChecksum(`${iso}.part`, checksum))) die("ISO checksum mismatch");
  renameSync(`${iso}.part`, iso);
}

type Json = Record<string, any>;

/** Like jq's *: objects merge deeply, everything else is replaced */
function merge(base: Json, layer: Json): Json {
  const isObject = (value: unknown): value is Json => typeof value === "object" && value !== null && !Array.isArray(value);
  return Object.fromEntries([...new Set([...Object.keys(base), ...Object.keys(layer)])].map((key) => {
    if (isObject(base[key]) && isObject(layer[key])) return [key, merge(base[key], layer[key])];
    return [key, key in layer ? layer[key] : base[key]];
  }));
}

async function archinstallConfig(): Promise<Json> {
  const read = (name: string): Promise<Json> => Bun.file(`${import.meta.dir}/archinstall/${name}.json`).json();
  let config = await read("user_configuration");
  if (luks) {
    const layer = await read("luks");
    config = { ...merge(config, layer), custom_commands: [...config.custom_commands ?? [], ...layer.custom_commands ?? []] };
  }
  // root fills the disk after the 1 MiB gap and the 2 GiB ESP, minus 1 MiB for the backup GPT
  config.disk_config.device_modifications[0].partitions[1].size.value = diskGib * 1024 - 2050;
  return config;
}

/** Plain Arch on an empty disk */
async function installDistro(): Promise<void> {
  await fetchIso();
  discardLayer();
  await $`qemu-img create -q -f qcow2 ${layer.disk} ${diskGib}G`;
  copyFileSync(`${ovmf}/OVMF_VARS.4m.fd`, layer.vars);

  const seed = mkdtempSync(`${tmpdir()}/workstation-seed.`);
  process.on("exit", () => rmSync(seed, { recursive: true, force: true }));
  await Bun.write(`${seed}/meta-data`, `instance-id: workstation-${distro}\n`);
  await Bun.write(`${seed}/user-data`, `#cloud-config\nusers:\n  - name: root\n    ssh_authorized_keys:\n      - ${publicKey()}\n`);
  await startVm("-cdrom", iso,
    "-drive", `if=none,id=seed,format=raw,snapshot=on,file.driver=vvfat,file.dir=${seed},file.label=CIDATA`,
    "-device", "ide-hd,drive=seed");
  console.log(`booting the ISO, waiting for SSH on port ${port}`);
  if (!(await waitFor(300, () => succeeds($`${sshLive} true`)))) die("no SSH into the live ISO after 5 minutes");

  const upload = (name: string, content: Uint8Array) => $`${sshLive} ${`cat > /root/${name}`} < ${Buffer.from(content)}`;
  await upload("user_configuration.json", Buffer.from(JSON.stringify(await archinstallConfig())));
  await upload("user_credentials.json", await Bun.file(`${import.meta.dir}/archinstall/user_credentials.json`).bytes());
  const version = (await $`${sshLive} ${'pacman -Q archinstall 2>/dev/null | cut -d" " -f2'}`.text()).trim();
  const log = file("install.log");
  console.log(`running archinstall ${version}, output in ${log}`);
  const output = openSync(log, "w");
  const archinstall = Bun.spawn([...sshLive, "archinstall --config /root/user_configuration.json --creds /root/user_credentials.json --silent"],
    { stdio: ["ignore", output, output] });
  if (await archinstall.exited !== 0) die(`archinstall failed, see ${log} (live ISO still running)`);
  await $`${sshLive} poweroff`.nothrow().quiet();
  await waitPoweredOff(60);
}

async function powerOff(): Promise<void> {
  await $`${sshGuest} sudo systemctl poweroff`.nothrow().quiet();
  await waitPoweredOff(120);
}

async function installWorkstation(): Promise<void> {
  await sync();
  const log = file("workstation.log");
  console.log(`running install.sh, output in ${log}`);
  const output = openSync(log, "w");
  const run = Bun.spawn([...sshGuest, "~/.local/share/workstation/install.sh"], { stdio: ["ignore", output, output] });
  if (await run.exited !== 0) die(`install.sh failed, see ${log} (VM still running)`);
}

/** The old image stays until the new one has booted into a working session */
async function install(): Promise<void> {
  mustBeDown();
  await installDistro();
  await boot();
  await installWorkstation();
  await powerOff();
  await boot();
  if (!(await waitFor(90, () => succeeds($`${sshGuest} ${"hyprctl -i 0 version && systemctl --user is-active quickshell"}`)))) {
    die(`no desktop after the reboot, see test/vm ${distro} shot (VM still running)`);
  }
  const state = await readInstallState();
  // Only makes the image bigger: downloads and package builds. btrfs trims deleted files after a commit, hence sync
  await $`${sshGuest} ${"sudo find /var/cache/pacman/pkg -mindepth 1 -delete; rm -rf ~/.cache/paru; sync; sudo fstrim /"}`;
  await powerOff();

  rmSync(image.tpm, { recursive: true, force: true });
  for (const part of ["tpm", "vars", "disk"] as const) renameSync(layer[part], image[part]);
  writeFileSync(image.installed, state);
  console.log(`system image ready (${(statSync(image.disk).blocks * 512 / 2 ** 30).toFixed(1)} GiB): test/vm ${distro} up`);
}

async function refresh(): Promise<void> {
  const state = readText(image.installed);
  const ageDays = existsSync(image.disk) && state !== "" ? (Date.now() - statSync(image.installed).mtimeMs) / 86_400_000 : Infinity;
  const changed = state === "" ? [] : await changedSince(state);
  if (ageDays < maxImageDays && changed.length === 0) {
    console.log("system image is up to date");
    return;
  }
  console.log(`rebuilding the system image: ${ageDays === Infinity ? "none yet" : `${ageDays.toFixed(1)} days old, ${changed.length} files changed`}`);
  await install();
}

// Commands

async function up(): Promise<void> {
  if (isRunning()) {
    console.log(`${distro} already running (ssh port ${port})`);
    return printInstallAge(await readInstallState());
  }
  if (existsSync(layer.disk)) {
    console.log("continuing the layer of the last run, test/vm down first for a clean one");
  } else {
    if (!existsSync(image.disk)) die(`no system image, run: test/vm ${distro} install`);
    copyFileSync(image.vars, layer.vars);
    cpSync(image.tpm, layer.tpm, { recursive: true });
    await $`qemu-img create -q -f qcow2 -b ${image.disk} -F qcow2 ${layer.disk}`;
  }
  await boot();
  console.log(`up: test/vm ${distro} ssh`);
  await printInstallAge(await readInstallState());
}

async function shot(): Promise<void> {
  const image = resolve(args[0] ?? file("png"));
  rmSync(image, { force: true });
  await withQmp((qmp) => qmp.run({ execute: "screendump", arguments: { filename: image, format: "png" } }));
  if (!statSync(image, { throwIfNoEntry: false })?.size) die("screendump failed");
  console.log(image);
}

async function down(): Promise<void> {
  if (isRunning()) await quit();
  discardLayer();
  console.log(`${distro} down, layer gone`);
}

async function status(): Promise<void> {
  const running = isRunning();
  console.log(running ? `${distro} running (pid ${readText(pidFile)}, ssh port ${port})` : `${distro} down`);
  if (!running && existsSync(layer.disk)) console.log("a layer of the last run is left: up continues it, down removes it");
  await printInstallAge(running ? await readInstallState() : readText(image.installed));
}

const commands: Record<string, () => Promise<void>> = {
  install,
  refresh,
  up,
  ssh: async () => {
    const ssh = Bun.spawn([...sshGuest, ...args], { stdio: ["inherit", "inherit", "inherit"] });
    process.exit(await ssh.exited);
  },
  sync: async () => {
    await sync();
    await printInstallAge(await readInstallState());
  },
  shot,
  key: () => withQmp(async (qmp) => {
    for (const combo of args) await pressKeys(qmp, combo);
  }),
  type: () => withQmp((qmp) => typeText(qmp, args.join(" "))),
  mouse: () => withQmp((qmp) => moveMouse(qmp, parseMouse(args))),
  down,
  status,
};

const action = commands[command] ?? die(`unknown command '${command}'`);
try {
  await action();
} catch (error) {
  die((error as Error).message);
}
