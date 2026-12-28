/**
 * Puts data on the clipboard. Not with $: that waits until nothing has its output open any more, and wl-copy
 * stays in the background with it until something else is copied.
 */
export async function copy(data: string | Uint8Array, ...options: string[]): Promise<void> {
  const exitCode = await Bun.spawn(["wl-copy", ...options], {
    stdin: typeof data === "string" ? Buffer.from(data) : data,
    stdout: "ignore",
    stderr: "inherit",
  }).exited;
  if (exitCode !== 0) throw new Error(`wl-copy failed (exit ${exitCode})`);
}
