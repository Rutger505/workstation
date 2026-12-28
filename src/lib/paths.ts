import { resolve } from "node:path";

export const home = process.env.HOME!;
export const configDir = process.env.XDG_CONFIG_HOME || `${home}/.config`;
export const dataDir = process.env.XDG_DATA_HOME || `${home}/.local/share`;
export const stateDir = process.env.XDG_STATE_HOME || `${home}/.local/state`;
export const runtimeDir = process.env.XDG_RUNTIME_DIR || "/tmp";
export const repo = resolve(import.meta.dir, "../..");
