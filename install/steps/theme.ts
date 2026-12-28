import { $ } from "bun";
import { home, repo } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";
import { isLaptop } from "../../src/lib/machine.ts";

const btopConfig = `${home}/.config/btop/btop.conf`;

export default async function theme(): Promise<void> {
  await $`${repo}/bin/workstation-theme`;

  const settings = {
    "color-scheme": "prefer-dark",
    // GTK 3 only ships Adwaita-dark with gnome-themes-extra, unknown names fall back to light Adwaita; dark comes from gtk-3.0/settings.ini
    "gtk-theme": "Adwaita",
    "cursor-theme": "Adwaita",
    "cursor-size": "24",
    "monospace-font-name": "JetBrainsMonoNL Nerd Font 11",
    // 1080p on 24" is less dense than on the laptop. 10/11 keeps the 11pt interface font at a whole point size
    ...(isLaptop() ? {} : { "text-scaling-factor": "0.9091" }),
  };
  for (const [key, value] of Object.entries(settings)) {
    await $`gsettings set org.gnome.desktop.interface ${key} ${value}`;
  }

  const config = readText(btopConfig);
  const colorTheme = 'color_theme = "workstation"';
  await Bun.write(btopConfig, /^color_theme/m.test(config)
    ? `${config.replace(/^color_theme.*$/gm, colorTheme)}\n`
    : `${config}\n${colorTheme}\n`.trimStart());
}
