/**
 * Held until this process ends, whatever ends it: an abstract socket the kernel drops with the process.
 * False when another process holds it.
 */
export function tryLock(name: string): boolean {
  try {
    Bun.listen({ unix: `\0${name}-${process.getuid!()}`, socket: { data() {} } }).unref();
    return true;
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === "EADDRINUSE") return false;
    throw error;
  }
}
