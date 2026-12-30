import { existsSync } from "node:fs";
import { dataDir } from "../../src/lib/paths.ts";
import { download } from "../lib/fetch.ts";

// nvim ships only the English spell file; without this it asks to download Dutch on every start
export default async function spellFile(): Promise<void> {
  const file = `${dataDir}/nvim/site/spell/nl.utf-8.spl`;
  if (!existsSync(file)) await download("https://ftp.nluug.nl/pub/vim/runtime/spell/nl.utf-8.spl", file);
}
