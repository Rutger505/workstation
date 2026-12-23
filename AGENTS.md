# workstation: agent notes

Setup for my own Hyprland desktop on Arch and Fedora: packages, dotfiles linked with GNU Stow, and a few scripts.
Runs on laptop and desktop; nothing may depend on Omarchy's scripts, defaults, themes or `OMARCHY_PATH`.
Shell and CLI configs must also work headless: without uwsm/Hyprland/gsettings.
README = spec (Install, Testing, Wishes, Keybindings, Theme); this file = where and how to change things.

## Git workflow

Edit the live checkout (`~/.local/share/workstation`, on `main`) directly, no branch, no worktree, no PR.
Commit yourself when the change is done and checked, no need to ask.
`workstation-update-self` pushes a commit within seconds (`.path` unit): committing = publishing.
Run `workstation-stow` if stowed files were added or removed.
This overrides the global branch+PR rule for this repo.

One branch for both distros, never arch/fedora branches.

## Commands

```bash
bash -n <script> && bunx shellcheck <script>   # no tests, no CI: this is the check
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
- `workstation-fetch-key WHAT REMOTE LOCAL`: install scripts copy a secret over SSH (log upload keys, clips key); never commit one, this repo is public.
- `workstation-tailscale-setup`: tailscaled + login + operator, for optional groups that need the tailnet; they open ports with `ufw` on top of `install/firewall.sh` (deny incoming).

## Map

- Repo root = the stow package for `$HOME`: every dotfile path maps to the same path under `~`.
  `.stow-local-ignore` keeps `bin`, `install*`, `system`, `test`, `theme`, docs out; a new top-level non-dotfile goes there too, else it lands in `~`.
  `.claude/` = Rutger's global `~/.claude` (CLAUDE.md, settings, skills), not instructions for this repo.
- `install.sh`: repos → stow → optional groups (fzf; no terminal: saved choice in `~/.config/workstation/optional-packages.conf`) → package lists → `packages-removed.lst` → copy `system/` as root → `install/*.sh` (alphabetical) → chosen `install/optional/*.sh`.
  One run plus a reboot must give a finished machine.
- `install/distro/<id>.sh` (`ID` from `/etc/os-release`): `setup_repos`, `install_packages`, `remove_packages`; Fedora COPRs listed here.
  Scripts see `$WORKSTATION_DISTRO`.
- `install/packages[.<distro>].lst`: one package per line, `#` comments.
  `install/packages-removed.lst`: removed from machines that still have them (both distros, same names).
- `install/optional/<group>[.<distro>].lst|.sh`, files its script uses in `install/optional/<group>/`.
- `install/*.sh`: setup steps (e.g.
  `theme.sh`, `quickshell.sh`, `systemd-boot.arch.sh`, `update-self.sh`).
- `system/`: mirrors `/`, copied (not linked) as root: removing a file here doesn't remove it from machines.
  Files needing the user or machine (getty autologin, kernel cmdline) are written by their install script instead.
  Arch boot: `system/usr/local/bin/workstation-boot-sync` (snapper plugin + pacman hook) writes an entry per kernel and per pinned snapshot; must work with and without LUKS.
- `bin/`: on `PATH` via `.config/shell/env.sh` (sourced by zsh and `.config/uwsm/env`), not stowed.
  Named `workstation-<thing>`, except `cc-tokens` and `t3-thread`.
  Notables: `workstation-menu` (dmenu: stdin lines → chosen line on stdout, exit 1 on cancel), `workstation-bluetooth-connect` (workstation-connect makes the phone drop the device, pairs unpaired devices with Pairable on for the duration so BlueZ bonds, then BlueZ Connect over busctl, retried ~15 s on busy/page timeout; a phone with its link up counts as connected), `workstation-clipboard-store` (stdin → cliphist, shrinks images over its silent 5 MB limit), `workstation-machine` (laptop|desktop from a system battery; laptop-only behaviour branches on it), `workstation-wifi` (Python, iwd over D-Bus + ping/speed; JSON lines to and from the WiFi panel, protocol at its top), `workstation-update-self` (timer 15 min + `.path` on local commits + ntfy listener: push, fast-forward, `stow --adopt` + `git checkout -- .`, reload user units, restart quickshell when files were added under `.config/quickshell`, re-theme; `install/` changed → only a notification to run install.sh).
- `.config/hypr/`: Lua config (`hl.*` API).
  `hyprland.lua` requires `looknfeel`, `input`, `rules` (window rules), `bindings` (all binds), `keybinds` (opens the overlay after 1 s Super hold), `autostart` (`launch(workspace, class, command)` for host files), `monitors`; then `hosts/<hostname>.lua` if present (monitor order via `monitors.set`, per-machine env, autostart).
  Monitor 1 gets workspace 1, the last one the rest up to 9; unknown monitors: `workstation-monitors` asks once.
  `monitors.lua` saves the choice, scale, mode and moved workspaces per monitor and the dragged layout per combination of monitors in `~/.local/state/workstation/monitor*` (over the host file's values); change them through its `configure`/`assign_workspace`/`override_mode` (`hyprctl eval`), never a bare `hl.monitor`.
- `.config/hypr/hypridle*.conf`: idle; laptop variant via `hypridle.service.d/machine.conf`.
- `.config/quickshell/`: the whole UI, one `qs` process (`quickshell.service`, live-reloads): `shell.qml` root, one dir per component: `bar/`, `notifications/` (server), `polkit/` (agent), `osd/` (volume/brightness, follows PipeWire + backlight), `menu/` (picker behind `workstation-menu`), `keybinds/` (`Keybinds.qml`: US ANSI laptop drawing), `launcher/` (desktop entries incl.
  `~/.local/share/applications`, fuzzy, `uwsm app --`), `wifi/` (panel + form on top of `bin/workstation-wifi`), `displays/` (`DisplayPanel.qml`: settings through `monitors.lua`, `layout.js` = placing without overlaps or gaps, brightness through `workstation-monitor-brightness`: backlight or ddcutil), `audio/` (`AudioPanel.qml`: Quickshell.Services.Pipewire, default device + volumes of devices and app streams), `bluetooth/` (`BluetoothPanel.qml`: Quickshell.Bluetooth, pair + connect via `workstation-bluetooth-connect`); `common/` (`Theme` singleton reads `~/.config/workstation/theme/quickshell.json`, `Panel` = window-like frame, `Label`, `Slider`, `Tooltip`).
- `.config/quickshell/bar/`: `Bar.qml` layout (islands per screen), `Status.qml` = all script modules (`Script { command, interval | stream: true }`), `ScriptModule.qml` renders one, native modules `Audio`, `Bluetooth`, `Clock`, `Tray`, `Workspaces`, `SystemStats`.
- `.config/quickshell/lock/`: lock screen, separate instance only while locked (`qs -p ~/.config/quickshell/lock`, from hypridle's `lock_cmd`), `lock/common` symlink, PAM `system/etc/pam.d/workstation-lock`.
  10 s without input runs `bin/workstation-lock-idle` (suspends a laptop on battery).
  Opens by itself after a hibernate resume: `system/usr/lib/systemd/system-sleep/workstation-hibernate-unlock` → `loginctl unlock-sessions` → hypridle `unlock_cmd` → `qs ipc call lock unlock`.
- `.config/systemd/user/`: user units (`quickshell`, `wallpaper` (swaybg), `tmux`, `cliphist`, update-self, `workstation-crash-watch` (journal → crash/OOM notifications, click opens claude), `network-online.target` on networkd) + drop-ins.
- `theme/`: the only colors + wallpaper: `colors` (`name=#rrggbb`), `templates/*` (`{{name}}` → hex without `#`; unknown name fails), `wallpaper.jpg`.
  Rendered into `~/.config/workstation/theme/` (btop: `~/.config/btop/themes/workstation.theme`), which hyprland, ghostty, tmux, nvim, quickshell include.
- `.config/nvim/`: own `CLAUDE.md`.
  `todos.md`: Rutger's loose to-do list.
- `test/vm`: test VM script, `test/panel`: panel screenshot without VM (usage at their top), `test/archinstall/*.json`, `test/qemu-sdl-keep-window.patch`.

## Recipes

- **Package**: same name on both → `install/packages.lst`; else a line in `packages.arch.lst` AND `packages.fedora.lst` (Fedora blocks it: Arch only + #12).
  Replaces an installed package → old name in `packages-removed.lst`.
  Not packaged: `install/<name>.sh`.
- **Optional group**: `install/optional/<group>.lst` (+ `.arch`/`.fedora` lists) + optional `<group>[.<distro>].sh`; appears in the fzf picker by itself.
  Opens ports: `ufw` in its script.
  Needs the tailnet: `workstation-tailscale-setup`.
- **Install step**: `install/<name>[.<distro>].sh`, rerunnable, no `--now` on user units, relies on stowed configs but not on a reboot/re-login.
  One machine only (e.g.
  `power-management.sh` laptop, `wake-on-lan.arch.sh` desktop): starts with `[ "$(../bin/workstation-machine)" = laptop ] || exit 0` and installs its own packages with `install_packages` (not in the lists).
- **Keybind**: `bind(keys, description, action)` in `.config/hypr/bindings.lua` (scheme at its top; apps via `app()`/`focus_or_launch()`/`tui()`) → README "Keybindings".
  Description feeds Super+F1 (`workstation-cheatsheet`) and the overlay automatically.
- **Window rule**: `hl.window_rule({ name, match, ... })` in `.config/hypr/rules.lua`; one machine only → `hosts/<hostname>.lua`.
- **Bar script module**: `bin/workstation-<x>-status` prints `{"text","tooltip","class"}` (nothing = hidden; `stream: true` = one line per change) → `Script` property in `bar/Status.qml` (interval or stream) → `ScriptModule { script: Status.<x> }` in the right `Island` in `Bar.qml` → README "Top bar".
  Refresh from outside: `qs ipc call bar refresh <script>`.
  Test with a fake battery: `WORKSTATION_POWER_SUPPLY`.
- **Quickshell component**: own dir + root in `shell.qml`; colors and radii only from `Theme`, frame = `Panel` (matches `hypr/looknfeel.lua`: change both); reach it from scripts/binds with an `IpcHandler` (`qs ipc call <target> <fn>`).
  Check: `/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml <file>` (ignore `qs.*` import warnings), then `test/panel` for looks, keys and QML errors (headless sway, uses this machine's apps and services: `Return` in the launcher really launches).
  VM only for what needs Hyprland (focused monitor, workspaces, binds) or PipeWire/iwd/BlueZ data.
- **Panel (popup list like audio/bluetooth/wifi/displays)**: copy `audio/AudioPanel.qml` (smallest one with everything: `IpcHandler` toggle on the focused screen, overlay `PanelWindow` closing on outside click, `Panel`, `ListView` rows, vim keys + key hint footer); read only that one, not every panel.
  Then root in `shell.qml`, bind in `hypr/bindings.lua`, click action of the bar module, README "Top bar" + "Keybindings", Map here.
- **Quickshell API**: types and signatures in `/usr/lib/qt6/qml/Quickshell/**/*.qmltypes` (grep the type, don't cat); behaviour: `src/` of github.com/quickshell-mirror/quickshell.
- **Hyprland Lua API**: `gh api repos/hyprwm/Hyprland/contents/<path> -H 'Accept: application/vnd.github.raw'`: dispatchers + arguments `src/config/lua/bindings/LuaBindingsDispatchers.cpp`, what they do `src/config/shared/actions/ConfigActions.cpp`, focus `src/desktop/state/FocusState.cpp`.
  Add `?ref=v<version>` of the installed package.
- **Color / theme**: palette in `theme/colors`, used through a template in `theme/templates/` (new app: template + include in its config + target in `workstation-theme` if not under `~/.config/workstation/theme/`).
  Never hardcode colors in configs.
- **App config**: file under `.config/<app>/` (stowed); app writes into its config dir → add the dir to `real_dirs` in `bin/workstation-stow`.
  Per-distro path/binary difference → install script (symlink, alternative), not two configs.
- **System file**: under `system/` at its `/` path; needs user/machine values → write it from an install script.
- **Autostart app**: `launch(workspace, class, command)`, or `background(command)` for tray-only apps, in `hosts/<hostname>.lua`.
  Epic Games: its own start on boot setting writes `~/.config/autostart`; tray/network ordering in the `app-epic…@autostart.service.d` drop-in.

## Laptop battery (Acer A715-42G, measured December 2026)

At 70% brightness, apps open, Claude idle: 6.7-7.1 W before, 6.2 W after; 5.2 W at 20% brightness. Screen off: 3.1-3.6 W, so the panel is the largest part left.

- Helped: `prefersReducedMotion` in Claude Code (0.7 W while it works in view: redrawing the terminal costs power, on another workspace it costs about 0.1 W), slower polling in `tmux.conf` and `bar/Status.qml` (0.35 W; keep intervals long), `system/usr/local/bin/workstation-power-tune` on battery (about 0.5 W measured beforehand, CPU preference is half of it), brightness 70% → 20% (1-1.5 W, set by hand).
- Chromium web apps (Snapchat): the GPU process woke up 60-84x/s while its window was hidden; `--enable-features=WaylandExternalBeginFrameSource` (in `workstation-webapp-install`) makes that 0 (Chromium 159, December 2026). Saving in W not measured, at most a few tenths. `--disable-gpu-vsync` and turning off `UseBeginFramePresentationFeedback` do nothing.
- Wakeups at idle (December 2026): CPU already 98.6-98.8% in C3, so removing small pollers doesn't show in W. `workstation-connect waybar` polled KDE Connect every 5 s, now follows its signals (dbus-broker 15 → 5 wakeups/s, 5.3 W before and 5.4 W after at 35% brightness). Left: `xdg-desktop-portal-luminous` wakes 10x/s (100 ms loop in its `eis_server.rs`, upstream), wifi + Tailscale about 60/s spread over many small connections. SSD: 5-6 small writes/s from Discord, Snapchat and Zen, more for minutes after a build or Zen start.
- No gain: blur off, panel power savings (ABM), Bluetooth off, Tailscale down, OneDrive and workstation-connect off. Zen, Discord and Snapchat together cost 0.1-0.3 W; Zen writes to disk in short bursts, not constantly.
- PSR: the panel supports it (DPCD 0x70 = 01), stock amdgpu can't use it on this chip (DCN 2.1), also not with `amdgpu.dcfeaturemask=0xa`: `amdgpu_dm_set_psr_caps` requires `dmub_caps.psr`, which only the DCN 3.0+ `init_hw` fills in, not `dcn10_init_hw` (read in 7.3.9). Tried with a patched amdgpu that does ask (December 2026): DMUB firmware 0x0101002B reports `psr=0` (a no or no answer, not told apart), so PSR stays off. Only worth another look after a new `renoir_dmcub.bin`, or by skipping the check, which is untested.
- Not possible: SATA stays active and L1 ASPM only takes effect on ethernet, the kernel ignores the rest without an error.
- Never set custom modelines on the panel: with a pixel clock below the 342 MHz of its own 60 and 144 Hz modes (tried 60, 48 and 40 Hz) the picture is shifted, cut off and glows at the edges, while Hyprland and amdgpu report success and `grim` looks fine. Switching back also fails while another tty is active.
  After minutes in such a mode the edges kept showing stripes in the normal mode too, gone after a night switched off.
- Hardware: battery AP18C8K, 3737 of 4350 mAh left (86%, December 2026); panel Innolux N156HRA-EA1.
- Already fine: NVIDIA GPU in D3cold, 60 Hz, wifi power save, NVMe.
- Little left in the chip: the amdgpu sensor `power1_input` (CPU + iGPU, 1 W steps, also works on mains) averages 1.1 W at idle. The rest is the panel, RAM, SSD, wifi and board.
- Dims to 5% after 1 minute (`workstation-dim`), at most 40% on battery (`workstation-power-tune`). 1% to 8% give the same `actual_brightness` on this panel, so lower saves nothing. No screen-off timeout: I suspend the laptop myself when I leave it.
- Measuring: `current_now` × `voltage_now` of BAT1 lags, so wait 60-75 s after every change, then average. On battery, nobody touching it, Claude idle (script in the background), hypridle stopped and started again after. Runs differ by up to 0.3 W. `lspci` wakes the NVIDIA GPU.

## Distros

Arch leads: if Fedora blocks a feature, no hoops; build it for Arch and add it to the "Fedora support" issue (#12; edit its body, no comments).

- A file without a distro suffix runs everywhere; `<name>.arch.<ext>` / `<name>.fedora.<ext>` only on that distro, instead of `if` blocks in shared scripts.
- Arch: official repos, chaotic-aur, AUR via paru.
  Fedora: Fedora, RPM Fusion, COPRs in `install/distro/fedora.sh`.
- Configs (`.config/`) are shared.

## Rules

- Keep it minimal: no comments unless a non-obvious why, no logging, no feature flags, no fallbacks for situations that can't happen on Arch or Fedora.
- Every install script must be safe to rerun.
- Anything Rutger must do by hand on a machine (sign in, a setting inside an app, pairing) ALWAYS goes in the "Left to do" list at the end of `install.sh`, also when you already told him in chat: he forgets it.
  From the install script of that app/group: `echo "<App>: <what to do>" >>"$WORKSTATION_TODO"`, only while it isn't done yet (check the app's config; example `install/optional/gaming.arch.sh`).
- Directories apps write into (`~/.ssh`, `~/.local/share/applications`, ...) are created by `install.sh` first; systemd drop-in dirs and `real_dirs` stay real dirs via `workstation-stow`, else stow folds them into a symlink to the repo.
- Test on both distros before calling something done (VMs are fine).
- Docs: user-visible change → README (Wishes, Top bar, Keybindings, Theme).
  Moving/renaming a file or component → update the Map/Recipes here in the same change.

## Test VM

- `test/vm arch|arch-luks install|up|ssh|sync|key|type|mouse|shot|down|save|restore|reset|status`.
  `sync` = working tree incl. uncommitted changes → guest `~/.local/share/workstation`.
  Always `down` when done.
- `install`: latest ISO (sha256 checked), root SSH via cloud-init seed, archinstall with `test/archinstall/*.json`, snapshot `base`; `reset` = `restore base`. archinstall's JSON schema changes per release: check it against the ISO's archinstall when `install` breaks.
- Snapshots: `base`, `system` (`arch`: part 2 installed, booted once).
  `sync` alone never applies `install/`, so `system` goes stale (removed packages keep running): `up`, `sync` and `status` end with `last install.sh: <date>` and `STALE` + files when `install.sh`, `install/` or `system/` changed since (`test/install-manifest`, saved by `install.sh` in `~/.local/state/workstation/installed`).
  Few changes → `restore system`, `up`, `sync`, `install.sh` (minutes); old packages or doubts → `reset` instead of `restore system` (~40 min, mostly compiling fastui).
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

- Dropping a package from the lists doesn't uninstall it: `packages-removed.lst` when something else takes over its job.
- Lock screen: `qs -c lock` doesn't work next to a root `shell.qml` (hence `-p`); qs rejects imports outside the config dir (hence the `lock/common` symlink).
  Hyprland drops keyboard focus when the focused lock surface's monitor goes away, until a mouse move or a frame commit: the lock redraws while no field has focus (test: `hyprctl output create/remove headless`).
  Suspend removes every keyboard from the seat: Qt then drops its focus window for good although Hyprland re-enters the lock surface and keys arrive (Qt bug: `Keyboard::~Keyboard` doesn't reset `mLastKeyboardFocus`), so the same timer also forces focus onto the field.
  After a resume Hyprland also sends no frame callbacks until the cursor moves (Qt then stops drawing, typing stays invisible): hypridle's `after_sleep_cmd` runs `workstation-resume-redraw` (cursor nudge once the keyboards are back); `dpms on` doesn't help, it's a no-op on a monitor that is on.
- `qs ipc` only finds instances on the same Wayland display.
- Laptop: never nvidia in the initramfs (`install/optional/nvidia.arch.sh`), it blocks restoring a hibernation image (`nv_pmops_freeze returns -5`) → cold boot. Failed resumes: `journalctl -b | grep -A40 'Starting Resume from hibernation'`.
- Hypr config reloads drop rules and timers and don't fire `hyprland.start` again; reloads happen while booting (DRM hotplug): `autostart.lua` re-sets boot rules on every load.
- Acer laptop brightness keys (Fn+F): ACPI `Video Bus` sends only press+release pairs at the firmware's pace (~420 ms, sometimes ~125 ms), never a held key, so Hyprland's `repeating`/`repeat_rate` never applies and holding feels slow and choppy.
  Not the script, its flock, kanata or Hyprland; accepted as is.
- `.config/onedrive`, `.config/gtk-3.0` and `.config/sunshine` must stay real dirs (`real_dirs`); `stow --adopt` in update-self pulls app defaults in, `git checkout -- .` reverts them.
