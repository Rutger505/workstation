import { $ } from "bun";

export async function succeeds(command: $.ShellPromise): Promise<boolean> {
  return (await command.quiet().nothrow()).exitCode === 0;
}

/** Trimmed stdout, "" when the command fails */
export async function output(command: $.ShellPromise): Promise<string> {
  const result = await command.quiet().nothrow();
  return result.exitCode === 0 ? result.stdout.toString().trim() : "";
}

export function die(message: string, code = 1): never {
  console.error(message);
  process.exit(code);
}

/**
 * Starts a graphical app that outlives this process. Not process.execve: Bun ignores SIGPIPE, and an ignored signal
 * survives exec, which would break pipes in every shell started from the app.
 */
export function launchApp(...command: string[]): void {
  Bun.spawn(["uwsm", "app", "--", ...command], { detached: true, stdio: ["ignore", "inherit", "inherit"] }).unref();
}

/**
 * Like $, on this terminal: $ puts a pipe in between, which costs pacman its progress bars and interactive programs
 * their prompts. Words are split on whitespace, interpolated values stay whole, arrays become separate arguments.
 */
export async function run(strings: TemplateStringsArray, ...values: (string | string[])[]): Promise<void> {
  const command: string[] = [];
  let word: string | null = null;
  const flush = () => {
    if (word !== null) command.push(word);
    word = null;
  };
  strings.forEach((text, index) => {
    text.split(/(\s+)/).forEach((part) => {
      if (/^\s+$/.test(part)) flush();
      else if (part !== "") word = (word ?? "") + part;
    });
    const value = values[index];
    if (Array.isArray(value)) {
      flush();
      command.push(...value);
    } else if (value !== undefined) {
      word = (word ?? "") + value;
    }
  });
  flush();
  const exitCode = await Bun.spawn(command, { env: process.env, stdio: ["inherit", "inherit", "inherit"] }).exited;
  if (exitCode !== 0) throw new Error(`${command.slice(0, 4).join(" ")} failed (exit ${exitCode})`);
}
