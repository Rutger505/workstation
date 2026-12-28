#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Ctrl+R: record a region (click an output for all of it), again to stop.
// A unit of its own: the GSR replay also runs gpu-screen-recorder, so no pkill.
import { mkdirSync } from "node:fs";
import { $ } from "bun";
import { timestamp } from "../lib/files.ts";
import { home, repo } from "../lib/paths.ts";
import { output, succeeds } from "../lib/shell.ts";

const unit = "workstation-record";

async function start(): Promise<void> {
  const region = await output($`slurp -o -f ${"%wx%h+%x+%y"}`);
  if (region === "") return;
  mkdirSync(`${home}/Videos`, { recursive: true });
  const file = `${home}/Videos/recording-${timestamp()}.mp4`;
  const onStop = `ExecStopPost="${repo}/bin/workstation-record" --stopped "${file}"`;
  await $`systemd-run --user --quiet --collect --unit ${unit} -p KillSignal=SIGINT -p ${onStop} gpu-screen-recorder -w ${region} -f 60 -a default_output -fallback-cpu-encoding yes -o ${file}`;
}

if (process.argv[2] === "--stopped") {
  // The unit's ExecStopPost; gsr finishes the file on SIGINT and exits cleanly
  if (process.env.SERVICE_RESULT === "success") {
    await $`notify-send ${"Recording saved"} ${process.argv[3]!}`;
  } else {
    await $`notify-send -u critical ${"Recording failed"} ${`journalctl --user -u ${unit}`}`;
  }
} else if (await succeeds($`systemctl --user -q is-active ${unit}`)) {
  await $`systemctl --user stop ${unit}`;
} else {
  await start();
}
