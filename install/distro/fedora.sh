# shellcheck shell=bash
# Sourced by install.sh. Defines setup_repos and install_packages.

# COPR repos, owner/project
coprs=(
  sdegler/hyprland
  scottames/ghostty
  brycensranch/gpu-screen-recorder-git
  mineiro/utility-belt
  seaweed/bluetui
  atim/starship
  lihaohong/yazi
)

setup_repos() {
  local copr
  sudo dnf install -y dnf5-plugins
  sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
  for copr in "${coprs[@]}"; do
    sudo dnf copr enable -y "$copr"
  done
  sudo dnf upgrade -y --refresh
  # RPM Fusion's ffmpeg conflicts with Fedora's ffmpeg-free libs, which a plain install doesn't replace
  sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing
}

install_packages() {
  sudo dnf install -y "$@"
}
