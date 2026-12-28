import { readText } from "../../src/lib/files.ts";

// Cargo config instead of RUSTC_WRAPPER: the env var would break cargo before sccache is installed
export default async function sccache(): Promise<void> {
  const path = `${process.env.CARGO_HOME}/config.toml`;
  const config = readText(path);
  if (/^rustc-wrapper/m.test(config)) return;
  const wrapper = 'rustc-wrapper = "sccache"';
  await Bun.write(path, /^\[build\]/m.test(config)
    ? `${config.replace(/^\[build\].*$/m, (line) => `${line}\n${wrapper}`)}\n`
    : `${config}\n[build]\n${wrapper}\n`);
}
