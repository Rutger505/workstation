import { $ } from "bun";
import { run, succeeds } from "../../src/lib/shell.ts";

export default async function rust(): Promise<void> {
  if (!(await succeeds($`rustup default`))) await run`rustup default stable`;
}
