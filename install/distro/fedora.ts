import { $ } from "bun";
import { run } from "../../src/lib/shell.ts";
import { writeSystemFile } from "../lib/files.ts";

const coprs = [
  "sdegler/hyprland",
  "sneexy/zen-browser",
  "scottames/ghostty",
  "brycensranch/gpu-screen-recorder-git",
  "mineiro/utility-belt",
  "atim/starship",
  "lihaohong/yazi",
  "lizardbyte/stable",
  "zeno/scrcpy",
  "sunwire/envycontrol",
  "g3tchoo/prismlauncher",
  "errornointernet/quickshell",
];

const vscodeRepo = `[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
`;

export async function setupRepos(): Promise<void> {
  const release = (await $`rpm -E %fedora`.text()).trim();
  const rpmfusion = ["free", "nonfree"].map((kind) =>
    `https://mirrors.rpmfusion.org/${kind}/fedora/rpmfusion-${kind}-release-${release}.noarch.rpm`);
  await run`sudo dnf install -y dnf5-plugins`;
  await run`sudo dnf install -y ${rpmfusion}`;
  await run`sudo dnf install -y https://download.onlyoffice.com/repo/centos/main/noarch/onlyoffice-repo.noarch.rpm`;
  await writeSystemFile("/etc/yum.repos.d/vscode.repo", vscodeRepo);
  for (const copr of coprs) await run`sudo dnf copr enable -y ${copr}`;
  // RPM Fusion's ffmpeg conflicts with Fedora's ffmpeg-free libs, which a plain install doesn't replace
  await run`sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing`;
}

export async function installPackages(packages: string[]): Promise<void> {
  await run`sudo dnf install -y ${packages}`;
}

export async function removePackages(packages: string[]): Promise<void> {
  // Exits with the number of packages that aren't installed
  const names = (await $`rpm -q --qf ${"%{NAME}\\n"} ${packages}`.quiet().nothrow()).stdout.toString().split("\n");
  const installed = packages.filter((name) => names.includes(name));
  if (installed.length > 0) await run`sudo dnf remove -y ${installed}`;
}
