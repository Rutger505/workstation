import { readdirSync } from "node:fs";
import { $ } from "bun";

export default async function defaultBrowser(): Promise<void> {
  // zen.desktop on Arch, zen-browser.desktop on Fedora
  const desktop = readdirSync("/usr/share/applications").find((name) => /^zen.*\.desktop$/.test(name));
  if (!desktop) throw new Error("Zen has no desktop file in /usr/share/applications");
  await $`xdg-mime default ${desktop} text/html x-scheme-handler/http x-scheme-handler/https`;
}
