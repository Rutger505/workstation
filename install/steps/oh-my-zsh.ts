import { existsSync } from "node:fs";
import { dataDir } from "../../src/lib/paths.ts";
import { run } from "../../src/lib/shell.ts";

export default async function ohMyZsh(): Promise<void> {
  const omz = `${dataDir}/oh-my-zsh`;
  const clones = {
    "https://github.com/ohmyzsh/ohmyzsh.git": omz,
    "https://github.com/zsh-users/zsh-autosuggestions.git": `${omz}/custom/plugins/zsh-autosuggestions`,
    "https://github.com/zsh-users/zsh-syntax-highlighting.git": `${omz}/custom/plugins/zsh-syntax-highlighting`,
  };
  for (const [url, dir] of Object.entries(clones)) {
    if (!existsSync(dir)) await run`git clone ${url} ${dir}`;
  }
}
