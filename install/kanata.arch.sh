#!/bin/bash
set -euo pipefail

sudo tee /etc/systemd/system/kanata.service >/dev/null <<'UNIT'
[Unit]
Description=Kanata
Requires=local-fs.target
After=local-fs.target

[Service]
ExecStart=/usr/bin/kanata -c /etc/kanata/kanata.conf
Restart=on-failure
RestartSec=5

[Install]
WantedBy=sysinit.target
UNIT

sudo mkdir -p /etc/kanata
sudo tee /etc/kanata/kanata.conf >/dev/null <<'CONF'
(defcfg
  ;; the default, set explicitly to silence a startup warning
  process-unmapped-keys no
  ;; gpu-screen-recorder ignores kanata's virtual keyboard when it also carries mouse events
  linux-device-detect-mode keyboard-only
  linux-dev-names-exclude ("gsr-ui virtual keyboard")
)

(defsrc)
(deflayermap (base-layer)
  caps esc)
CONF

# kanata's grab surviving suspend leaves the keyboard dead for seconds after resume, so it stops before sleep
# and hypridle's lock_cmd starts it again once hyprlock exits (unlocked). systemd-sleep only runs hooks from /usr/lib.
sudo install -Dm755 /dev/stdin /usr/lib/systemd/system-sleep/kanata <<'HOOK'
#!/bin/sh
[ "$1" = pre ] && systemctl stop kanata.service
exit 0
HOOK

# That start comes from the user's hypridle, without a password prompt
sudo tee /etc/polkit-1/rules.d/50-kanata.rules >/dev/null <<'RULES'
polkit.addRule(function (action, subject) {
  if (action.id == "org.freedesktop.systemd1.manage-units" && action.lookup("unit") == "kanata.service" &&
      action.lookup("verb") == "start" && subject.local && subject.active) {
    return polkit.Result.YES;
  }
});
RULES

sudo systemctl enable kanata.service
