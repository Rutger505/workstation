import { configDir } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";
import { isLaptop } from "../../src/lib/machine.ts";
import { todo } from "../lib/todo.ts";

const wanted = {
  turn_on_replay_automatically_mode: "turn_on_at_system_startup",
  // Folders for everything, not only games: workstation-clip-share only looks for clips in subfolders
  organize_into_folders: "yes",
};

function hasWanted(config: string): boolean {
  try {
    const { replay } = JSON.parse(config);
    return Object.entries(wanted).every(([key, value]) => replay?.[key] === value);
  } catch {
    return false;
  }
}

export default async function gsrUi(): Promise<void> {
  if (isLaptop()) return;

  const path = `${configDir}/gpu-screen-recorder/config_ui`;
  const config = readText(path);
  if (config === "") {
    await Bun.write(path, `${JSON.stringify({ replay: wanted }, null, 2)}\n`);
  } else if (!hasWanted(config)) {
    todo("GPU Screen Recorder: in its replay settings (Super+Shift+C) turn on replay when the program starts and save clips in folders for everything, not only games. Super+C needs both.");
  }
}
