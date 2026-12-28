import { $ } from "bun";
import { succeeds } from "../../src/lib/shell.ts";
import { addToGroup } from "../lib/groups.ts";
import { enable } from "../lib/units.ts";

export default async function docker(): Promise<void> {
  if (!(await succeeds($`getent group docker`))) await $`sudo groupadd docker`;
  await addToGroup("docker");
  enable("docker.socket");
}
