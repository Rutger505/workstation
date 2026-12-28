import { $ } from "bun";

export default async function sudoRs(): Promise<void> {
  // Linking sudo-rs while it can't parse sudoers would leave no working sudo at all
  const check = await $`sudo visudo-rs -c`.nothrow().quiet();
  if (check.exitCode !== 0) {
    console.error(`${check.stderr}sudo-rs can't parse sudoers, not linking it`);
    return;
  }
  // /usr/local/bin shadows /usr/bin, and sudo-rs picks its mode from argv[0]. Fedora's sudo-rs has no sudoedit-rs.
  await $`sudo ln -sf /usr/bin/sudo-rs /usr/local/bin/sudo`;
  await $`sudo ln -sf /usr/bin/visudo-rs /usr/local/bin/visudo`;
}
