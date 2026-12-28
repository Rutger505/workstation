import { existsSync } from "node:fs";
import { dataDir } from "../../src/lib/paths.ts";
import { run } from "../../src/lib/shell.ts";
import { enableUser } from "../lib/units.ts";

export default async function tmux(): Promise<void> {
  const tpm = `${dataDir}/tmux/plugins/tpm`;
  if (!existsSync(tpm)) await run`git clone https://github.com/tmux-plugins/tpm ${tpm}`;
  await run`${tpm}/bin/install_plugins`;
  enableUser("tmux.service");
}
