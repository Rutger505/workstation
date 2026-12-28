import { enable } from "../lib/units.ts";

// Deletes the modules kernel-modules-hook kept for the previous kernel
export default (): void => enable("linux-modules-cleanup.service");
