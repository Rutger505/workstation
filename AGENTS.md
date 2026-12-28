# workstation: agent notes

Setup for my own Hyprland desktop on Arch and Fedora: packages, dotfiles linked with GNU Stow, and a few scripts.
Scripts are TypeScript on Bun, one project. Shell only where Bun can't or shouldn't be (see Rules).
Runs on laptop and desktop; nothing may depend on Omarchy's scripts, defaults, themes or `OMARCHY_PATH`.
Shell and CLI configs must also work headless: without uwsm/Hyprland/gsettings.
README = spec (Install, Testing, Wishes, Keybindings, Theme); this file = where and how to change things.

## Git workflow

**Merge to main**: no PRs, never commit on `main` itself: branch in a worktree `~/Source/workstation-<name>`, commit there, then in the main checkout `git pull --ff-only && git merge --no-ff <branch> && git push`.
Main checkout = `~/.local/share/workstation`, the running desktop: a merge there is live at once, and `workstation-update-self` pushes it within seconds (`.path` unit).
Run `test/check` before merging: it also links itself as the `pre-merge-commit` hook, which stops a failing merge into `main` (then `git merge --abort`; not run after a conflict: run it by hand before committing).
Run `workstation-stow` if stowed files were added or removed.

One branch for both distros, never arch/fedora branches.

## Commands

```bash
test/check                       # all checks, ~4 s: types, unit tests, shell, Lua, QML load; no CI
bun test test/dbus.test.ts       # one unit test
workstation-stow                 # restow configs, prunes links to deleted files
workstation-stow --adopt         # on stow conflicts, then check git diff
workstation-theme                # render theme/ into ~/.config/workstation/theme/, reload apps
./install.sh                     # full install/update, rerunnable
test/vm arch sync && test/vm arch ssh '~/.local/share/workstation/install.sh'   # test a change (quote the ~)
test/panel /tmp/a.png audio toggle       # screenshot of a Quickshell panel from the working tree, 3 s, no VM (KEYS="Down Return" types)
pacman -Si <pkg>; docker run --rm fedora dnf info <pkg>   # package name on both distros (+ aur.archlinux.org)
```

- `workstation-stow` skips paths matching the regexes in `~/.config/workstation/stow-ignore` (untracked, per machine, e.g. `^\.claude/CLAUDE\.md`).
- `workstation-webapp-install NAME URL ICON_URL`: launcher entry opening URL in a Chromium app window.

## Map

- Repo root = the stow package for `$HOME`: every dotfile path maps to the same path under `~`.
  `.stow-local-ignore` keeps `bin`, `src`, `install*`, `system`, `test`, `theme`, docs and the Bun project files out; a new top-level non-dotfile goes there too, else it lands in `~`.
  `.claude/` = Rutger's global `~/.claude` (CLAUDE.md, settings, skills), not instructions for this repo.
- `install.sh`: only gets Bun on the machine, then `install/main.ts`: repos → stow → optional groups (fzf; no terminal: saved choice in `~/.config/workstation/optional-packages.conf`) → package lists → `packages-removed.lst` → copy `system/` as root → `install/steps/*.ts` (alphabetical) → chosen `install/optional/*.ts` → enable all collected units.
  One run plus a reboot must give a finished machine.
- `install/distro/<id>.ts` (`ID` from `/etc/os-release`): `setupRepos`, `installPackages`, `removePackages`, used through `install/lib/distro.ts`; Fedora COPRs listed here.
- `install/packages[.<distro>].lst`: one package per line, `#` comments.
  `install/packages-removed.lst`: removed from machines that still have them (both distros, same names).
- `install/optional/<group>[.<distro>].lst|.ts`.
- `install/steps/*.ts`: setup steps, default export = the step (e.g.
  `theme.ts`, `systemd-boot.arch.ts`).
- `install/files/<step>/`: whole files a step installs (units, hooks, configs).
- `install/lib/`: helpers for steps: `files.ts` (`writeSystemFile`, `installFile`: as root, only when different, returns whether it changed), `units.ts` (`enable`, `enableUser`: collected, enabled in one go at the end), `todo.ts` ("Left to do"), `fetch.ts` (`download`, `fetchRelease`: self-updating binary from its latest GitHub release, `fetchKey`: secret over SSH; never commit one, this repo is public), `tailscale.ts` (`setupTailscale`: tailscaled + login + operator), `manifest.ts` (checksums of what install.sh applies).
- `system/`: mirrors `/`, copied (not linked) as root: removing a file here doesn't remove it from machines.
  Files needing the user or machine (getty autologin, kernel cmdline) are written by their install script instead.
  Arch boot: `system/usr/local/bin/workstation-boot-sync` (snapper plugin + pacman hook) writes an entry per kernel and per pinned snapshot; must work with and without LUKS.
