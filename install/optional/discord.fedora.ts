import { configDir } from "../../src/lib/paths.ts";
import { readText } from "../../src/lib/files.ts";

// Discord rewrites this file all the time, so only our key gets set in place instead of stowing the whole file.
// Without it a Discord update asks for a deb or tarball and locks Discord until the package catches up.
export default async function discord(): Promise<void> {
  const path = `${configDir}/discord/settings.json`;
  const settings = JSON.parse(readText(path) || "{}");
  await Bun.write(path, `${JSON.stringify({ ...settings, SKIP_HOST_UPDATE: true }, null, 2)}\n`);
}
