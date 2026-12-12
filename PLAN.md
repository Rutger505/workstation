# Plan

Prototype of a desktop without Omarchy, on Arch and Fedora from one branch. Delete steps once done.

## Wishes (what it must do, not how)

### Distro rule

- Arch leads. If Fedora blocks a feature (missing package, broken COPR), don't jump through hoops: build it for Arch, add a Fedora TODO under step 3.

### System

- Arch AUR helper: paru (not yay).
- Btrfs root with snapshots.
  - Automatic snapshot once a week; always keep at least one that is a week or older.
  - Snapshot around every package update, keep the last 5. Separate from the weekly ones: failed-update retries only rotate among themselves (Omarchy's "retention of 5" problem: 3 retries = 3 snapshots, useful old ones gone).
  - Boot any snapshot from the boot menu.
- No boot/shutdown eye candy: no Plymouth, no quiet boot, no splash, no graphical login manager.
  - Raw kernel + systemd logs on boot and shutdown, so a service hanging on its stop deadline is visible.
  - Keep systemd's default stop timeouts; seeing the hang is the point, not hiding it.
- Disk encryption: chosen per machine at install. Desktop: none. Laptop: probably none. Everything must work with and without LUKS.
  - With LUKS: plain console passphrase prompt, the only thing typed at boot.
  - Without LUKS: nothing typed at boot, autologin straight into Hyprland (OK for the desktop at home).
- Login: no password on the TTY at boot; Hyprland starts on its own.

### Hyprland

- Idle, laptop only: dim screen to 10% at 4m30s, at 5m lock + suspend (suspend-then-hibernate, same as dev-env). Without LUKS: after a hibernate resume just type the password in hyprlock (no hibernate-unlock).
- Desktop: no idle actions at all, never dims, locks or suspends by itself (Sunshine, SSH). Locks only by hand.
- Laptop: a fullscreen app (video, game) keeps it from dimming/locking. Super+Ctrl+I toggles idle inhibit by hand.
- Lid close and suspend always lock first.
- Workspaces bound to monitors: monitor 1 gets workspace 1, monitor 2 gets 2, ...; the last configured monitor gets all the rest (e.g. 5-9 on a 4-monitor setup).
  - Laptop with only its own screen: it gets 1-9.
  - New monitor plugged in: a popup asks what to do (e.g. extend + move workspaces, mirror, external only, ignore); workspaces move per that choice. Asked only the first time per monitor; the choice is remembered and reapplied on reconnect. Super+Ctrl+D to change it.
- Tiling for everything, including apps Omarchy floats (Bitwarden etc.). Floating only for real pop-ups/dialogs. Never the scrolling layout.
- No keybindings for theme switching, wallpaper cycling or other ricing; one fixed look.
- Left-hand app launching: every app/tool shortcut reachable with the left hand only, so the right hand stays on the mouse. See Keybindings.
- Keyboard-first apps where possible (e.g. spotatui instead of Spotify).
- Font: JetBrainsMono NL Nerd Font (no ligatures).

### Top bar

- Top bar like Omarchy.
- Left: workspaces.
- Center: clock as `Wed 18 Nov 10:05` (weekday, date without year, no seconds).
- Right: now playing, system tray (all background apps: Discord etc.), Claude usage, Tailscale, network, bluetooth, CPU, RAM, battery.
- Battery always visible: percentage, watts, time left. Time left in hours with one decimal (`3.4h`), in minutes below one hour (`45m`). Hidden on machines without a battery.
- Battery while charging: time until full instead of time left (same format).
- Battery menu (Super+Ctrl+P, laptop only): charger watts, volts and amps (e.g. `65W 20V 3.25A`), not in the bar. Charger values are what USB-C PD negotiated; if the laptop doesn't expose them, fall back to what goes into the battery.
- Claude usage: Claude subscription limits (5h session + weekly %), replaces Omarchy's agent usage panel (Super+Ctrl+U).
- Low memory use: waybar + mako + hypr* tools instead of a quickshell shell (~350 MB in Omarchy).

### Rest

- App launcher: yes.
- Notifications: plain popups only. No history panel, no Do Not Disturb.
- Theme: fresh, see Theme.

### Keybindings

Scheme: Super = windows/workspaces, Super+Shift = apps, Super+Ctrl = system tools. Every app/tool bind uses left-hand keys (QWERT ASDFG ZXCVB, 1-5, Tab, Esc, Space). Navigation stays on hjkl.

Windows and workspaces (Super):
- Space: app launcher
- Return: terminal
- W: close window
- F: fullscreen
- T: toggle floating (escape hatch for the odd app that should float)
- H/J/K/L or arrows: focus; +Shift: move window
- 1-9: workspace; +Shift: move window there
- Tab / Shift+Tab: next / previous workspace on this monitor
- Escape: power menu (lock first, then suspend, reboot, shutdown; so Super+Esc, Enter locks)
- V: type clipboard (kept from dev-env)
- C: GSR save replay + share; Shift+C: GSR show/hide (kept from dev-env)
- F1: keybinding cheat sheet

Apps (Super+Shift):
- T: terminal (left-hand alias of Super+Return)
- B: browser (Zen)
- F: file manager (yazi)
- D: Discord
- S: spotatui (was Super+Shift+M, right hand)
- W: Bitwarden
- G: Steam
- Rare apps (Snapchat webapp, Firefox, ...) via launcher only.

System tools (Super+Ctrl):
- W: WiFi (impala)
- B: bluetooth (bluetui)
- A: audio (wiremix)
- T: btop
- D: displays (same popup as on monitor connect)
- I: toggle idle inhibit (laptop only; no dim/lock/suspend)
- P: battery menu (laptop only): charger W/V/A, time to full/left
- S: screenshot region (Print stays as alias)
- R: screen recording start/stop
- V: clipboard history
- E: emoji picker
- C: webcam photo, instant (no preview)

Other:
- Media keys: volume, brightness, play/pause/next
- Alt+F6: autoclicker (kept from dev-env)

### Theme

Placeholder: will be refined/replaced later, keep colors in one place so swapping is cheap.

"Granite": dark, low-contrast greys, one warm accent. Draft palette:
- Background `#15171c`, surface `#1e2128`, inactive border `#2a2e37`
- Text `#d4d7de`, muted `#7b8190`
- Accent (active border, focused workspace, selection) amber `#e5a54b`
- Red `#e06c6c`, green `#8fbf7f`, yellow `#d9c27a`, blue `#7aa2d6`, magenta `#b48ec7`, cyan `#78b8b0`
- Same palette everywhere: hyprland, waybar, mako, fuzzel, hyprlock, ghostty, btop, nvim, GTK/Qt dark.

## Build order (2026-11-27)

Each part tested in `test/vm`, committed + pushed on its own.

1. Done (2026-11-27): `test/vm <distro> install` boots the latest ISO under OVMF, archinstall 4.5 with `test/archinstall/` (btrfs @/@home/@log/@pkg zstd, Limine, ESP 2 GiB at /boot, user arch, systemd-networkd from the ISO), snapshot `base`. Variants `arch` (no LUKS, like the desktop) and `arch-luks` (encrypt hook, passphrase typed over QMP).
2. Done (2026-11-27): paru, snapper (weekly timeline + last 5 updates via snap-pac), limine-snapper-sync + limine-mkinitcpio-hook (cmdline in `/etc/default/limine`, no quiet/splash), zsh + `.zprofile` → uwsm → Hyprland, tty1 autologin once per boot. Tested in `arch`: snapshot boot from the menu, logout → password prompt. VM snapshot `system`. Not tested: `arch-luks`. Limine replaced by systemd-boot on 2026-12-05 (step 2).
3. Done (2026-11-27): own `.config/hypr/` (dwindle, binds as above, no float rules, `idle_inhibit = "fullscreen"` on all windows), uwsm env (`bin/` on PATH), ghostty + fuzzel, launch-or-focus, host files, monitor-bound workspaces + monitor popup. Tested in `arch` with headless outputs (`hyprctl output create headless`). VM snapshot `hyprland`.
4. Done (2026-11-27): waybar, see step 2. Tested in `arch` (fake battery dir). VM snapshot `bar`.
5. Done (2026-11-27): hyprlock, hypridle, power menu, idle inhibit, laptop suspend-then-hibernate; see step 2. Tested in `arch` (laptop bits with the fake battery). VM snapshot `lock` (replaced by `tools`). Hardware only: real lid, backlight dim, resume from hibernate into the session (VM: image written and read back at the right offset, then KVM hangs restoring devices).
6. Done (2026-11-27): mako, clipboard history, emoji picker, screenshots, recording, webcam photo, cheat sheet, iwd + bluez + TUIs; see step 2. Tested in `arch`. VM snapshot `tools`. Hardware only: recording (gsr refuses llvmpipe; stop/notify logic tested with a fake gsr), webcam capture (no camera in QEMU; no-camera notification tested, capture pipeline with ffmpeg `testsrc`), WiFi and bluetooth (no adapters: impala says "No adapter found", bluetui exits).
7. Done (2026-11-28): Granite palette in `theme/colors`, `workstation-theme` renders `theme/templates/` for hyprland, waybar, mako, fuzzel, hyprlock, ghostty, btop; JetBrainsMonoNL Nerd Font, Adwaita cursor, GTK/Qt dark; see step 2. Tested in `arch` (incl. swapping the accent live). VM snapshot `theme` (replaced `hyprland`, `tools`).
8. Done (2026-11-28): Fedora on paper, see step 3. All Fedora lists install in a `fedora:latest` container (COPR sdegler/hyprland instead of solopasha, impala + bluetui from COPRs, ffmpeg swap, dnf5 snapper actions). `hibernate`/`network` scripts Arch-only until their Fedora TODOs. No Fedora VM (Rutger: only has to be theoretically correct).

Not in the VM, Rutger on hardware: battery/charger, lid, hibernate, real webcam, screen recording, WiFi, bluetooth, real monitors, GPU performance.

## 1. Test machines

- Hyprland in a VM: works headless on software rendering (llvmpipe) with `test/vm` (QEMU/KVM, no GPU needed; checked 2026-11-21: Hyprland 0.57.2 starts, keys via QMP, screenshots). Good for install runs, configs, bar, binds, hyprlock; not for performance. virgl (Hyprland wiki "Running in a VM") only on a host with a GPU.
- `test/vm arch`/`arch-luks`: real archinstall (UEFI, systemd-boot, btrfs), so boot and snapshot work is testable. `arch-luks` adds `console=ttyS0 console=tty0 loglevel=7` (VM only) so `up` can see the LUKS prompt coming on serial.
- No Fedora test VM: Fedora only has to be theoretically correct (package names via `docker run --rm fedora dnf info`).

## 2. Desktop base (replaces what Omarchy provides)

- Done (part 2): paru; snapper (`install/snapper.sh`: weekly timer drop-in in `system/`, `TIMELINE_LIMIT_WEEKLY=3`, `NUMBER_LIMIT=10` = 5 updates since pre and post count separately); bootable snapshots (`install/systemd-boot.arch.sh`); no quiet/splash, no Plymouth, default stop timeouts; session (`install/login.sh`, `.zprofile`).
- Bootable snapshots: systemd-boot + own entries (2026-12-05, replaced Limine + limine-snapper-sync). Why: Easy Anti-Cheat Linux v2 (Fortnite) wants Secure Boot + measured boot, Limine has no measured boot (issue #1).
  - Kernels live on the FAT ESP, not in the btrfs snapshot: a plain `rootflags=subvol=<snapshot>` entry would boot the current kernel against the snapshot's old `/usr/lib/modules`. So each snapshot gets a kernel + initramfs copy.
  - `workstation-boot-sync` (root, `system/usr/local/bin/`) writes every entry: `workstation-<pkgbase>.conf` per `/boot/vmlinuz-<pkgbase>` + initramfs (cmdline from `/etc/kernel/cmdline` + `/etc/kernel/cmdline-<pkgbase>`; live resume args only on `linux`; pacman hook `95-workstation-boot` adds/drops them with the kernel) and `workstation-snapshot-N.conf` per pinned snapper root snapshot (subvol → snapshot, `systemd.volatile=overlay noresume`, `systemd-remount-fs` masked: it fails remounting the overlay `/`; `boot.mount`/`boot.automount` masked: ESP unmounted, so a kernel update in a snapshot session lands in the overlay, not on the live kernel); live first, snapshots newest first (`sort-key` + `version`). `pin N` copies `/boot/vmlinuz-linux` + `initramfs-linux.img` to `/boot/snapshots/<sha256>/` (dedup) and records the hash in `/.snapshots/N/workstation-boot`. Drops entries without a pin and unreferenced pin dirs. No-op when booted into a snapshot (`/` is an overlay).
  - Snapper plugin `system/usr/lib/snapper/plugins/50-workstation-boot`: create → pin + sync, delete/modify → sync; delete-pre removes the marker (snapper only rmdirs an empty snapshot dir). snap-pac's post snapshot (`zz-`) runs after the mkinitcpio hook (`90-`), so the pin matches.
  - `install/systemd-boot.arch.sh` (after `hibernate.arch.sh`): systemd initramfs (archinstall's udev HOOKS → `systemd`, `sd-vconsole`, `sd-encrypt`, + `sd-volatile`), seeds `/etc/kernel/cmdline` once from `/proc/cmdline` (no quiet/splash/resume args; `cryptdevice=` → `rd.luks.name=`), `bootctl install`/`update`, `systemd-boot-update.service`, loader.conf default live + timeout 3, deletes archinstall's entries.
  - `sd-volatile` (`system/etc/initcpio/install/`): mkinitcpio's systemd hook lacks `systemd-volatile-root.service` + overlay.
  - ESP size: ≥ 2 GB for the per-snapshot kernel copies.
- Optional group `gaming-secure-boot` (Arch, 2026-12-06, issue #1): entry "Gaming (Secure Boot)" for Easy Anti-Cheat Linux v2 next to the default.
  - Omarchy's repo appended after Arch + chaotic-aur (they win shared names; checked: `-Syu` takes nothing from it, no foreign package in it), key via WKD, fingerprint pinned by `--lsign-key`. Only `linux-omarchy` + `systemd-boot-omarchy-signed` from it, never Omarchy scripts.
  - db: own sbctl keys + `--microsoft` + Omarchy Root CA (`install/optional/gaming-secure-boot/`, staged in sbctl's `custom/db`). Enrolled only in Setup Mode, else a hint; no `--firmware-builtin` (Omarchy skips it on ASUS/Gigabyte anyway).
  - ESP loader = Omarchy-signed systemd-boot (bootctl prefers `.signed`, so `systemd-boot-update` keeps it), checked with `sbverify` against the CA. Arch `linux` + snapshot copies signed with the own db key (`sbctl sign -s`, mkinitcpio post hook); `/etc/initcpio/post/sbctl` skips `vmlinuz-linux-omarchy*` (else a second signature).
  - Gaming cmdline `/etc/kernel/cmdline-linux-omarchy`: `lockdown=integrity iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1`. No `lsm=` (linux-omarchy's `CONFIG_LSM` has bpf), no `amd_iommu=on` (not a valid value, AMD-Vi is on by default).
  - Tested in `arch` (OVMF Secure Boot, swtpm, `intel-iommu`): enroll, SB on, default/gaming/snapshot entries boot into Hyprland, gaming: `[integrity]`, bpf LSM, kexec disabled, IOMMU groups DMA-FQ; rerun no re-enroll; `pacman -S linux` re-signs, omarchy kernel untouched. EAC itself only on hardware.
  - TODO NVIDIA: `linux-omarchy-nvidia-open` needs an older nvidia-utils than Arch's; the script refuses with the `nvidia` group.
  - Hardware: firmware Setup Mode (clear/reset-to-setup Secure Boot keys), rerun install.sh, Secure Boot on. Omarchy CA isn't on Epic's public key list yet: verify EAC on hardware.
- Session pitfall: with plain autologin a Hyprland crash while locked respawns an unlocked session, hence autologin once per boot (`/run/workstation-autologin`).
  - Crash while locked (checked part 5): `start-hyprland` restarts Hyprland in safe mode, still locked ("lockscreen app died" screen, a new hyprlock can't take over). Unlock from another tty: `hyprctl --instance 0 eval 'hl.clear_crashed_lockscreen()'`.
- Fonts: `JetBrainsMonoNL Nerd Font` (the real family name, no space before NL) in waybar, mako, fuzzel, hyprlock, ghostty, GTK monospace; `noto-fonts-emoji` for emoji. Arch: `ttf-jetbrains-mono-nerd` (232 MB, all variants; nothing smaller packaged).
- Done (part 3): `.config/hypr/`, `.config/uwsm/env`, `bin/workstation-launch-or-focus [--tui] CLASS CMD` (TUIs in ghostty with class `org.workstation.<name>`).
- Monitors (`.config/hypr/monitors.lua`): Hyprland's Lua `monitor.added`/`removed` events instead of a socket2 daemon. Unknown monitor (not in the host file, another one already on) → `workstation-monitors ask <output>` (fuzzel: extend right/left/above, mirror, only this monitor, disable); Super+Ctrl+D = `workstation-monitors` (pick a monitor first). Order: host file order, then left to right; never disables every screen.
- Host files: `.config/hypr/hosts/<hostname>.lua` call `require("monitors").set({...})` with the monitors in order. Names `rutger-desktop` / `rutger-laptop` (dev-env: `rutger-*-omarchy`): set that hostname at install. TODO: real modes/positions/scales from dev-env's untracked `monitors.lua` on each machine; desktop order assumed DP-1, DP-2, HDMI-A-1 (left to right).
- Machine type: `workstation-machine` prints `laptop` (a power supply of type Battery without scope Device) or `desktop`. Idle and bar use it; `workstation-machine battery` prints the battery's sysfs dir. QEMU 11 has no battery device: test with a fake dir (`BAT0/{type,scope,uevent}`, charger `ucsi-source-psy-*/{online,voltage_now,current_max}`) via `WORKSTATION_POWER_SUPPLY=<dir>` (also `systemctl --user set-environment` + restart waybar).
- Bound to scripts later parts must provide (exact names): `workstation-power-menu` (Super+Esc), `workstation-cheatsheet` (Super+F1, binds carry descriptions: `hyprctl binds`), `workstation-idle-toggle` (Super+Ctrl+I), `workstation-battery-menu` (Super+Ctrl+P), `workstation-screenshot` (Super+Ctrl+S, Print), `workstation-record` (Super+Ctrl+R), `workstation-clipboard` (Super+Ctrl+V), `workstation-emoji` (Super+Ctrl+E), `workstation-webcam` (Super+Ctrl+C). Packages for the binds: step 4 part B; `workstation-clip-share` (Super+C).
- Done (part 4): waybar via its own user unit (`install/waybar.sh` enables it, `graphical-session.target` from uwsm), `.config/waybar/`. Clock `%a %d %b %H:%M` (waybar's fmt has no `%-d`: `08`, `%e` gives a double space). Bluetooth hides itself without a controller, mpris without a player. waybar RSS ~48 MB.
  - Battery: `workstation-battery` (bar JSON, `--details` for `workstation-battery-menu` = fuzzel list, also on click). Reads the battery's `uevent`: watts from `POWER_NOW` or `CURRENT_NOW`×`VOLTAGE_NOW`, time from `ENERGY_*`/`POWER_NOW` or `CHARGE_*`/`CURRENT_NOW` (absolute values, some report negative). Charger: first online supply with `voltage_now` + `current_max` (UCSI `ucsi-source-psy-*`: negotiated PD voltage + the source's current limit); otherwise while charging what goes into the battery. `/sys/class/typec` (`usb_power_delivery`) only lists the source's capabilities, not the contract: unused. TODO on the laptop: check what it exposes.
  - Claude usage: `workstation-claude-usage`, `GET https://api.anthropic.com/api/oauth/usage` with `anthropic-beta: oauth-2025-04-20` and Claude Code's token from `~/.claude/.credentials.json` (header via stdin); `five_hour`/`seven_day` `.utilization` + `.resets_at` (checked 2026-11-27). Every 5 min, cached 4 min in `$XDG_RUNTIME_DIR`. Never refreshes the token (rotating refresh tokens would log Claude Code out): expired → hidden until Claude Code runs again.
  - Tailscale: `workstation-tailscale-status` (`tailscale status --json`: `BackendState`, exit node peer), hidden without tailscale.
- Launcher and menus: fuzzel (also power menu, monitor popup, emoji, clipboard via cliphist). Lighter than walker, no background service.
- Done (part 6): menus and tools.
  - Notifications: mako (`.config/mako/config`), started by D-Bus activation (the package's `fr.emersion.mako.service` → `mako.service`), no enable needed.
  - `workstation-clipboard`: cliphist list in fuzzel → `wl-copy`. Store watcher: own user unit `cliphist.service` (Fedora's package ships none) on `graphical-session.target`, enabled by `install/clipboard.sh`.
  - `workstation-emoji`: `/usr/share/unicode/emoji/emoji-test.txt` (`unicode-emoji`, 1 MB, same name on Fedora), fully-qualified only, copies (no typing: ydotool can't type non-ASCII). Color emoji font `noto-fonts-emoji`.
  - `workstation-screenshot`: slurp → grim → satty; Enter = copy + save to `~/Pictures/Screenshots` + close.
  - `workstation-record`: slurp (`-o`: click an output for all of it) → gpu-screen-recorder in transient user unit `workstation-record` (KillSignal=SIGINT; the GSR replay also runs gpu-screen-recorder, so no pkill), desktop audio, `~/Videos`; `ExecStopPost` notifies saved/failed. TODO on hardware: a real recording; maybe a bar indicator while recording.
  - `workstation-webcam`: first `/sys/class/video4linux/*` with index 0, largest MJPEG size (else the camera's current mode), drops 10 frames, `~/Pictures/Webcam/<timestamp>.jpg`, `wl-copy -t image/jpeg`, imv. TODO on the laptop: size detection, exposure after 10 frames.
  - `workstation-cheatsheet`: `hyprctl -j binds` → `SUPER CTRL W   WiFi` in fuzzel.
  - Network: iwd only authenticates (`EnableNetworkConfiguration` off, its default); systemd-networkd + resolved from the base install (archinstall's ISO network config: `20-ethernet/wlan/wwan.network`) do DHCP on every link. `install/network.arch.sh` enables iwd + bluetooth. TUIs impala, bluetui, wiremix (bar clicks open the same).
- Done (part 5): lock and idle.
  - hyprlock (`.config/hypr/hyprlock.conf`), PAM `/etc/pam.d/hyprlock` from the package (includes `login`).
  - hypridle: one user unit on both machines; drop-in `hypridle.service.d/machine.conf` (real dir via `workstation-stow`: systemd ignores symlinked drop-in dirs) starts `hypridle-laptop.conf` (sources `hypridle.conf` + dim 270s, lock + suspend-then-hibernate 300s) on a laptop, else plain `hypridle.conf` (lock before sleep only, `inhibit_sleep = 3` waits for the lock; logs "No rules configured", harmless).
  - Idle inhibit: fullscreen window rule + `workstation-idle-toggle` (transient user unit `workstation-idle-inhibit` holding `systemd-inhibit --what=idle`, hypridle honors it; no-op on desktop), bar `custom/idle` (signal 8) only while on.
  - `workstation-power-menu`: Lock (`loginctl lock-session`), Suspend (laptop: suspend-then-hibernate), Reboot, Shutdown, Logout (`uwsm stop`).
  - Laptop (`install/hibernate.arch.sh`): logind lid → suspend-then-hibernate, `HibernateDelaySec=30min`, `HibernateOnACPower=no` (Omarchy's old values), swapfile `/swap/swapfile` = RAM size in subvolume `/swap` (nested in `@`, so not in snapshots), fstab. `workstation-boot-sync` adds `resume=UUID= resume_offset=` (+ `rtc_cmos.use_acpi_alarm=1` on s2idle) to the live entry on every sync (the systemd initramfs resumes by itself). Snapshot boot entries have no resume args.
  - pm_freeze_timeout/image_size and the btusb sleep hook: optional group `power-management` (laptop).
  - TODO on the laptop: lid, dim (backlight via brightnessctl), suspend-then-hibernate cycle, hibernate resume.
- Wallpaper: hyprpaper.
- Monitor popup memory: `~/.local/state/workstation/monitors`, one `<choice> <description>` line per monitor (description = make model serial; outputs without one, like headless, by name), reapplied silently on reconnect.
- Done (part 7): theming. No theme switcher.
  - `workstation-theme` (also `install/theme.sh`): `theme/colors` → `theme/templates/*` → `~/.config/workstation/theme/` (generated, not in git), included by hyprland (`dofile`), waybar (`@import` relative to `~/.config/waybar`: GTK doesn't resolve the stow symlink), mako/fuzzel (`include=`), hyprlock (`source =`), ghostty (`config-file =`, 16 ANSI colors, brights = normals). btop has no include: theme file in `~/.config/btop/themes/`, `color_theme` set in `btop.conf` by `install/theme.sh`. Then reloads what runs: `hyprctl reload`, waybar/ghostty SIGUSR2, `makoctl reload` (fuzzel, hyprlock, btop read it on start).
  - Accent amber: active border, focused workspace, fuzzel selection + border, ghostty selection, mako border, hyprlock check ring.
  - GTK: gsettings `color-scheme prefer-dark`, `gtk-theme Adwaita-dark`, cursor Adwaita 24 (also `XCURSOR_THEME` in uwsm env), monospace font. Qt: `QT_QPA_PLATFORMTHEME=gtk3` (follows GTK). Not tested: GTK/Qt apps (none installed yet).

## 3. Fedora specifics

Checked on paper 2026-11-28 against Fedora 45: `setup_repos` + every list installed in a `fedora:latest` container, all 39 packages OK (part B: see below). No Fedora VM yet.

- Repos (`install/distro/fedora.sh`): RPM Fusion free + nonfree, COPRs, then `dnf swap ffmpeg-free ffmpeg --allowerasing` (also replaces the `-free` libs; no-op on rerun). `dnf5-plugins` for `dnf copr`. dnf replaces paru, COPRs replace chaotic-aur/AUR.
- Same name, Fedora repos (`packages.lst`): bat, bluez, brightnessctl, btop, cliphist, dconf, eza, file, fuzzel, gcc, git-delta, grim, gsettings-desktop-schemas, imv, iwd, jq, lazygit, less, libnotify, make, mako, neovim, nodejs, pipewire, playerctl, ripgrep, slurp, snapper, tmux, tree-sitter-cli, unicode-emoji, unzip, waybar, wiremix, wireplumber, wl-clipboard, zoxide, zsh. RPM Fusion: ffmpeg.
- Same name, COPR (`packages.lst`): `sdegler/hyprland` (hyprland, hypridle, hyprlock, hyprpolkitagent, uwsm, xdg-desktop-portal-hyprland, satty; solopasha/hyprland has no F45 build), `scottames/ghostty`, `brycensranch/gpu-screen-recorder-git` (gpu-screen-recorder), `mineiro/utility-belt` (impala), `seaweed/bluetui`, `atim/starship`, `lihaohong/yazi`. sdegler also ships waybar + cliphist; Fedora's won (same version).
- Other names (`packages.fedora.lst`): adwaita-cursor-theme, fd-find, gh, google-noto-color-emoji-fonts, nodejs-npm, pipewire-pulseaudio, wget2-wget; Qt gtk3 platform theme is in `qt6-qtbase-gui` (pulled in).
- Install scripts: `fonts.fedora.sh` (JetBrainsMonoNL Nerd Font from the pinned release, sha256 checked; Fedora has only plain `jetbrains-mono-nl-fonts`, COPR `che/nerd-fonts` is symbols only). `snapper.fedora.sh`: snap-pac equivalent, dnf5 actions plugin (`libdnf5-plugin-actions`; `python3-dnf-plugin-snapper` is dnf4 only) with pre/post snapshots, cleanup "number" (checked in the container with a fake snapper).
- Shared scripts fine on Fedora: login (agetty, `/usr/bin/zsh`), snapper, theme, clipboard (own unit, Fedora's cliphist ships none), idle, waybar (units present in the Fedora/COPR packages).
- TODO bootable snapshots: `systemd-boot.arch.sh` (mkinitcpio HOOKS, `sd-volatile`) is Arch-only; `workstation-boot-sync` and the snapper plugin assume `/boot/vmlinuz-linux`. Fedora boots GRUB: grub-btrfs (not packaged, install script) or systemd-boot with the sync script ported to dracut/kernel-install. Cmdline without `rhgb quiet` via grubby.
- TODO gaming-secure-boot: Fedora's signed kernel + shim already boot with Secure Boot on stock keys, so only the EAC cmdline via grubby (separate entry).
- TODO hibernate: `hibernate.arch.sh` until Fedora resumes (lid close would cold boot): dracut `resume` module, `resume=`/`resume_offset=` via grubby, SELinux label `swapfile_t` on `/swap/swapfile`.
- TODO network: `network.arch.sh` (iwd + bluetooth). Fedora runs NetworkManager + wpa_supplicant, which fights iwd. Either NM off + systemd-networkd/resolved with archinstall-like `.network` files, or NM's iwd backend (`wifi.backend=iwd`); then iwd + bluetooth as on Arch.
- Part B (2026-11-28): base lists + every optional list resolved together in a `fedora:45` container with `setup_repos` (129 packages, `--assumeno`, upgrade/ffmpeg swap skipped). Extra COPRs: `sneexy/zen-browser`, `lizardbyte/stable` (Sunshine, capital S), `zeno/scrcpy`, `sunwire/envycontrol` (python3-envycontrol), `g3tchoo/prismlauncher`. Vendor repos in `setup_repos`: ONLYOFFICE (repo rpm), VS Code (`/etc/yum.repos.d/vscode.repo`). Other names: yq (= go-yq), google-noto-sans(-cjk)-fonts, hunspell-en-US, kde-connect, openssh-server, moby-engine, onedrive (abraunegg), `/usr/bin/kubectl` (versioned kubernetes1.NN-client), gamemode.i686. Build deps: dbus-devel, pkgconf-pkg-config (workstation-connect). `rust.fedora.sh`: rustup-init (Fedora's rustup has no `rustup` binary). `firewall.fedora.sh` removes firewalld, then ufw like Arch.
- TODO part B, Arch-only for now: kanata (no package/COPR worth trusting: cargo install or release binary + `kanata.arch.sh` as shared script), ydotool (Fedora ships a root system unit, not a user unit: check its socket perms or ship a user unit), bitwarden (Flatpak or Bitwarden's rpm; bind runs `bitwarden-desktop`), useful-autoclicker (jar via its `build.sh`), magic-wormhole, xdg-ninja, ookla speedtest (packagecloud repo), bun + fnm (installers modify shell rc: need flags), minio-client (`cdn` group: mcli binary from dl.min.io), xdg-desktop-portal-luminous (workstation-connect trackpad), ufw-docker (single script from chaifeng/ufw-docker), proton-ge-custom + epic-games-launcher (`gaming`), sudoedit via sudo-rs (Fedora's sudo-rs has no sudoedit-rs, so `sudo-rs.sh` links sudo + visudo only on both).
- TODO user `network-online.target` (part B): waits on networkd's `OnlineState`; with NetworkManager (network TODO) it times out after 30s, use `nm-online -q` then. Same for `workstation-update-self.service`'s `ExecCondition` (would skip every run).
- TODO terminal layer: claude-code (Arch: AUR; Fedora: native installer, but `DISABLE_AUTOUPDATER` in `.claude/settings.json` would freeze it) and prettier (conform's markdown formatter; Fedora: only via npm) are Arch-only. Terminal packages resolved with `dnf install --assumeno` against F45 + the two COPRs (2026-11-28), not installed.
- TODO `test/vm fedora`.
- TODO GPU: `workstation-dgpu-run` sets prime-run's env by hand (Arch only); Fedora's akmod-nvidia untested, needs `nvidia-open`-like kmod choice + Secure Boot signing.

## 4. Port from dev-env

- Done (2026-11-28): terminal/CLI layer. Tested in `arch` (from snapshot `theme`, not `base`: host disk), rebooted: zsh login shell, starship, tmux via `tmux.service` + ghostty, nvim Lazy sync + mason LSPs, yazi, lazygit, bat.
  - zsh: `.config/zsh` + oh-my-zsh (`install/oh-my-zsh.sh`), `ZDOTDIR` in the system zshenv (`install/zsh.<distro>.sh`: Arch `/etc/zsh/zshenv`, Fedora `/etc/zshenv`), `.zprofile` moved into `.config/zsh` (`uwsm check may-start -q`: tmux panes are login shells). `install/bash.sh` removes the skeleton bash files.
  - Env: `.config/shell/env.sh` (XDG, tool homes, PATH incl. `bin/`), sourced by `.zshenv` and `.config/uwsm/env`; `.config/environment.d/workstation.conf` = same for user units, keep in sync.
  - tmux: tpm + plugins (`install/tmux.sh`), `tmux.service`; catppuccin plugin recolored by `theme/templates/tmux.conf` (its `@thm_*`, set before tpm); `workstation-theme` re-sources tmux.conf.
  - nvim: dev-env's config; colorscheme mini.base16 with `theme/templates/nvim.lua` (onedark dropped). `install/nvim.sh` fetches `nl.utf-8.spl` (else a download prompt on every start, hangs headless).
  - git, starship, bat, lazygit, npm, yazi, `.ssh/config`, `.claude` as-is; ghostty settings merged into `config.ghostty` (font NL, so no ligature flags).
  - Left: starship `custom.workstation` shows `$WORKSTATION_ERROR_FILE`, which only `workstation-update-self` will write. Not installed (optional groups later): bun, pnpm, fnm, rustup (rust.lua, rustfmt), docker, kubectl (oh-my-zsh plugins skip them), plantuml (preview.nvim). `:checkhealth` over ssh: only luarocks (no plugin needs it) and missing LANG/TERM of the ssh session.
- Done (2026-11-28): part B, apps + install scripts + optional groups. Tested in `arch` from snapshot `theme` with heavy packages stripped from the guest's lists (host disk): install.sh, rerun (no-op, exit 0), reboot.
  - Base apps (`packages*.lst`): chromium (webapps), firefox, zen-browser, bitwarden, VS Code, ONLYOFFICE (`.local/share/applications/onlyoffice-desktopeditors.desktop`: `--system-title-bar`), evince, mpv, gparted, gpu-screen-recorder-ui (Super+C), useful-autoclicker (Alt+F6), kanata, ydotool, sudo-rs, ufw, rustup + pkgconf, spotatui (Arch: spotatui-bin, Fedora: upstream release tarball), plantuml (preview.nvim), noto fonts + CJK, hunspell en/nl (Zen spellcheck), xdg-desktop-portal-gtk (file chooser), man-db, glow, yq, cloc, hyperfine, mkcert, graphviz, flatpak, udisks2, exfat/dosfs tools, magic-wormhole, xdg-ninja, speedtest. Arch: base-devel (AUR builds; archinstall doesn't install it), multilib enabled in `setup_repos` (steam, lib32-gamemode).
  - Not ported from Omarchy's base (dev-env had them implicitly): gnome-keyring/libsecret (autologin leaves a password keyring locked: needs an empty-password keyring or PAM unlock; VS Code/Chromium store secrets there), printing (cups, avahi), nautilus, libreoffice, swayosd, hyprpicker, power-profiles-daemon, GPU drivers (Omarchy's nvidia setup; laptop AMD iGPU + NVIDIA dGPU, desktop AMD RX 9070 XT).
  - Firewall: `install/firewall.sh` = Omarchy's (ufw deny in, allow out, enabled + `ufw.service`); groups add their rules. `test/vm up` adds a `ufw.service` drop-in allowing SSH from 10.0.2.2.
  - kanata (`kanata.arch.sh`): system unit + caps→esc, sleep hook stops it before suspend; hypridle's `lock_cmd` starts it once hyprlock exits, a polkit rule lets the active local session start `kanata.service`. Tested: lock, suspend, QMP wakeup (kanata stopped), unlock → kanata running, no prompt.
  - ydotool: uaccess udev rule (`system/`), user unit (`ydotool.arch.sh`). Tested: `ydotool key` as the user after reboot.
  - Webapps: `workstation-webapp-install NAME URL ICON_URL` (`chromium --app=URL`, icon in `~/.local/share/applications/icons`), `snapchat.sh`. Tested: launch via `gtk-launch` with a fake chromium.
  - rust (`rust.<distro>.sh`), spotatui config (yq), zen-prefs (`user.js` + autoconfig `workstation.cfg` in `/opt/zen*/`): not run in the VM (toolchain/browser too big for the host disk).
  - Tailscale: `bin/workstation-tailscale-setup` (enable tailscaled, `sudo tailscale login` if logged out, `--operator=$USER`, which only sticks once logged in) for the tailscale, ssh-server, sunshine, workstation-connect groups. Tested up to the login URL.
  - Optional groups: cdn (Arch), discord, docker (new: docker, buildx, compose, docker group, `docker.socket`, ufw-docker on Arch), gaming (+ steam autostart network drop-in), javascript (bun, pnpm, fnm), kubernetes, moonlight, onedrive (+ `.config/onedrive`, memory drop-in), power-management, ssh-server, sunshine, tailscale, workstation-connect. Tested in the VM: tailscale, ssh-server (tailscale step stubbed), javascript, discord.sh, power-management.sh. Others: names + shellcheck only.
  - User `network-online.target` + `network-wait-online.service` (steam drop-in, autostart). Tested: starts in the VM where `systemd-networkd-wait-online` hangs (link stuck configuring).
  - Group conflict: `tailscale` sets `--accept-routes`, `sunshine` turns it off; `tailscale` runs after `sunshine`, so don't pick both on one machine.
  - Not ported: hibernate-unlock (wish: no hibernate-unlock without LUKS), tzupdate (dev-env only deleted Omarchy's sudoers file for it), nwg-displays (own monitor popup), remove-unused-applications/omarchy-bloat/omarchy-shell/ghostty.sh, workstation-vm group.
- Done (2026-11-30): part C, hypr host files, rules, bin scripts, GPU, self-update. Tested in `arch`: install.sh (spotatui.sh skipped: its LTO build OOMs the 2 GB guest), rerun, reboot, no config errors.
  - `autostart.lua`: `launch(workspace, class, cmd)` = window rule `workspace N silent` (off after 60s) + exec, no initial focus for 15s; `after_network` = uwsm service after user `network-online.target`. Desktop: Zen 2, Discord 3; laptop: Zen 1, ghostty+tmux 3, Discord + Snapchat 4, spotatui 5. Tested (hostname rutger-desktop): Zen on 2, focus stays on 1. kdeconnectd started if installed.
  - Laptop host file: eDP-1 60Hz, Hyprland and apps only on the AMD iGPU (`AQ_DRM_DEVICES=/dev/dri/amd-igpu` via `system/etc/udev/rules.d/70-amd-igpu.rules`, Vulkan/CUDA/EGL/GLX/VA-API env keep the dGPU asleep); `workstation-dgpu-run CMD` undoes that + 144Hz until CMD exits. Only parsed in the VM (reload, `udevadm verify`, `hyprctl eval`): hardware.
  - Rules: Arc Raiders launcher/console + roose float.
  - Optional groups `nvidia` (Arch: nvidia-open + early KMS via mkinitcpio + `mkinitcpio -P`; Fedora: akmod-nvidia) and `amd-gpu` (Vulkan). Desktop: AMD RX 9070 XT → `amd-gpu`. Laptop dGPU: no `gaming-secure-boot` (Fortnite desktop only, issue #1).
  - Arch: `kernel-modules-hook` in `setup_repos` before `-Su` (keeps the running kernel's modules after a kernel upgrade), `linux-modules-cleanup.service`.
  - Bin: `workstation-clip-share` (gsr replay → CDN, needs group cdn), `workstation-dgpu-run`, `someclaw-thread` (same name as dev-env: Claude Code skill + Rocky handoffs use it).
  - `workstation-update-self` (= dev-env-update-self), started by `workstation-update-listen` (GitHub push webhook → ntfy.sh topic, streamed; reconnect also syncs), a `.path` unit on local commits + spell file, and a 15-min fallback timer instead of polling every minute (battery): spell-file auto-commit, push local commits, ff, `workstation-stow --adopt` + checkout, `workstation-theme` when theme changed; failure → `~/.local/state/workstation-sync-error` (starship). Tested against a bare remote in the guest: clean no-op, ff + new file stowed, local commit pushed, dirty tree → error file. Diverged = error, by design.
  - Not ported: `dev-env-update` (plain `git pull`, the listener covers it), `hibernate-unlock` (no LUKS), `workstation-vm` (stays in dev-env).

## 5. Decide

- Arch vs Fedora after using both for a while. Drop the loser's `.fedora`/`.arch` files and `install/distro/` entry, or keep both.
- Switch the desktop and laptop from dev-env once the prototype covers daily use.
