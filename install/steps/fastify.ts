import { run } from "../../src/lib/shell.ts";
import { fetchRelease } from "../lib/fetch.ts";

export default async function fastify(): Promise<void> {
  const binary = `${process.env.CARGO_HOME}/bin/fastify`;
  // Later updates go through fastify-update.service
  await fetchRelease("Rutger505/fastify", "fastify", binary);
  await run`${binary} setup`;
}
