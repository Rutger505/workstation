#!/bin/bash
set -euo pipefail

# Entries are built from /etc/kernel/cmdline: /proc/cmdline is a snapshot's when booted into one
if [ ! -f /etc/kernel/cmdline ]; then
  read -ra args </proc/cmdline
  cmdline=()
  for arg in "${args[@]}"; do
    case $arg in
      quiet | splash | BOOT_IMAGE=* | initrd=* | resume=* | resume_offset=* | rtc_cmos.use_acpi_alarm=*) ;;
      # sd-encrypt ignores cryptdevice=<device>:<name>, rd.luks.name= wants the LUKS UUID (archinstall writes a PARTUUID)
      cryptdevice=*)
        device=${arg#cryptdevice=}
        name=${device#*:}
        device=${device%%:*}
        [[ $device == /* ]] || device=$(findfs "$device")
        cmdline+=("rd.luks.name=$(sudo blkid -s UUID -o value "$device")=${name%%:*}")
        ;;
      *) cmdline+=("$arg") ;;
    esac
  done
  echo "${cmdline[*]}" | sudo tee /etc/kernel/cmdline >/dev/null
fi

# archinstall writes a udev initramfs; systemd's resumes by itself and sd-volatile boots read-only snapshots
before=$(grep '^HOOKS=' /etc/mkinitcpio.conf)
sudo sed -i -E '/^HOOKS=/ {
  s/([( ])udev([ )])/\1systemd\2/
  s/([( ])keymap consolefont([ )])/\1sd-vconsole\2/
  s/([( ])encrypt([ )])/\1sd-encrypt\2/
  /[( ]sd-volatile[ )]/! s/([( ])filesystems([ )])/\1filesystems sd-volatile\2/
}' /etc/mkinitcpio.conf

if sudo bootctl is-installed >/dev/null; then
  sudo bootctl update --graceful
else
  sudo bootctl install
fi
sudo systemctl enable systemd-boot-update.service

sudo /usr/local/bin/workstation-boot-sync
printf 'default workstation-linux.conf\ntimeout 3\n' | sudo tee /boot/loader/loader.conf >/dev/null
sudo find /boot/loader/entries -maxdepth 1 -name '*.conf' ! -name 'workstation-*' -delete

if [ "$(grep '^HOOKS=' /etc/mkinitcpio.conf)" != "$before" ]; then
  sudo mkinitcpio -P
fi
