import { repo } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";
import { die } from "../../src/lib/shell.ts";

export interface Distro {
  setupRepos(): Promise<void>;
  installPackages(packages: string[]): Promise<void>;
  removePackages(packages: string[]): Promise<void>;
}

export const distroId = readText("/etc/os-release").match(/^ID="?([^"\n]+)"?$/m)?.[1] ?? "unknown";

const module = `${repo}/install/distro/${distroId}.ts`;
if (!(await Bun.file(module).exists())) die(`Unsupported distro: ${distroId}`);

export const { setupRepos, installPackages, removePackages } = (await import(module)) as Distro;