- `src/commands/<name>.ts`: the commands, shared code in `src/lib/`: `shell.ts` (`run` = on this terminal, `succeeds`, `output`, `launchApp`), `menu.ts` (`menu()`: the picker without a subprocess), `machine.ts` (`isLaptop`), `battery.ts`, `lock.ts` (`tryLock`), `dbus.ts` (own small D-Bus client), `iwd.ts`.
- `bin/`: symlinks to `src/commands/`, plus the bash ones; on `PATH` via `.config/shell/env.sh` (sourced by zsh and `.config/uwsm/env`), not stowed.
  Named `workstation-<thing>`, except `cc-tokens` and `t3-thread`.
  Notables: `workstation-menu` (dmenu: stdin lines → chosen line on stdout, exit 1 on cancel), `workstation-bluetooth-connect` (workstation-connect makes the phone drop the device, pairs unpaired devices with Pairable on for the duration so BlueZ bonds, then BlueZ Connect over busctl, retried ~15 s on busy/page timeout; a phone with its link up counts as connected), `workstation-clipboard-store` (stdin → cliphist, shrinks images over its silent 5 MB limit), `workstation-machine` (laptop|desktop from a system battery; laptop-only behaviour branches on it), `workstation-wifi` (iwd over D-Bus + ping/speed; JSON lines to and from the WiFi panel, protocol at its top), `workstation-update-self` (timer 15 min + `.path` on local commits + ntfy listener: push, fast-forward, then apply everything since the commit in `~/.local/state/workstation/applied`, so a pull or merge by hand too: `stow --adopt` + `git checkout -- .`, reload user units, restart quickshell on any change under `.config/quickshell` (its live reload fails on a file's first inline `component`), restart the listener when its script changed, re-theme; failure → notification with the reason every quarter while it lasts, none without internet; `install.sh`, `install/` or `system/` differ from the last install.sh run (`install/lib/manifest.ts`) → hourly notification to run it; markers in `~/.local/state/workstation/`).
- `.config/hypr/`: Lua config (`hl.*` API).
  `hyprland.lua` requires `looknfeel`, `input`, `rules` (window rules), `bindings` (all binds), `keybinds` (opens the overlay after 1 s Super hold), `autostart` (`launch(workspace, class, command)` for host files), `monitors`; then `hosts/<hostname>.lua` if present (monitor order via `monitors.set`, per-machine env, autostart).
  Monitor 1 gets workspace 1, the last one the rest up to 9; unknown monitors: `workstation-monitors` asks once.
  `monitors.lua` saves the choice, scale, mode and moved workspaces per monitor and the dragged layout per combination of monitors in `~/.local/state/workstation/monitor*` (over the host file's values); change them through its `configure`/`toggle_only`/`assign_workspace`/`override_mode` (`hyprctl eval`), never a bare `hl.monitor`.
- `.config/hypr/hypridle*.conf`: idle; laptop variant via `hypridle.service.d/machine.conf`.
- `.config/quickshell/`: the whole UI, one `qs` process (`quickshell.service`, live-reloads): `shell.qml` root, one dir per component: `bar/`, `notifications/` (server), `polkit/` (agent), `osd/` (volume/brightness, follows PipeWire + backlight), `menu/` (picker behind `workstation-menu`), `keybinds/` (`Keybinds.qml`: US ANSI laptop + mouse drawing, bind descriptions on the keys; neighbours differing only in the last word (`Workspace 1`-`9`, directions) become one wide key), `launcher/` (desktop entries incl.
  `~/.local/share/applications`, fuzzy, `uwsm app --`), `wifi/` (panel + form on top of `bin/workstation-wifi`), `displays/` (`DisplayPanel.qml`: settings through `monitors.lua`, `layout.js` = placing without overlaps or gaps, brightness through `workstation-monitor-brightness`: backlight or ddcutil), `audio/` (`AudioPanel.qml`: Quickshell.Services.Pipewire, default device + volumes of devices and app streams), `bluetooth/` (`BluetoothPanel.qml`: Quickshell.Bluetooth, pair + connect via `workstation-bluetooth-connect`); `common/` (`Theme` singleton reads `~/.config/workstation/theme/quickshell.json`, `Panel` = window-like frame, `PanelOverlay` = the window of every panel, menu and the launcher (focused screen, keyboard, Escape/outside click, `toggle()`), `PanelList` = its selectable one-line rows (wifi, bluetooth), `Focused.screen`, `Label`, `MenuLabel` (larger text for menus and panels, `Theme.menuFontSize`), `HintLabel` (key hints), `Slider`, `Tooltip`).
- `.config/quickshell/bar/`: `Bar.qml` layout (per screen), `Bubble.qml` = background with the outline that fills by percentage, `Module.qml` = bubble with icon + text + `percent`, `Status.qml` = all script modules (`Script { command, interval | stream: true }`), `ScriptModule.qml` renders one, native modules `Audio`, `Bluetooth`, `Clock`, `Tray`, `Workspaces`, `SystemStats`.
- `.config/quickshell/lock/`: lock screen, separate instance only while locked (`qs -p ~/.config/quickshell/lock`, from hypridle's `lock_cmd`), `lock/common` symlink, PAM `system/etc/pam.d/workstation-lock`.
  10 s without input runs `bin/workstation-lock-idle` (suspends a laptop on battery).
  Opens by itself after a hibernate resume: `system/usr/lib/systemd/system-sleep/workstation-hibernate-unlock` → `loginctl unlock-sessions` → hypridle `unlock_cmd` → `qs ipc call lock unlock`.
- `.config/systemd/user/`: user units (`quickshell`, `wallpaper` (swaybg), `tmux`, `cliphist`, update-self, `workstation-crash-watch` (journal → crash/OOM notifications, click opens claude), `network-online.target` on networkd) + drop-ins.
- `theme/`: the only colors + wallpaper: `colors` (`name=#rrggbb`), `templates/*` (`{{name}}` → hex without `#`; unknown name fails), `wallpaper.jpg`.
  Rendered into `~/.config/workstation/theme/` (btop: `~/.config/btop/themes/workstation.theme`), which hyprland, ghostty, tmux, nvim, quickshell include.
- `.config/nvim/`: own `CLAUDE.md`.
  `todos.md`: Rutger's loose to-do list.
- `test/vm`: test VM script, `test/panel`: panel screenshot without VM (usage at their top), all three symlinks to `.ts`, `test/check`: runs tsc, `bun test` (`*.test.ts`, `layout.test.ts` = `displays/layout.js`), shellcheck, `globals.lua` (syntax, unknown globals), `hypr.lua` (host files + workspace assignment against a fake `hl`) and `test/panel` (shell and lock screen load), `test/archinstall/*.json`, `test/qemu-sdl-keep-window.patch`.
- `logs/laptop-battery.md`: only for battery/panel work.

## Recipes

- **Package**: same name on both → `install/packages.lst`; else a line in `packages.arch.lst` AND `packages.fedora.lst` (Fedora blocks it: Arch only + #12).
  Replaces an installed package → old name in `packages-removed.lst`.
  Not packaged: `install/steps/<name>.ts`.
- **Optional group**: `install/optional/<group>.lst` (+ `.arch`/`.fedora` lists) + optional `<group>[.<distro>].ts`; appears in the fzf picker by itself.
  Opens ports: `ufw` in its script.
  Needs the tailnet: `setupTailscale()`.
- **Install step**: `install/steps/<name>[.<distro>].ts`, rerunnable, no `--now` on user units, relies on stowed configs but not on a reboot/re-login.
  One machine only (e.g.
  `power-management.ts` laptop, `wake-on-lan.arch.ts` desktop): starts with `if (!isLaptop()) return;` and installs its own packages with `installPackages` (not in the lists).
- **Command**: `src/commands/workstation-<x>.ts` (executable, shebang of the others) + `ln -s ../src/commands/workstation-<x>.ts bin/workstation-<x>`; what another command needs too goes in `src/lib/`.
- **Keybind**: `bind(keys, description, action)` in `.config/hypr/bindings.lua` (scheme at its top; apps via `app()`/`focus_or_launch()`/`tui()`) → README "Keybindings".
  Description feeds Super+F1 (`workstation-cheatsheet`) and the overlay automatically; there it must fit on the key: at most 3 lines, words of at most 10 characters on a letter key.
- **Window rule**: `hl.window_rule({ name, match, ... })` in `.config/hypr/rules.lua`; one machine only → `hosts/<hostname>.lua`.
- **Bar script module**: command `workstation-<x>-status` prints `{"text","tooltip","class"}` (nothing = hidden; `stream: true` = one line per change) → `Script` property in `bar/Status.qml` (interval or stream) → `ScriptModule { script: Status.<x>; tint: Theme.<color> }` in the right `Row` in `Bar.qml` (text = icon, space, rest; the first `N%` in it fills the outline) → README "Top bar".
  Refresh from outside: `qs ipc call bar refresh <script>`.
  Test with a fake battery: `WORKSTATION_POWER_SUPPLY`.
- **Quickshell component**: own dir + root in `shell.qml`; colors and radii only from `Theme`, frame = `Panel` (matches `hypr/looknfeel.lua`: change both); reach it from scripts/binds with an `IpcHandler` (`qs ipc call <target> <fn>`).
  Check: `/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml <file>` (ignore `qs.*` import warnings), then `test/panel` for looks, keys and QML errors (headless sway, uses this machine's apps and services: `Return` in the launcher really launches).
  VM only for what needs Hyprland (focused monitor, workspaces, binds) or PipeWire/iwd/BlueZ data.
- **Panel (popup list like audio/bluetooth/wifi/displays)**: `PanelOverlay` with the content as its children: `onOpening` resets state, `onKeyPressed` = keys (vim + arrows; Escape is built in), `onClosing`, `HintLabel` last; one-line rows: `PanelList`.
  Example `bluetooth/BluetoothPanel.qml`; read only that one, not every panel. A look or behaviour for all panels goes in `common/`.
  `IpcHandler` with `toggle()` → `window.toggle()`.
  Then root in `shell.qml`, bind in `hypr/bindings.lua`, click action of the bar module, README "Top bar" + "Keybindings", Map here.
- **Quickshell API**: types and signatures in `/usr/lib/qt6/qml/Quickshell/**/*.qmltypes` (grep the type, don't cat); behaviour: `src/` of github.com/quickshell-mirror/quickshell.
- **Hyprland Lua API**: `gh api repos/hyprwm/Hyprland/contents/<path> -H 'Accept: application/vnd.github.raw'`: dispatchers + arguments `src/config/lua/bindings/LuaBindingsDispatchers.cpp`, what they do `src/config/shared/actions/ConfigActions.cpp`, focus `src/desktop/state/FocusState.cpp`.
  Add `?ref=v<version>` of the installed package.
- **Color / theme**: palette in `theme/colors`, used through a template in `theme/templates/` (new app: template + include in its config + target in `workstation-theme` if not under `~/.config/workstation/theme/`).
  Never hardcode colors in configs.
- **App config**: file under `.config/<app>/` (stowed); app writes into its config dir → add the dir to `realDirs` in `src/commands/workstation-stow.ts`.
  Per-distro path/binary difference → install script (symlink, alternative), not two configs.
- **System file**: under `system/` at its `/` path; needs user/machine values → write it from an install script.
- **Autostart app**: `launch(workspace, class, command)`, or `background(command)` for tray-only apps, in `hosts/<hostname>.lua`.
  Epic Games: its own start on boot setting writes `~/.config/autostart`; tray/network ordering in the `app-epic…@autostart.service.d` drop-in.

## Distros

Arch leads: if Fedora blocks a feature, no hoops; build it for Arch and add it to the "Fedora support" issue (#12; edit its body, no comments).

- A file without a distro suffix runs everywhere; `<name>.arch.<ext>` / `<name>.fedora.<ext>` only on that distro, instead of `if` blocks in shared scripts.
- Arch: official repos, chaotic-aur, AUR via paru.
  Fedora: Fedora, RPM Fusion, COPRs in `install/distro/fedora.ts`.
- Configs (`.config/`) are shared.

## Rules

- Keep it minimal: no comments unless a non-obvious why, no logging, no feature flags, no fallbacks for situations that can't happen on Arch or Fedora.
- Every install step must be safe to rerun.
- Stays shell: `install.sh`, `env.sh`, everything in `system/` and the hooks in `install/files/` (run as root at boot, sleep or by pacman: a broken Bun must not break those), commands that keep running (`crash-watch`, `update-listen`, `connect-status`, `dgpu-run`: Bun costs tens of MB each).
- No npm packages at runtime: machines have no `node_modules`, only `test/check` installs the dev ones.
- Anything Rutger must do by hand on a machine (sign in, a setting inside an app, pairing) ALWAYS goes in the "Left to do" list at the end of `install.sh`, also when you already told him in chat: he forgets it.
  From the install step of that app/group: `todo("<App>: <what to do>")`, only while it isn't done yet (check the app's config; example `install/optional/gaming.arch.ts`).
- Directories apps write into (`~/.ssh`, `~/.local/share/applications`, ...) are created by `install.sh` first; systemd drop-in dirs and `realDirs` stay real dirs via `workstation-stow`, else stow folds them into a symlink to the repo.
- Test on both distros before calling something done (VMs are fine).
- Docs: user-visible change → README (Wishes, Top bar, Keybindings, Theme).
  Moving/renaming a file or component → update the Map/Recipes here in the same change.

## Test VM

- `test/vm arch|arch-luks install|up|ssh|sync|key|type|mouse|shot|down|save|restore|reset|status`.
  `sync` = working tree incl. uncommitted changes → guest `~/.local/share/workstation`.
  Always `down` when done.
- `install`: latest ISO (sha256 checked), root SSH via cloud-init seed, archinstall with `test/archinstall/*.json`, snapshot `base`; `reset` = `restore base`. archinstall's JSON schema changes per release: check it against the ISO's archinstall when `install` breaks.
- Snapshots: `base`, `system` (`arch`: part 2 installed, booted once).
  `sync` alone never applies `install/`, so `system` goes stale (removed packages keep running): `up`, `sync` and `status` end with `last install.sh: <date>` and `STALE` + files when `install.sh`, `install/` or `system/` changed since (`install/lib/manifest.ts`, saved by `install.sh` in `~/.local/state/workstation/installed`).
  Few changes → `restore system`, `up`, `sync`, `install.sh` (minutes); old packages or doubts → `reset` instead of `restore system`.
  After either: reboot, check a `shot`, `down`, delete the old `system`, `save system`.
  Start tests from `restore system`.
  Delete extras (`qemu-img snapshot -d`), host disk is tight (qcow2 ~2 GB each, ISO 1.3 GB).
  UEFI vars (`$VM_DIR/<distro>.vars.fd`) and TPM (`$VM_DIR/<distro>.tpm`) aren't in snapshots: they survive `restore base`; `install` resets both.
- Guest: user/password arch (passwordless sudo + ufw SSH rule from 10.0.2.2, set by `up`), root locked, 2 GB (`VM_MEM`), systemd-boot + btrfs, ESP 2 GiB.
  `arch-luks`: passphrase arch, typed by `up`.
  Kernel log: `~/.cache/workstation-vm/<distro>.serial.log`; qemu output `$VM_DIR/<distro>.qemu.log`.
- After part 2 Hyprland runs on tty1 via autologin.
  Over ssh: `hyprctl -i 0 ...` (Lua dispatch: `hyprctl -i 0 dispatch 'hl.dsp.exit()'`); `qs ipc`/`wl-copy`/`bin/` scripts: `export XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 PATH=$HOME/.local/share/workstation/bin:$PATH`.
  QML errors: `journalctl --user -u quickshell -b`.
  Extra monitor: `hyprctl -i 0 output create headless NAME` / `output remove NAME` (only the first head shows in `shot`).
- Optional group `ssh-server` replaces `authorized_keys` and disables password auth → locks `test/vm` out: run its script by hand, undo both before `down`.
- `VM_GUI=1` (needs a GPU): SDL window per output, virgl (`virtio-vga-gl`, EGL pinned to Mesa: NVIDIA EGL breaks it; guest dmesg `+virgl`), PipeWire sound; needs qemu-desktop, `qemu-hw-display-virtio-vga`, host Mesa.
  `ui-sdl.so` is rebuilt once per QEMU version with `test/qemu-sdl-keep-window.patch` into `$VM_DIR/qemu-modules/` (base-devel + ninja): unpatched, a secondary output switched off in the guest destroys its window.
  `VM_SCREENS=N`: outputs Virtual-1..N (`hosts/workstation-test.lua`), relative mouse when N > 1.
  `VM_DISK` (GiB) at `install`.
  `test/vm fedora`: #12.
- WiFi: `modprobe mac80211_hwsim radios=N` in the guest, move all but one phy into a netns (`iw phy <phy> set netns name ap`) and run hostapd (own EAP server for eduroam; hidden: `ignore_broadcast_ssid=2`, iwd doesn't find `=1`) + dnsmasq there; `ip route del default` makes WiFi the default route, ssh keeps working.
- Not testable in the VM → real hardware: battery (scripts: fake dir `BAT0/{type,scope,uevent}`, charger `ucsi-source-psy-*/{online,voltage_now,current_max}` via `WORKSTATION_POWER_SUPPLY=<dir>`; user units: `systemctl --user set-environment`), lid, backlight, DDC/CI, hibernate resume (S3 works: QMP `system_wakeup`), real monitors, real GPU.

## Pitfalls

- Bun: the shebang's `--no-env-file --config=/dev/null` keeps it from loading `.env` and `bunfig.toml` (with `preload` code) from whatever directory a command runs in.
  `Bun.spawn` starts with the original environment, not with changes to `process.env` (`$` does see them): pass `env: process.env`.
  `Bun.write` ignores `mode`: `writeFileSync` for secrets and executables (it only sets the mode on a new file).
  Subprocesses get a socket as stdin: `/dev/stdin` can't be opened there, only with a `Buffer` passed to `Bun.spawn`.
  `$` puts a pipe between the command and the terminal (no progress bars, no prompts): `run`.
  `$` runs its own `mkdir`, `rm`, `mv`, `cp`, `cat`, `ls`, `touch` with fewer options: use `node:fs` or `run` for those.
  `$` also waits until nothing holds the output open: never for a program that leaves something in the background (`wl-copy` → `copy()` in `lib/clipboard.ts`, apps → `launchApp`).
  Never `process.execve`: it leaks an ignored SIGPIPE into the program.
- Dropping a package from the lists doesn't uninstall it: `packages-removed.lst` when something else takes over its job.
- Lock screen: `qs -c lock` doesn't work next to a root `shell.qml` (hence `-p`); qs rejects imports outside the config dir (hence the `lock/common` symlink).
  Hyprland drops keyboard focus when the focused lock surface's monitor goes away, until a mouse move or a frame commit: the lock redraws while no field has focus (test: `hyprctl output create/remove headless`).
  Suspend removes every keyboard from the seat: Qt then drops its focus window for good although Hyprland re-enters the lock surface and keys arrive (Qt bug: `Keyboard::~Keyboard` doesn't reset `mLastKeyboardFocus`), so the same timer also forces focus onto the field.
  After a resume Hyprland also sends no frame callbacks until the cursor moves (Qt then stops drawing, typing stays invisible): hypridle's `after_sleep_cmd` runs `workstation-resume-redraw` (cursor nudge once the keyboards are back); `dpms on` doesn't help, it's a no-op on a monitor that is on.
- `qs ipc` only finds instances on the same Wayland display.
- Laptop: never nvidia in the initramfs (`install/optional/nvidia.arch.ts`), it blocks restoring a hibernation image (`nv_pmops_freeze returns -5`) → cold boot. Failed resumes: `journalctl -b | grep -A40 'Starting Resume from hibernation'`.
- Hypr config reloads drop rules and timers and don't fire `hyprland.start` again; reloads happen while booting (DRM hotplug): `autostart.lua` re-sets boot rules on every load.
- Acer laptop brightness keys (Fn+F): ACPI `Video Bus` sends only press+release pairs at the firmware's pace (~420 ms, sometimes ~125 ms), never a held key, so Hyprland's `repeating`/`repeat_rate` never applies and holding feels slow and choppy.
  Not the script, its flock, kanata or Hyprland; accepted as is.
- `.config/onedrive`, `.config/gtk-3.0` and `.config/sunshine` must stay real dirs (`realDirs`); `stow --adopt` in update-self pulls app defaults in, `git checkout -- .` reverts them.
