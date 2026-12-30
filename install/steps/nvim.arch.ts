import { dataDir } from "../../src/lib/paths.ts";
import { run } from "../../src/lib/shell.ts";

// nvim ships only the English spell file; without this it asks to download Dutch on every start.
// vim-spell-nl installs it for Vim, lazy.nvim drops that directory from the runtimepath
export default async function spellFile(): Promise<void> {
  const dir = `${dataDir}/nvim/site/spell`;
  await run`mkdir -p ${dir}`;
  await run`ln -sfn /usr/share/vim/vimfiles/spell/nl.utf-8.spl ${dir}/nl.utf-8.spl`;
}
