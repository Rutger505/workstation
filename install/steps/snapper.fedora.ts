import { installFile } from "../lib/files.ts";

// Pre/post snapshots around every dnf transaction, like snap-pac: dnf5's actions plugin with the snapper example
// from libdnf5-actions(8), plus cleanup "number" so snapper.ts's NUMBER_LIMIT rotates them
export default async function dnfSnapshots(): Promise<void> {
  await installFile("snapper/dnf.actions", "/etc/dnf/libdnf5-plugins/actions.d/snapper.actions");
}
