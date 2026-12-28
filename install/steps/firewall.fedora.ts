import { run } from "../../src/lib/shell.ts";

// ufw (firewall.ts, after this one) replaces it, two firewalls would fight over the rules
export default async function firewalld(): Promise<void> {
  await run`sudo dnf remove -y firewalld`;
}
