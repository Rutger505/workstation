# workstation

My own desktop environment: Hyprland, packages, dotfiles linked with GNU Stow, and a few scripts. No Omarchy: every piece of the desktop is configured here. Runs on Arch and Fedora from the same branch.

Runs on the laptop, the desktop and (headless) the rocky VM. Fedora gaps: [#12](https://github.com/Rutger505/workstation/issues/12).

## Open decisions

- Arch vs Fedora after using both for a while. Drop the loser's `.fedora`/`.arch` files and `install/distro/` entry, or keep both.

## Install

Start from a minimal Arch (archinstall, no desktop profile, network: "Copy ISO network configuration"; NetworkManager gets replaced by iwd + systemd-networkd) or Fedora Everything (minimal install) system with a user that has sudo.

```bash
ssh-keygen -t ed25519 && cat ~/.ssh/id_ed25519.pub   # add at https://github.com/settings/ssh/new
git clone git@github.com:Rutger505/workstation.git ~/.local/share/workstation
~/.local/share/workstation/install.sh                 # then reboot
```

`install.sh` is safe to rerun. It asks for the optional groups (`install/optional/`) and remembers the choice in `~/.config/workstation/optional-packages.conf` (without a terminal it keeps that choice).

Run from the TTY right after the install, the browser sign-ins adapt: Tailscale shows a QR code to approve on the phone, OneDrive (needs the redirect URL pasted back) is skipped. workstation-connect's log upload key is fetched from the rocky VM over SSH, which needs this machine's key authorized there. What's left is listed at the end; rerun `install.sh` from the desktop to finish it.

## Testing

`test/vm` runs a headless QEMU/KVM test VM (UEFI via OVMF, Secure Boot in setup mode, TPM 2.0 via swtpm); Hyprland renders in software (llvmpipe), so no GPU is needed.
Distros: `arch` (btrfs + systemd-boot, like the desktop) and `arch-luks` (same with LUKS root, like the laptop). Host needs bun, qemu, edk2-ovmf, swtpm, sshpass.
`VM_GUI=1` opens an SDL window per guest output (guest GPU via virgl on the host's Mesa OpenGL; a click grabs mouse and keyboard so Super reaches the guest, Ctrl+Alt+G releases), `VM_SCREENS=N` gives the guest N active outputs.

```bash
test/vm arch install            # system image from scratch: archinstall from the latest ISO (test/archinstall/), then install.sh
test/vm arch up                 # throwaway layer on that image, SSH on 127.0.0.1:2222 (arch-luks: 2223, passphrase typed for you)
test/vm arch ssh                # user arch, password arch
test/vm arch sync               # working tree to the guest, then: test/vm arch ssh '~/.local/share/workstation/install.sh'
test/vm arch key meta_l-q       # press keys (QEMU key names)
test/vm arch shot /tmp/s.png    # screenshot
test/vm arch down               # stop, the layer is gone
```

## Wishes

What it must do, not how.

### System

- Arch AUR helper: paru (not yay), search results reversed: most relevant at the bottom.
- Btrfs root with snapshots.
  - Automatic snapshot once a week; always keep at least one that is a week or older.
  - Snapshot around every package update, keep the last 5. Separate from the weekly ones: failed-update retries only rotate among themselves (Omarchy's "retention of 5" problem: 3 retries = 3 snapshots, useful old ones gone).
  - Boot any snapshot from the boot menu: hidden by default, hold Space at power-on to show it.
- No boot/shutdown eye candy: no Plymouth, no quiet boot, no splash, no graphical login manager.
  - Raw kernel + systemd logs on boot and shutdown, so a service hanging on its stop deadline is visible.
  - Keep systemd's default stop timeouts; seeing the hang is the point, not hiding it.
- Disk encryption: chosen per machine at install. Desktop: none. Laptop: probably none. Everything must work with and without LUKS.
  - With LUKS: plain console passphrase prompt, the only thing typed at boot.
  - Without LUKS: nothing typed at boot, autologin straight into Hyprland (OK for the desktop at home).
- Login: no password on the TTY at boot; Hyprland starts on its own.
- Keyring: gnome-keyring with an unencrypted default keyring (nothing to unlock it with at autologin), so apps like Discord and Chromium keep their secrets without a prompt.
- Crashes are never silent: a critical notification for every core dump (any user, system services by unit name), every failed service (system and user, also ones that failed during boot) and every out-of-memory kill (kernel OOM killer or systemd-oomd, system and user units). One per program/unit per minute, so crash loops don't spam. Clicking it opens claude on that crash.
- A failing sync of this repo (`workstation-update-self`) is never silent either: a notification with the reason (uncommitted changes, diverged, fetch/push/stow failed), again every 15 minutes until it works. Without internet nothing is shown. Packages, install scripts or system files newer than the last `install.sh` run: a reminder with how long ago that run was (30m, 2h, 1.5d, 4d), every hour until it has run again.
- DNS: on the home LAN both AdGuard Home instances (192.168.178.205/.206) instead of the router's DNS, on any other network its own DNS. Detected per link by AdGuard's homelab rewrite answering over that interface, so Tailscale's LAN route on the laptop doesn't count as home.

### Hyprland

- Idle, laptop only: dim screen to 10% at 3m. No machine locks by itself.
- Locked laptop on battery: suspends after 10 s without touchpad, mouse or keyboard input, also when music plays. Not on a charger or with idle inhibit on.
- Laptop on battery: CPU prefers low power, unused PCI devices sleep, fewer disk flushes. Back to the defaults on a charger, switches by itself.
- Desktop: no idle actions at all, never dims by itself (Sunshine, SSH). Wakes on LAN (magic packet) and keeps 192.168.178.190 next to its DHCP address, so the zeroclaw VM can start it.
- Desktop: GPU Screen Recorder runs from boot with the replay buffer on, so Super+C always has a clip to save. Not on the laptop (battery).
- Laptop: a fullscreen app (video, game) keeps it from dimming. Super+Ctrl+I toggles idle inhibit by hand.
- Power button on the laptop locks instead of powering off (holding it still cuts the power in firmware).
- Lid close and suspend always lock first. The laptop hibernates after 2 h of suspend (a school break stays a quick resume), on a charger it stays suspended. After a hibernate resume the lock screen opens by itself: the LUKS passphrase was just typed. Not after a plain suspend, a failed hibernate or without LUKS.
- Workspaces bound to monitors: monitor 1 gets workspace 1, monitor 2 gets 2, ...; the last configured monitor gets all the rest (e.g. 5-9 on a 4-monitor setup). The display panel can move any of them to another monitor; every monitor keeps at least one.
  - Laptop with only its own screen: it gets 1-9.
  - New monitor plugged in: a popup asks what to do (e.g. extend + move workspaces, mirror, external only, ignore); workspaces move per that choice. Asked only the first time per monitor; the choice is remembered and reapplied on reconnect. Super+Ctrl+D (display panel) to change it.
- Tiling for everything, including apps Omarchy floats (Bitwarden etc.). Floating only for real pop-ups/dialogs. Never the scrolling layout.
- No keybindings for theme switching, wallpaper cycling or other ricing; one fixed look.
- Left-hand app launching: every app/tool shortcut reachable with the left hand only, so the right hand stays on the mouse. See Keybindings.
- Keyboard-first apps where possible (e.g. fastify instead of Spotify).
- Font: JetBrainsMono NL Nerd Font (no ligatures).
- Menus, launcher and panels: text 15% larger than the bar, large launcher icons, as narrow as their content allows (no wide, empty boxes).

### Top bar

- Top bar of separate bubbles, floating with the same side gap as the windows, kept low (30px including the 4px above it). A percentage (Claude, phone, volume, WiFi, battery, RAM, CPU) also fills the outline of its bubble clockwise. Every module has its own color; grey = off or muted, red or yellow = needs attention.
- Left: the workspaces of all screens, the same on every screen. Only the focused one is highlighted (urgent: red), click to go there.
- Center: clock as `Wed 18 Nov 10:05` (weekday, date without year, no seconds).
- Right: now playing, system tray (all background apps: Discord etc.), Claude usage, phone (workstation-connect, grey when not connected, red with a warning sign, click: its menu), desktop on/off (laptop only, over Tailscale), Tailscale (grey when off), network (click: WiFi panel), volume (click: audio panel, right click: mute, scroll: volume), bluetooth (click: Bluetooth panel), CPU, RAM, battery.
- Battery always visible: percentage and time left, watts on hover. Time left in hours with one decimal (`3.4h`), in minutes below one hour (`45m`). Hidden on machines without a battery.
- Battery while charging: time until full instead of time left (same format).
- Battery menu (Super+Ctrl+P, laptop only): charger watts, volts and amps (e.g. `65W 20V 3.25A`), not in the bar. Charger values are what USB-C PD negotiated; if the laptop doesn't expose them, fall back to what goes into the battery.
- Claude usage: Claude subscription limits (weekly %, on hover also the 5h session and the reset times; yellow when either is at 90% or more), replaces Omarchy's agent usage panel (Super+Ctrl+U). Without a fresh answer the last numbers stay, grey, with their time on hover. An expired token is refreshed automatically through Claude Code; as long as that fails: yellow with a warning sign. Logged out: red with a warning sign. Click: refresh now, or log in when logged out.
- Rendered by a Quickshell shell (#3) that also takes over notifications, polkit, OSD, menus and the lock screen: features over memory (~200 MB).

### Rest

- App launcher: shell picker like the menus, with icons; fuzzy search over installed apps and webapps (name, generic name, keywords, command), Terminal apps open in ghostty.
- Notifications: plain popups top right on the focused monitor (max 5, action buttons, critical stays until dismissed). No history panel, no Do Not Disturb.
- Polkit: centered password dialog on the focused monitor, Esc cancels.
- Lock screen: just the wallpaper with clock and date at a quarter from the top, password field at three quarters with now playing below it, on every monitor; typing works right away without clicking; wrong password and PAM messages (faillock lockout) in red below the field. Its own Quickshell process (`qs -p ~/.config/quickshell/lock`), only running while locked, so a crash of the shell can't unlock; if the lock itself dies the screen stays locked, and locking again (`loginctl lock-session` from a TTY) starts a new one.
- OSD: volume, mic mute and brightness pill bottom center on the focused monitor, whatever changed them.
- WiFi panel: shell picker like the menus. Connection, IP, ping, packet loss (last 30 s, to 1.1.1.1) and current download/upload speed; on WiFi (no ethernet) also the networks: known, then available, with security and signal.
  - j/k or arrows, Enter connects/disconnects, d forgets, h connects to a hidden network, r rescans, p toggles WiFi, Esc closes.
  - Asks for the password of a new network and of a known one whose password changed.
  - Enterprise (eduroam): username, password and optionally server domain, CA certificate and anonymous identity; PEAP + MSCHAPv2 or TTLS + PAP. Saving asks for the sudo password (iwd's config is root's). A failed login isn't kept.
- Display panel: brightness (backlight, or DDC/CI on external monitors), scale and refresh rate of the selected display. With more displays also a map of the layout (click one to select it, drag it to move it, or Shift + arrows/hjkl for 10 px steps; remembered per combination of displays, with their scale), how the selected one is used (extend, mirror (with more than one to copy: which), only, off) and which display each workspace 1-9 is on. Everything is remembered per monitor, except brightness. j/k or up/down picks a row, h/l or left/right changes it, Esc closes.
- Bluetooth panel: shell picker like the menus, scans while open; adapter power at the top, then Connected, Paired and Available (named devices only) with battery and connecting/pairing state.
  - j/k or arrows, Enter disconnects/connects/pairs (pair = pair, trust, connect), d forgets, p toggles power, Esc closes.
  - Connecting first makes the phone (workstation-connect) let go of the device, else it refuses a second host. It retries for about 15 s while the device is still busy or unreachable after that, or the phone link is still coming back.
  - Pairing works for Just Works devices (headphones, speakers); no PIN/passkey prompt. Pairable is on only while pairing, so the device is bonded (link key stored); a failed pairing says to put the device in pairing mode.
- Audio panel: shell picker like the menus: outputs, inputs (check = default), and the apps playing or recording, each with volume and mute.
  - j/k or arrows, h/l or left/right (or scroll, or drag the slider) changes the volume, up to 100%, Enter or click makes a device the default, m or a click on the icon mutes, w opens wiremix (card profiles, moving one app to another device), Esc closes.
- Menus (power, battery, clipboard, emoji, cheat sheet): shell picker centered on the focused monitor, type to filter, arrows or Ctrl+J/K, Enter picks, Esc cancels.
  - Clipboard history shows images as thumbnails. Images over 5 MB (cliphist's limit) are kept as JPEG, scaled down to 2560 px if needed; pasting right after copying still gives the original.
- Default browser: Zen (links, http/https, HTML files).
  - Desktop: loads all pinned and essential tabs of every space after startup, one at a time, and holds the next one while the tab in front is loading. Laptop: they load when opened.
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
- Tab / Shift+Tab: next / previous floating window (raised)
- Escape: power menu (lock first, then suspend, reboot, shutdown; so Super+Esc, Enter locks)
- V: type clipboard
- C: GSR save replay + share; Shift+C: GSR show/hide
- F1: keybinding cheat sheet; holding a Super combo alone for 1 s shows its binds on the keys of a drawn keyboard and mouse
- X: dismiss newest notification; Shift+X: dismiss all

Apps (Super+Shift):
- T: terminal (left-hand alias of Super+Return)
- B: browser (Zen)
- F: file manager (yazi)
- D: Discord
- S: fastify (was Super+Shift+M, right hand)
- W: Bitwarden
- G: Steam
- Rare apps (Snapchat webapp, Firefox, ...) via launcher only.

System tools (Super+Ctrl):
- W: WiFi panel
- B: Bluetooth panel
- A: audio panel
- T: btop
- D: display panel
- F: TV mode, only the TV (HDMI) on and all workspaces there; again: all screens back (desktop only)
- I: toggle idle inhibit (laptop only; no dim, no suspend while locked)
- P: battery menu (laptop only): charger W/V/A, time to full/left
- S: screenshot region (Print stays as alias)
- R: screen recording start/stop
- V: clipboard history
- E: emoji picker
- C: webcam photo, instant (no preview)

Other:
- Media keys: volume, brightness (5% steps, lowest 5%), play/pause/next

### Theme

Colors and wallpaper in one place (`theme/`), so swapping is cheap: `workstation-theme` applies both.

"Snow leopard": night blues, blue accent, from the wallpaper (`theme/wallpaper.jpg`, a still of a snow leopard paw video). Palette:
- Background `#111a2e`, surface `#18233d`, inactive border `#283a60`
- Text `#dce4f2`, muted `#7a8aad`
- Accent (active border, focused workspace, selection) blue `#7fa8e8`
- Red `#d98a96`, green `#9cbfa3`, yellow `#dcc79a`, blue `#94acd6`, magenta `#b9a0d4`, cyan `#8fbfc8`
- Terminal only (ghostty): bright blue `#6f9cf0`, bright cyan `#7fdcc0`, so paru's `extra` and `aur` are easy to tell apart
- Wallpaper: a still image (swaybg) on every monitor (new ones too), cropped to fill; no video: distracting and costs battery.
- One shape: windows, menus, launcher, notifications, tooltips, polkit and the lock screen's password field share the same rounded corners and 2px outline. Only the OSD is a pill.
- Bar bubbles: same fill as the panels, an outline only for a percentage (the accent outline marks what's active or on top, the bar is always there).
- Same palette everywhere: hyprland, quickshell, ghostty, btop, nvim, GTK/Qt dark.

