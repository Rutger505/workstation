#!/bin/bash
set -euo pipefail

[ "$(../bin/workstation-machine)" = laptop ] || exit 0

install_packages powerstat powertop

sudo mkdir -p /etc/systemd/logind.conf.d
printf '[Login]\nHandlePowerKey=lock\n' | sudo tee /etc/systemd/logind.conf.d/power-key.conf >/dev/null

# Hibernating pushes gigabytes to the encrypted swap first, and kswapd0 can't freeze
# mid-write. The default 20s then aborts hibernation and the lid falls back to suspend.
echo 'w /sys/power/pm_freeze_timeout - - - - 60000' | sudo tee /etc/tmpfiles.d/pm-freeze-timeout.conf >/dev/null
sudo systemd-tmpfiles --create /etc/tmpfiles.d/pm-freeze-timeout.conf

# The default image_size (2/5 of RAM) fills the image with page cache, so writing it
# through dm-crypt takes minutes. 0 drops the cache and keeps only app memory.
echo 'w /sys/power/image_size - - - - 0' | sudo tee /etc/tmpfiles.d/pm-image-size.conf >/dev/null
sudo systemd-tmpfiles --create /etc/tmpfiles.d/pm-image-size.conf

sudo install -Dm755 /dev/stdin /usr/lib/systemd/system-sleep/btusb-workaround <<'EOF'
#!/bin/sh
# MT7921 Bluetooth needs ~2.5 s to set up its controller after an S3 resume, and
# removing btusb mid-setup hangs. suspend-then-hibernate starts hibernating 2 s
# after the suspend phase resumes, so wait for hci0 before unloading.
case "$1" in
  pre)
    if [ -d /sys/module/btusb ]; then
      for _ in 1 2 3 4 5; do
        [ -e /sys/class/bluetooth/hci0 ] && break
        sleep 1
      done
      modprobe -r btusb
    fi
    ;;
  post)
    modprobe btusb
    ;;
esac
EOF

sudo install -Dm755 /dev/stdin /usr/lib/systemd/system-sleep/mt7921e-workaround <<'EOF'
#!/bin/sh
# MT7921 wifi times out (-110) resuming from S3, so the driver is reloaded around every sleep.
# suspend-then-hibernate runs pre/post around both phases: the suspend phase's reload is still
# initializing when hibernation starts 2 s later, so wait for its interface before unloading.
# The marker in /run survives a hibernate resume and keeps post from loading a module that wasn't there.
case "$1" in
  pre)
    if [ -d /sys/module/mt7921e ]; then
      for _ in 1 2 3 4 5; do
        ls -d /sys/bus/pci/drivers/mt7921e/*/net >/dev/null 2>&1 && break
        sleep 1
      done
      modprobe -r mt7921e && touch /run/mt7921e-unloaded
    fi
    ;;
  post)
    if [ -e /run/mt7921e-unloaded ]; then
      rm /run/mt7921e-unloaded
      modprobe mt7921e
    fi
    ;;
esac
EOF

# Lower power settings on battery: system/usr/local/bin/workstation-power-tune
sudo systemctl daemon-reload
sudo udevadm control --reload
sudo systemctl enable workstation-power-tune.service
sudo systemctl restart workstation-power-tune.service
