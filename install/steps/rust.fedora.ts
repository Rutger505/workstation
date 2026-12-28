import { existsSync } from "node:fs";
import { run } from "../../src/lib/shell.ts";

// Fedora's rustup only ships rustup-init
export default async function rust(): Promise<void> {
  if (!existsSync(`${process.env.CARGO_HOME}/bin/rustup`)) {
    await run`rustup-init -y --no-modify-path --default-toolchain stable`;
  }
}
