import { userInfo } from "node:os";
import { $ } from "bun";
import { writeSystemFile } from "../lib/files.ts";

export default async function login(): Promise<void> {
  const { username, shell } = userInfo();
  if (shell !== "/usr/bin/zsh") await $`sudo chsh -s /usr/bin/zsh ${username}`;

  // Autologin only once per boot: after a logout or a Hyprland crash tty1 asks for the password.
  // chvt: a failed hibernate resume can leave another VT in front, and uwsm only starts from the foreground one
  await writeSystemFile("/etc/systemd/system/getty@tty1.service.d/autologin.conf", `[Service]
ExecStart=
ExecStart=-/bin/sh -c 'mkdir /run/workstation-autologin 2>/dev/null && { chvt 1; exec agetty --autologin ${username} --noreset --noclear - "$$TERM"; }; exec agetty --noreset --noclear - "$$TERM"'
`);
}
