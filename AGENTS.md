# workstation

Setup for my own Hyprland desktop on Arch and Fedora: packages, dotfiles linked with GNU Stow, and a few scripts.
Successor to dev-env (Omarchy), but without Omarchy: nothing may depend on Omarchy's scripts, defaults, themes or `OMARCHY_PATH`.
Don't port things from dev-env unless asked.

## Git workflow

Edit the live checkout (`~/.local/share/workstation`, on `main`) directly, no branch, no worktree, no PR.
Only commit when I ask for it: finish the change, tell me what you did, and leave it at that, so I can review it before it exists as a commit.
Run `workstation-stow` if stowed files were added or removed.
This overrides the global branch+PR rule for this repo.
One branch for both distros, never arch/fedora branches.

## Distros

`install.sh` reads `ID` from `/etc/os-release` and sources `install/distro/<id>.sh`, which defines `setup_repos`, `install_packages` and `remove_packages`.
Scripts see the distro in `$WORKSTATION_DISTRO`.
Arch leads: if Fedora blocks a feature, no hoops; build it for Arch and add it to the "Fedora support" issue (#12; edit its body, no comments).

- A file without a distro suffix runs everywhere: `packages.lst`, `install/foo.sh`, `optional/<group>.lst`.
- `<name>.arch.<ext>` / `<name>.fedora.<ext>` only on that distro.
  Use this when the package name or setup differs, instead of `if` blocks in shared scripts.
- A package goes in `packages.lst` only if the name is identical on both.
  Otherwise one line in `packages.arch.lst` and one in `packages.fedora.lst`.
- Arch: official repos, chaotic-aur, AUR via paru.
  Fedora: Fedora, RPM Fusion, COPRs listed in `install/distro/fedora.sh`.
  Not packaged anywhere: an install script.
- Configs (`.config/`) are shared.
  If a path or binary differs per distro, solve it in the install script (symlink, alternative), not with two config copies.

## Layout

- `install.sh`: the installer.
  Sets up repos, stows the configs, picks optional groups with fzf (without a terminal: keeps the saved choice), installs the lists, removes `packages-removed[.<distro>].lst`, copies `system/`, then runs `install/*.sh` and the chosen `install/optional/*.sh`.
  One run plus a reboot must give a finished machine.
- `install/distro/<id>.sh`: package manager layer.
- `install/packages*.lst`: packages every machine gets.
  One per line, `#` comments allowed.
- `install/packages-removed.lst`: packages the shell replaced, removed from machines that still have them (both distros, same names); `packages-removed.<distro>.lst` for one distro. Dropping a package from the lists doesn't uninstall it: add it here when something else takes over its job.
- `install/optional/<group>[.<distro>].lst` / `.sh`: optional groups.
  The group name is the file name without the distro suffix; `install/optional/<group>/`: files its script uses.
- `install/*.sh`: setup steps, run alphabetically after the packages are installed.
- `system/`: files for outside `$HOME` (mirrors `/`), copied as root by `install.sh`; removing one here doesn't remove it from machines. Files that need the user or machine (getty autologin, kernel cmdline) are written by their install script instead.
- `bin/`: on `PATH` (via `.config/shell/env.sh`, sourced by zsh and `.config/uwsm/env`), not stowed. Scripts are named `workstation-<thing>`, except `someclaw-thread` (name shared with dev-env and the Claude Code skill) and `cc-tokens` (shared with dev-env).
- `.config/hypr/`: Lua config; per-machine bits in `hosts/<hostname>.lua` (loaded if present), monitors and monitor-bound workspaces in `monitors.lua`.
- `.config/quickshell/`: the shell, one `qs` process (user unit `quickshell.service`, live-reloads on file changes): `shell.qml` root, one dir per component (`bar/`, `notifications/` (the notification server), `polkit/` (the polkit agent), `osd/` (volume/brightness, follows PipeWire and the backlight itself), `menu/` (dmenu-style picker), `keybinds/` (keyboard with the held combo's binds, opened by `hypr/keybinds.lua` after 1 s; the drawing is a US ANSI laptop in `Keybinds.qml`), `launcher/` (app launcher: desktop entries incl. `~/.local/share/applications`, fuzzy search, launches via `uwsm app --`), ...), `common/` (`Theme` singleton reads `~/.config/workstation/theme/quickshell.json` and follows its changes). The lock screen is a separate instance only alive while locked: `lock/` (`qs -p ~/.config/quickshell/lock`, started by hypridle's `lock_cmd`; `-c lock` doesn't work next to a root `shell.qml`), shares `common/` through the `lock/common` symlink (qs rejects imports outside the config dir), PAM service `system/etc/pam.d/workstation-lock`. Scripts and binds reach it via `qs ipc call <target> <function>` (`bar refresh <script>`, `notifications dismiss|dismissAll`, `launcher toggle`); scripts pick from a list with `workstation-menu` (dmenu: stdin lines, chosen line on stdout, exit 1 on cancel; items via a temp file, answer via a FIFO). `bin/workstation-*` status scripts print `{"text", "tooltip", "class"}` JSON (nothing = hidden), the bar renders it; `stream: true` in `bar/Status.qml`: the script keeps running, one JSON line per change.
- `theme/`: the only colors + wallpaper: palette `theme/colors` + `templates/` (`{{name}}` → hex without `#`) + `wallpaper.jpg`; `workstation-theme` renders them into `~/.config/workstation/theme/` (btop: `~/.config/btop/themes/workstation.theme`; wallpaper linked as `wallpaper`, shown by swaybg in user unit `wallpaper.service`, restarted if running), which the app configs include. Swap the theme: edit `theme/colors`, replace `theme/wallpaper.jpg`, run `workstation-theme`.
- `test/vm`: headless test VM (QEMU/KVM + OVMF, Hyprland on llvmpipe, virgl with `VM_GUI=1`), see README; `test/archinstall/`: its archinstall config.
- Everything else (`.config/`, `.claude/`, `.ssh/`, `.local/share/applications/`) is stowed into `$HOME`.
  Directories apps write into (`~/.ssh`, `~/.local/share/applications`, ...) are created by `install.sh` first, systemd drop-in dirs, `.config/onedrive` and `.config/gtk-3.0` are real dirs via `workstation-stow`: else stow folds them into a symlink to the repo.
  `.stow-local-ignore` lists what isn't.

## Rules

- Keep it minimal.
  No comments unless they explain a non-obvious why, no logging, no feature flags, no fallbacks for situations that can't happen on Arch or Fedora.
- Every install script must be safe to rerun.
- Install scripts can rely on the configs being stowed, but not on anything that only exists after a reboot or re-login.
  Enable user units without `--now`, the reboot starts them.
- Test on both distros before calling something done (VMs are fine).

## Commands

- `workstation-stow`: restow the configs, which also prunes links to deleted files.
  Add `--adopt` when stow reports conflicts with existing files, then check `git diff`.
  Skips the paths matching the regexes in `~/.config/workstation/stow-ignore` (untracked, per machine, one per line, e.g. `^\.claude/CLAUDE\.md`).
- `bash -n` and `shellcheck` (via `bunx shellcheck`) for scripts.
- `workstation-webapp-install NAME URL ICON_URL`: launcher entry opening URL in a Chromium app window.
- `workstation-tailscale-setup`: tailscaled + login + operator, for the optional groups that need the tailnet; they open ports with `ufw` on top of `install/firewall.sh` (deny incoming).
- Package names: check both distros (`pacman -Si` / aur.archlinux.org, packages.fedoraproject.org or `docker run --rm fedora dnf info <pkg>`).

## Test VM

- `test/vm arch|arch-luks install|up|ssh|sync|key|type|shot|down|save|restore|reset|status` (usage at the top of the script, README).
- Test a change: `sync` (working tree incl. uncommitted changes → guest `~/.local/share/workstation`), then `test/vm arch ssh '~/.local/share/workstation/install.sh'` (quote the `~`).
- Snapshots: `base` (fresh archinstall), `system` (`arch`: part 2 installed and booted once). Delete extra ones (`qemu-img snapshot -d`), host disk is tight. UEFI vars (`$VM_DIR/<distro>.vars.fd`) and TPM state (`$VM_DIR/<distro>.tpm`) aren't in snapshots: boot entries, enrolled keys and TPM contents added after `base` stay after `restore base`; `install` resets both.
- After part 2 Hyprland runs on tty1 via autologin (once per boot). Over ssh: `hyprctl -i 0 ...`; Lua dispatch syntax, e.g. `hyprctl -i 0 dispatch 'hl.dsp.exit()'`. `qs ipc` and `wl-copy` over ssh: `export WAYLAND_DISPLAY=wayland-1` (qs only finds instances on the same display).
  Extra monitor: `hyprctl -i 0 output create headless NAME` / `output remove NAME` (fires the monitor events; only the first QEMU head shows in `shot`).
  Headless QEMU/KVM + OVMF (Secure Boot firmware in setup mode, no keys) + swtpm TPM 2.0 + Intel IOMMU; look at the screen via `shot`, kernel log in `~/.cache/workstation-vm/<distro>.serial.log` (arch-luks).
  Always `test/vm <distro> down` when done.
- `install`: latest ISO (sha256 checked), root SSH via a cloud-init seed, archinstall with `test/archinstall/*.json`, snapshot `base`. `reset` = `restore base`.
- Guest: user/password arch (passwordless sudo and a ufw rule allowing SSH from QEMU's 10.0.2.2, both set by `up`), root locked, 2 GB (`VM_MEM`), systemd-boot + btrfs, ESP 2 GiB at /boot. `arch-luks`: LUKS root, passphrase arch, `up` types it.
- Optional group `ssh-server` replaces `~/.ssh/authorized_keys` (GitHub keys) and turns off password auth, which locks `test/vm` out: run its script by hand and undo both before `down`.
- archinstall JSON schema changes per release: check it against the ISO's archinstall when `install` breaks.
- Disk: each installed qcow2 ~2 GB, ISO 1.3 GB; delete what's not needed (`install` recreates).
- Host needs `qemu-hw-display-virtio-vga` (not in qemu-base) and `swtpm`. `VM_GUI=1` opens SDL windows, one per output, with a virgl guest GPU (`virtio-vga-gl`, `gl=on`, EGL pinned to Mesa: NVIDIA EGL breaks it; guest dmesg `+virgl`) and host sound via PipeWire (HDA duplex: speakers + mic; headless: audiodev `none`), needs qemu-desktop + host Mesa GL; QEMU's `ui-sdl.so` is rebuilt once per QEMU version with `test/qemu-sdl-keep-window.patch` into `$VM_DIR/qemu-modules/` (needs base-devel and ninja, meson comes with the source; loaded via `QEMU_MODULE_DIR`): unpatched, a secondary output switched off in the guest destroys its window, which loops or aborts; not testable on the zeroclaw VM (no GPU); wrapped by dev-env's `workstation-vm` (daily-driver VM, one fullscreen window per host monitor). `VM_SCREENS=N`: guest outputs Virtual-1..N (`hosts/workstation-test.lua`), relative mouse when N > 1 (an absolute tablet spans the whole guest layout). `VM_DISK` (GiB) sizes disk + root partition at `install`. qemu runs via `setsid -f`, its output in `$VM_DIR/<distro>.qemu.log`. `test/vm fedora`: #12.
- Not testable in the VM: battery (scripts: fake dir (`BAT0/{type,scope,uevent}`, charger `ucsi-source-psy-*/{online,voltage_now,current_max}`) via `WORKSTATION_POWER_SUPPLY=<dir>`; for user units `systemctl --user set-environment`), lid, backlight, hibernate resume (S3 suspend works: QMP `system_wakeup`), real monitors (headless outputs cover the monitor logic), real GPU → real hardware.
