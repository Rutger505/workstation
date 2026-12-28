import { $ } from "bun";
import { succeeds } from "./shell.ts";

export const idleInhibitUnit = "workstation-idle-inhibit";

export const idleInhibited = (): Promise<boolean> => succeeds($`systemctl --user -q is-active ${idleInhibitUnit}`);
