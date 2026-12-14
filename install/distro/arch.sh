# shellcheck shell=bash
# Sourced by install.sh. Defines setup_repos, install_packages and remove_packages.

setup_repos() {
  # Steam and the lib32 libraries
  if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
    sudo sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
  fi
  if ! grep -q '^\[chaotic-aur\]' /etc/pacman.conf; then
    sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
    sudo pacman-key --lsign-key 3056513887B78AEB
    sudo pacman -U --needed --noconfirm \
      https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst \
      https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst
    printf '[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n' | sudo tee -a /etc/pacman.conf >/dev/null
  fi
  # Before the upgrade, in its own transaction (pacman only runs hooks it had at the start): keeps the
  # running kernel's modules after a kernel upgrade, else ufw, USB drives etc. break until the next reboot
  sudo pacman -Sy --needed --noconfirm kernel-modules-hook
  sudo pacman -Su --needed --noconfirm paru
}

install_packages() {
  paru -S --needed --noconfirm --useask --skipreview "$@"
}

remove_packages() {
  local package installed=()
  for package in "$@"; do
    pacman -Q "$package" &>/dev/null && installed+=("$package")
  done
  if [ "${#installed[@]}" -gt 0 ]; then
    sudo pacman -Rns --noconfirm "${installed[@]}"
  fi
}
