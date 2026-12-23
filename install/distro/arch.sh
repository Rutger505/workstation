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
  if package_lists_outdated; then
    # Before the upgrade, in its own transaction (pacman only runs hooks it had at the start): keeps the
    # running kernel's modules after a kernel upgrade, else ufw, USB drives etc. break until the next reboot
    sudo pacman -Sy --needed --noconfirm kernel-modules-hook
    sudo pacman -Su --noconfirm
  fi
  sudo pacman -S --needed --noconfirm paru
}

# Refreshing the lists always comes with an upgrade: Arch doesn't support new packages on top of older libraries
package_lists_outdated() {
  local sync=/var/lib/pacman/sync repo
  for repo in $(pacman-conf --repo-list); do
    [ -f "$sync/$repo.db" ] || return 0
  done
  # Refreshed without a finished upgrade
  pacman -Qu >/dev/null && return 0
  # The directory: the .db files carry the mirror's timestamps
  [ -n "$(find "$sync" -maxdepth 0 -mtime +6)" ]
}

install_packages() {
  # --useask only covers AUR packages, --ask 4 also lets a repo package replace a conflicting one
  paru -S --needed --noconfirm --useask --ask 4 --skipreview "$@"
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
