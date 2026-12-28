import { run } from "../../src/lib/shell.ts";

// Own patched kdeconnect build instead of Arch's package, which an upgrade would silently swap for the unpatched one.
// Writes and enables its app unit + D-Bus activation file, removes Arch's kdeconnect; a no-op while current.
export default async function kdeconnect(): Promise<void> {
  await run`${process.env.CARGO_HOME!}/bin/workstation-connect kdeconnect build`;
}
