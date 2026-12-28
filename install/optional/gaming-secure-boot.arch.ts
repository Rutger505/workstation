import { existsSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { $ } from "bun";
import { configDir, repo } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";
import { run, succeeds } from "../../src/lib/shell.ts";
import { appendSystemFile, installFile, writeSystemFile } from "../lib/files.ts";

const omarchyKey = "40DFB630FF42BCFFB047046CF0134EE680CAC571";
const ca = `${repo}/install/files/gaming-secure-boot/omarchy-secure-boot-ca.der`;
const keys = "/var/lib/sbctl/keys";
const efivars = "/sys/firmware/efi/efivars";
const dbVar = `${efivars}/db-d719b2cb-3d3a-4596-a3bc-dad00e67656f`;
const setupModeVar = `${efivars}/SetupMode-8be4df61-93ca-11d2-aa0d-00e098032b8c`;
// bootctl prefers the .signed loader, but update skips an unsigned one of the same version
const loaders = ["/boot/EFI/systemd/systemd-bootx64.efi", "/boot/EFI/BOOT/BOOTX64.EFI"];

async function addOmarchyRepo(): Promise<void> {
  // After the Arch repos and chaotic-aur, so those win for every package they share with Omarchy's repo
  if (/^\[omarchy\]/m.test(readText("/etc/pacman.conf"))) return;
  // An email: pacman-key looks it up in Omarchy's Web Key Directory
  await run`sudo pacman-key --recv-keys pkgs@omarchy.org`;
  // Fails unless WKD served exactly this key
  await run`sudo pacman-key --lsign-key ${omarchyKey}`;
  await appendSystemFile("/etc/pacman.conf", "\n[omarchy]\nServer = https://pkgs.omarchy.org/stable/$arch\n");
}

async function verifyLoaders(): Promise<void> {
  const dir = mkdtempSync(`${tmpdir()}/workstation-secure-boot.`);
  try {
    const cert = `${dir}/ca.pem`;
    await $`openssl x509 -inform der -in ${ca} -out ${cert}`;
    const signed = (file: string) => succeeds($`sudo sbverify --cert ${cert} ${file}`);

    for (const loader of loaders) {
      if (await signed(loader)) continue;
      await $`sudo bootctl install`;
      break;
    }
    for (const file of [...loaders, "/boot/vmlinuz-linux-omarchy"]) {
      if (!(await signed(file))) throw new Error(`${file} doesn't verify against the Omarchy Secure Boot CA`);
    }
  } finally {
    rmSync(dir, { recursive: true });
  }
}

async function enrollKeys(): Promise<void> {
  const db = existsSync(dbVar) ? readFileSync(dbVar) : Buffer.alloc(0);
  const ownKey = Buffer.from(await $`sudo openssl x509 -in ${keys}/db/db.pem -outform der`.arrayBuffer());
  if (db.includes(ownKey) && db.includes(readFileSync(ca))) return;

  // The first 4 bytes are the variable's attributes
  if (readFileSync(setupModeVar)[4] === 1) {
    // Microsoft's CAs: option ROMs (GPU firmware) and Windows
    await $`sudo sbctl enroll-keys --microsoft --custom`;
  } else {
    console.error("gaming-secure-boot: Secure Boot keys not enrolled. Clear them in the firmware setup (Setup Mode), boot, rerun install.sh, then turn Secure Boot on.");
  }
}

// Easy Anti-Cheat Linux v2: a second boot entry with Omarchy's signed linux-omarchy behind its signed systemd-boot,
// Secure Boot on with own sbctl keys + Microsoft + Omarchy Root CA in db. The default entry stays Arch's linux, signed with the own key.
export default async function gamingSecureBoot(): Promise<void> {
  if (readText(`${configDir}/workstation/optional-packages.conf`).split("\n").includes("nvidia")) {
    throw new Error("gaming-secure-boot: NVIDIA isn't supported yet: linux-omarchy-nvidia-open needs an older nvidia-utils than Arch's, see https://github.com/Rutger505/workstation/issues/1");
  }

  await addOmarchyRepo();

  // mkinitcpio runs /etc/initcpio/post/sbctl instead of sbctl's own: a second signature would break Omarchy's single-signature kernel
  await installFile("gaming-secure-boot/mkinitcpio-post-sbctl", "/etc/initcpio/post/sbctl", 0o755);
  // AMD-Vi is on by default and amd_iommu has no "on"; BPF LSM is in linux-omarchy's CONFIG_LSM
  await writeSystemFile("/etc/kernel/cmdline-linux-omarchy", "lockdown=integrity iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1\n");

  // The repo was just added: its list is only fetched together with an upgrade
  if (!existsSync("/var/lib/pacman/sync/omarchy.db")) await run`sudo pacman -Syu --noconfirm`;
  await run`sudo pacman -S --needed --noconfirm omarchy-keyring linux-omarchy systemd-boot-omarchy-signed`;
  await verifyLoaders();

  await $`sudo sbctl create-keys`;
  await $`sudo install -Dm644 ${ca} ${keys}/custom/db/omarchy-secure-boot-ca.der`;
  // Tracked: sbctl's pacman hook re-signs it; mkinitcpio's post hook signs each new one, so snapshot copies are signed too
  await $`sudo sbctl sign -s /boot/vmlinuz-linux`;
  await $`sudo find /boot/snapshots -name vmlinuz-linux -exec sbctl sign ${"{}"} ${";"}`;
  await enrollKeys();

  await $`sudo /usr/local/bin/workstation-boot-sync`;
}
