import { existsSync, readdirSync } from "node:fs";
import { $ } from "bun";
import { configDir, dataDir, home, repo } from "../src/lib/paths.ts";
import { readText } from "../src/lib/files.ts";
import { run } from "../src/lib/shell.ts";
import { distroId, installPackages, removePackages, setupRepos } from "./lib/distro.ts";
import { writeSystemFile } from "./lib/files.ts";
import { installedManifest, manifest } from "./lib/manifest.ts";
import { printTodo } from "./lib/todo.ts";
import { enableUnits } from "./lib/units.ts";

const install = `${repo}/install`;
const optionalFile = `${configDir}/workstation/optional-packages.conf`;

// environment.d only applies after the reboot
process.env.CARGO_HOME = `${dataDir}/cargo`;
process.env.RUSTUP_HOME = `${dataDir}/rustup`;

/** foo.lst and foo.ts run everywhere, foo.<distro>.lst/.ts only on that distro */
function filesForThisDistro(dir: string, extension: string): string[] {
  return readdirSync(`${install}/${dir}`).sort()
    .filter((file) => file.endsWith(extension))
    .filter((file) => {
      const [, suffix] = file.slice(0, -extension.length).split(".");
      return suffix === undefined || suffix === distroId;
    })
    .map((file) => `${install}/${dir}/${file}`);
}

const groupOf = (path: string): string => path.split("/").at(-1)!.split(".")[0]!;

async function selectOptionalGroups(): Promise<string[]> {
  const saved = readText(optionalFile).split("\n").filter(Boolean);
  // Without a terminal (e.g. over ssh in test/vm) keep the saved choice, none on the first run
  if (!process.stdin.isTTY) return saved;

  const available = [...filesForThisDistro("optional", ".lst"), ...filesForThisDistro("optional", ".ts")].map(groupOf);
  const groups = [...new Set(available)].sort();
  const preselect = groups.flatMap((group, index) => saved.includes(group) ? [`pos(${index + 1})+toggle+`] : []).join("");
  // fzf returns the item under the cursor when nothing is marked, so an empty selection needs become(true)
  const fzf = Bun.spawn([
    "fzf", "--multi", "--prompt=Optional packages: ",
    "--header=SPACE to toggle, ENTER to confirm",
    "--bind", `load:${preselect}first`,
    "--bind", "j:down,k:up,ctrl-a:select-all,ctrl-d:deselect-all,space:toggle",
    "--bind", 'enter:transform:[ "$FZF_SELECT_COUNT" -eq 0 ] && echo "become(true)" || echo accept',
    "--preview", "cat optional/{}.* 2>/dev/null | head -n 50",
  ], { cwd: install, stdin: Buffer.from(groups.join("\n")), stdout: "pipe", stderr: "inherit" });
  const selected = (await new Response(fzf.stdout).text()).split("\n").filter(Boolean);
  if ((await fzf.exited) !== 0) process.exit(fzf.exitCode ?? 1);
  await Bun.write(optionalFile, selected.map((group) => `${group}\n`).join(""));
  return selected;
}

async function linkConfigs(): Promise<void> {
  // Missing directories get folded into a symlink to the repo, and apps write keys, credentials and unit links into these
  const dirs = [".ssh", ".claude", ".local/bin", ".local/share/applications", ".config/systemd/user"];
  await run`mkdir -p -m 700 ${dirs.map((dir) => `${home}/${dir}`)}`;
  await $`${repo}/bin/workstation-stow`;
}

async function readPackages(paths: string[]): Promise<string[]> {
  const texts = await Promise.all(paths.map((path) => Bun.file(path).text()));
  return texts.join("\n").split("\n").map((line) => line.replace(/#.*/, "").trim()).filter(Boolean);
}

/** Files outside $HOME, which stow can't link: copied, so a file deleted from system/ stays on the machine */
async function installSystemFiles(): Promise<void> {
  const files = readdirSync(`${repo}/system`, { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile());
  for (const entry of files) {
    const source = `${entry.parentPath}/${entry.name}`;
    const file = Bun.file(source);
    const executable = ((await file.stat()).mode & 0o100) !== 0;
    await writeSystemFile(source.slice(`${repo}/system`.length), await file.bytes(), executable ? 0o755 : 0o644);
  }
}

async function runStep(path: string): Promise<void> {
  const name = path.slice(install.length + 1).replace(/^steps\//, "").replace(/\.ts$/, "");
  console.log(`Running ${name}`);
  const start = performance.now();
  const step = await import(path) as { default: () => void | Promise<void> };
  await step.default();
  const seconds = (performance.now() - start) / 1000;
  if (seconds >= 1) console.log(`${name} took ${seconds.toFixed(1)}s`);
}

const start = performance.now();
await setupRepos();
const needed = ["fzf", "stow", "git"];
if (!needed.every((tool) => Bun.which(tool))) await installPackages(needed);
await linkConfigs();
const groups = await selectOptionalGroups();

const packageLists = [`${install}/packages.lst`, `${install}/packages.${distroId}.lst`];
const removedLists = [`${install}/packages-removed.lst`, `${install}/packages-removed.${distroId}.lst`].filter((path) => existsSync(path));
const optional = (extension: string) => filesForThisDistro("optional", extension).filter((path) => groups.includes(groupOf(path)));

await installPackages(await readPackages([...packageLists, ...optional(".lst")]));
await removePackages(await readPackages(removedLists));
// Units enabled from removed packages leave dangling links
await $`find ${home}/.config/systemd/user -path ${"*.wants/*"} -xtype l -delete`;
await $`sudo find /etc/systemd/system -xtype l -delete`;

await installSystemFiles();
// udev reads only the compiled hwdb.bin, not the files in hwdb.d
await $`sudo systemd-hwdb update`;

try {
  for (const path of [...filesForThisDistro("steps", ".ts"), ...optional(".ts")]) await runStep(path);
} finally {
  await enableUnits();
}

// What this machine was installed from, test/vm compares it with the working tree
await Bun.write(installedManifest, await manifest());

printTodo();
console.log(`Done in ${((performance.now() - start) / 1000).toFixed(1)}s. Reboot to start the session.`);
