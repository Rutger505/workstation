import { existsSync, mkdirSync } from "node:fs";
import { $ } from "bun";
import { configDir, home } from "../../src/lib/paths.ts";
import { run, succeeds } from "../../src/lib/shell.ts";
import { hasDisplay } from "../lib/session.ts";
import { todo } from "../lib/todo.ts";

const nextStep = "Check the plan with 'onedrive --sync --dry-run --verbose', then run 'systemctl --user enable --now onedrive'";

export default async function onedrive(): Promise<void> {
  mkdirSync(`${home}/Documents/School`, { recursive: true });

  if (!existsSync(`${configDir}/onedrive/refresh_token`)) {
    // The sign-in wants the redirect URL from a browser pasted back, which a TTY after a fresh install can't do
    if (!hasDisplay) {
      console.log("OneDrive: no graphical session, skipping the sign-in");
      todo(`OneDrive: from the desktop, rerun install.sh (or run 'onedrive') to sign in. ${nextStep}`);
      return;
    }
    await run`onedrive`;
  }

  if (!(await succeeds($`systemctl --user is-enabled --quiet onedrive`))) {
    todo(`OneDrive: ${nextStep}`);
  } else if (await succeeds($`systemctl --user is-failed --quiet onedrive`)) {
    todo("OneDrive: the service failed and nothing syncs, see 'journalctl --user -u onedrive'. If it asks for a resync: check the plan with 'onedrive --sync --resync --dry-run --verbose', run 'onedrive --sync --resync', then 'systemctl --user restart onedrive'");
  }
}
