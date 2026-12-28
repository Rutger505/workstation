import { configDir } from "../../src/lib/paths.ts";
import { run } from "../../src/lib/shell.ts";
import { fetchKey, fetchRelease } from "../lib/fetch.ts";

export default async function fastify(): Promise<void> {
  const binary = `${process.env.CARGO_HOME}/bin/fastify`;
  // Later updates go through fastify-update.service
  await fetchRelease("Rutger505/fastify", "fastify", binary);
  await run`${binary} setup`;
  // Without this key fastify uploads no logs
  await fetchKey("fastify log uploads", ".config/fastui-logs/env", `${configDir}/fastui-logs/env`);
}
