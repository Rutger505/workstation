#!/usr/bin/env -S bun --no-env-file --config=/dev/null
// Super+Esc: Lock is first, so Super+Esc, Enter locks
import { $ } from "bun";
import { isLaptop } from "../lib/machine.ts";
import { menu } from "../lib/menu.ts";

const actions: Record<string, () => Promise<unknown>> = {
  Lock: async () => await $`loginctl lock-session`,
  Suspend: async () => await $`systemctl ${isLaptop() ? "suspend-then-hibernate" : "suspend"}`,
  Reboot: async () => await $`systemctl reboot`,
  Shutdown: async () => await $`systemctl poweroff`,
  Logout: async () => await $`uwsm stop`,
};

await actions[await menu(Object.keys(actions)) ?? ""]?.();
