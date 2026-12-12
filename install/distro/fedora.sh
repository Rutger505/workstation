# shellcheck shell=bash
# Sourced by install.sh. Defines setup_repos, install_packages and remove_packages.

# COPR repos, owner/project
coprs=(
  sdegler/hyprland
  sneexy/zen-browser
  scottames/ghostty
  brycensranch/gpu-screen-recorder-git
  mineiro/utility-belt
  seaweed/bluetui
  atim/starship
  lihaohong/yazi
  lizardbyte/stable
  zeno/scrcpy
  sunwire/envycontrol
  g3tchoo/prismlauncher
  errornointernet/quickshell
)

setup_repos() {
  local copr
  sudo dnf install -y dnf5-plugins
  sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
  sudo dnf install -y https://download.onlyoffice.com/repo/centos/main/noarch/onlyoffice-repo.noarch.rpm
  printf '[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc\n' |
    sudo tee /etc/yum.repos.d/vscode.repo >/dev/null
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

remove_packages() {
  local package installed=()
  for package in "$@"; do
    rpm -q --quiet "$package" && installed+=("$package")
  done
  if [ "${#installed[@]}" -gt 0 ]; then
    sudo dnf remove -y "${installed[@]}"
  fi
}
