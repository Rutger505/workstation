import { configDir, home } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";
import { isLaptop } from "../../src/lib/machine.ts";
import { fetchKey } from "../lib/fetch.ts";
import { todo } from "../lib/todo.ts";

export default async function gaming(): Promise<void> {
  await fetchKey("Clip sharing (Super+C)", ".config/clips-upload/env", `${configDir}/clips-upload/env`);
  if (isLaptop()) return;

  // Epic only starts hidden in the tray with its own start on boot setting on
  if (!/"startOnBoot": *true/.test(readText(`${home}/.local/share/com.epicgames.eglv2/settings/app-settings.json`))) {
    todo("Epic Games: sign in and turn on start on boot in its settings (keep minimize to tray on), so it starts hidden in the tray.");
  }
}
