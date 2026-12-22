#!/bin/bash
set -euo pipefail

cd "$(dirname "$(realpath "$0")")/install"

optional_file="${XDG_CONFIG_HOME:-$HOME/.config}/workstation/optional-packages.conf"

WORKSTATION_DISTRO=$(. /etc/os-release && echo "$ID")
if [ ! -f "distro/$WORKSTATION_DISTRO.sh" ]; then
  echo "Unsupported distro: $WORKSTATION_DISTRO" >&2
  exit 1
fi
export WORKSTATION_DISTRO

# Steps that can't finish here (e.g. a browser sign-in from a TTY) append a line, printed at the end
WORKSTATION_TODO=$(mktemp)
export WORKSTATION_TODO
trap 'rm -f "$WORKSTATION_TODO"' EXIT
# shellcheck source=/dev/null
. "distro/$WORKSTATION_DISTRO.sh"
# Install steps for one machine install their own packages
export -f install_packages

# Files for the other distro are skipped: foo.lst and foo.sh run everywhere, foo.<distro>.lst/.sh only on that distro
for_this_distro() {
  local file name
  for file in "$@"; do
    [ -e "$file" ] || continue
    name=$(basename "$file")
    name=${name%.*}
    case "$name" in
      *.*) [ "${name##*.}" = "$WORKSTATION_DISTRO" ] && echo "$file" ;;
      *) echo "$file" ;;
    esac
  done
}

select_optional_groups() {
  local groups current preselect="" i=0 selected
  groups=$(for file in $(for_this_distro optional/*); do name=$(basename "${file%.*}"); echo "${name%%.*}"; done | sort -u)
  mkdir -p "$(dirname "$optional_file")"
  # Without a terminal (e.g. over ssh in test/vm) keep the saved choice, none on the first run
  if [ ! -t 0 ]; then
    touch "$optional_file"
    return
  fi
  current=$(cat "$optional_file" 2>/dev/null || true)

  while read -r group; do
    i=$((i + 1))
    if grep -qxF "$group" <<<"$current"; then
      preselect+="pos($i)+toggle+"
    fi
  done <<<"$groups"

  # fzf returns the item under the cursor when nothing is marked, so an empty selection needs become(true)
  selected=$(fzf --multi --prompt="Optional packages: " \
    --header="SPACE to toggle, ENTER to confirm" \
    --bind "load:${preselect}first" \
    --bind "j:down,k:up,ctrl-a:select-all,ctrl-d:deselect-all,space:toggle" \
    --bind 'enter:transform:[ "$FZF_SELECT_COUNT" -eq 0 ] && echo "become(true)" || echo accept' \
    --preview 'cat optional/{}.* 2>/dev/null | head -n 50' \
    <<<"$groups")

  echo "$selected" >"$optional_file"
}

link_configs() {
  # Missing directories get folded into a symlink to the repo, and apps write keys, credentials and unit links into these
  mkdir -p -m 700 "$HOME/.ssh" "$HOME/.claude" "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/.config/systemd/user"
  ../bin/workstation-stow
}

# Files outside $HOME, which stow can't link: copied, so a file deleted from system/ stays on the machine
install_system_files() {
  local file mode
  while IFS= read -r -d '' file; do
    mode=644
    [ -x "$file" ] && mode=755
    sudo install -Dm"$mode" "$file" "/${file#../system/}"
  done < <(find ../system -type f -print0)
}

setup_repos
install_packages fzf stow git
link_configs
select_optional_groups

mapfile -t lists < <(for_this_distro packages.lst "packages.$WORKSTATION_DISTRO.lst")
mapfile -t scripts < <(for_this_distro ./*.sh)
while read -r group; do
  [ -n "$group" ] || continue
  mapfile -t -O "${#lists[@]}" lists < <(for_this_distro "optional/$group.lst" "optional/$group.$WORKSTATION_DISTRO.lst")
  mapfile -t -O "${#scripts[@]}" scripts < <(for_this_distro "optional/$group.sh" "optional/$group.$WORKSTATION_DISTRO.sh")
done <"$optional_file"

mapfile -t packages < <(sed 's/#.*//; s/[[:space:]]*$//' "${lists[@]}" | grep .)
if [ "${#packages[@]}" -gt 0 ]; then
  install_packages "${packages[@]}"
fi

mapfile -t removed_lists < <(for_this_distro packages-removed.lst "packages-removed.$WORKSTATION_DISTRO.lst")
mapfile -t removed < <(sed 's/#.*//; s/[[:space:]]*$//' "${removed_lists[@]}" | grep .)
remove_packages "${removed[@]}"
# Units enabled from removed packages leave dangling links
find "$HOME/.config/systemd/user" -path '*.wants/*' -xtype l -delete
sudo find /etc/systemd/system -xtype l -delete

install_system_files
# udev reads only the compiled hwdb.bin, not the files in hwdb.d
sudo systemd-hwdb update

for script in "${scripts[@]}"; do
  echo "Running $script"
  "./$script"
done

# What this machine was installed from, test/vm compares it with the working tree
mkdir -p "$HOME/.local/state/workstation"
../test/install-manifest >"$HOME/.local/state/workstation/installed"

if [ -s "$WORKSTATION_TODO" ]; then
  echo "Left to do:"
  sed 's/^/- /' "$WORKSTATION_TODO"
fi
echo "Done. Reboot to start the session."
