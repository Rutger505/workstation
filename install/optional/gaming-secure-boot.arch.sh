#!/bin/bash
# Easy Anti-Cheat Linux v2: a second boot entry with Omarchy's signed linux-omarchy behind its signed systemd-boot,
# Secure Boot on with own sbctl keys + Microsoft + Omarchy Root CA in db. The default entry stays Arch's linux, signed with the own key.
set -euo pipefail

die() { echo "gaming-secure-boot: $*" >&2; exit 1; }

if grep -qx nvidia "${XDG_CONFIG_HOME:-$HOME/.config}/workstation/optional-packages.conf"; then
  die "NVIDIA isn't supported yet: linux-omarchy-nvidia-open needs an older nvidia-utils than Arch's, see https://github.com/Rutger505/workstation/issues/1"
fi

ca=$(dirname "$(realpath "$0")")/gaming-secure-boot/omarchy-secure-boot-ca.der
keys=/var/lib/sbctl/keys
omarchy_key=40DFB630FF42BCFFB047046CF0134EE680CAC571

# After the Arch repos and chaotic-aur, so those win for every package they share with Omarchy's repo
if ! grep -q '^\[omarchy\]' /etc/pacman.conf; then
  # An email: pacman-key looks it up in Omarchy's Web Key Directory
  sudo pacman-key --recv-keys pkgs@omarchy.org
  # Fails unless WKD served exactly this key
  sudo pacman-key --lsign-key "$omarchy_key"
  # shellcheck disable=SC2016 # $arch is pacman's
  printf '\n[omarchy]\nServer = https://pkgs.omarchy.org/stable/$arch\n' | sudo tee -a /etc/pacman.conf >/dev/null
fi

# mkinitcpio runs /etc/initcpio/post/sbctl instead of sbctl's own: a second signature would break Omarchy's single-signature kernel
sudo install -d /etc/initcpio/post
sudo tee /etc/initcpio/post/sbctl >/dev/null <<'EOF'
#!/bin/bash
[[ ${KERNELDESTINATION:-$1} == */vmlinuz-linux-omarchy* ]] || exec /usr/lib/initcpio/post/sbctl "$@"
EOF
sudo chmod 755 /etc/initcpio/post/sbctl

# AMD-Vi is on by default and amd_iommu has no "on"; BPF LSM is in linux-omarchy's CONFIG_LSM
echo 'lockdown=integrity iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1' |
  sudo install -Dm644 /dev/stdin /etc/kernel/cmdline-linux-omarchy

# The repo was just added: its list is only fetched together with an upgrade
[ -f /var/lib/pacman/sync/omarchy.db ] || sudo pacman -Syu --noconfirm
sudo pacman -S --needed --noconfirm omarchy-keyring linux-omarchy systemd-boot-omarchy-signed

cert=$(mktemp)
trap 'rm -f "$cert"' EXIT
openssl x509 -inform der -in "$ca" -out "$cert"
omarchy_signed() { sudo sbverify --cert "$cert" "$1" >/dev/null 2>&1; }

# bootctl prefers the .signed loader, but update skips an unsigned one of the same version
loaders=(/boot/EFI/systemd/systemd-bootx64.efi /boot/EFI/BOOT/BOOTX64.EFI)
if ! omarchy_signed "${loaders[0]}" || ! omarchy_signed "${loaders[1]}"; then
  sudo bootctl install
fi
for file in "${loaders[@]}" /boot/vmlinuz-linux-omarchy; do
  omarchy_signed "$file" || die "$file doesn't verify against the Omarchy Secure Boot CA"
done

sudo sbctl create-keys
sudo install -Dm644 "$ca" "$keys/custom/db/omarchy-secure-boot-ca.der"
# Tracked: sbctl's pacman hook re-signs it; mkinitcpio's post hook signs each new one, so snapshot copies are signed too
sudo sbctl sign -s /boot/vmlinuz-linux
sudo find /boot/snapshots -name vmlinuz-linux -exec sbctl sign {} \;

hex() { od -An -tx1 -v | tr -d ' \n'; }
db_var=/sys/firmware/efi/efivars/db-d719b2cb-3d3a-4596-a3bc-dad00e67656f
db=""
if [ -e "$db_var" ]; then db=$(hex <"$db_var"); fi
if [[ $db != *"$(sudo openssl x509 -in "$keys/db/db.pem" -outform der | hex)"* || $db != *"$(hex <"$ca")"* ]]; then
  if [ "$(od -An -tu1 -j4 /sys/firmware/efi/efivars/SetupMode-8be4df61-93ca-11d2-aa0d-00e098032b8c | tr -d ' ')" = 1 ]; then
    # Microsoft's CAs: option ROMs (GPU firmware) and Windows
    sudo sbctl enroll-keys --microsoft --custom
  else
    echo "gaming-secure-boot: Secure Boot keys not enrolled. Clear them in the firmware setup (Setup Mode), boot, rerun install.sh, then turn Secure Boot on." >&2
  fi
fi

sudo /usr/local/bin/workstation-boot-sync
