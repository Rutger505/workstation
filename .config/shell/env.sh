# Sourced by zsh and by uwsm (/bin/sh, keep it POSIX). Mirror changes in environment.d/workstation.conf.

path_prepend() {
  case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="$1${PATH:+:$PATH}" ;;
  esac
}

path_append() {
  case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="${PATH:+$PATH:}$1" ;;
  esac
}

export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"

export WORKSTATION="${WORKSTATION:-$XDG_DATA_HOME/workstation}"
export WORKSTATION_ERROR_FILE="$XDG_STATE_HOME/workstation-sync-error"

export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"
export OMNISHARPHOME="$XDG_CONFIG_HOME/omnisharp"

export CARGO_HOME="$XDG_DATA_HOME/cargo"
export RUSTUP_HOME="$XDG_DATA_HOME/rustup"
export PNPM_HOME="$XDG_DATA_HOME/pnpm"
export BUN_INSTALL="$XDG_DATA_HOME/.bun"
export W3M_DIR="$XDG_DATA_HOME/w3m"
export GRADLE_USER_HOME="$XDG_DATA_HOME/gradle"
export DOTNET_CLI_HOME="$XDG_DATA_HOME/dotnet"
export ANDROID_USER_HOME="$XDG_DATA_HOME/android"
export PLATFORMIO_CORE_DIR="$XDG_DATA_HOME/platformio"
export GNUPGHOME="$XDG_DATA_HOME/gnupg"
export VCPKG_ROOT="$XDG_DATA_HOME/vcpkg"

export KUBECONFIG="$HOME/.kube/config"

export FONTCONFIG_PATH="/etc/fonts/"
export FONTCONFIG_FILE="/etc/fonts/fonts.conf"

export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less"

path_append "$HOME/.local/bin"
path_append "$WORKSTATION/bin"
path_append "$VCPKG_ROOT"
path_append "$PLATFORMIO_CORE_DIR/penv/bin"

path_prepend "$XDG_DATA_HOME/JetBrains/Toolbox/scripts"
path_prepend "$PNPM_HOME"
path_prepend "$BUN_INSTALL/bin"
path_prepend "$XDG_DATA_HOME/opencode/bin"
path_prepend "/usr/libexec/imv"
path_prepend "$CARGO_HOME/bin"

# espup installs the Xtensa toolchain under versioned directories
for esp_dir in "$RUSTUP_HOME"/toolchains/esp/xtensa-esp32-elf-clang/*/esp-clang/lib; do
  [ -d "$esp_dir" ] && export LIBCLANG_PATH="$esp_dir"
done
for esp_dir in "$RUSTUP_HOME"/toolchains/esp/xtensa-esp-elf/*/xtensa-esp-elf/bin; do
  [ -d "$esp_dir" ] && path_prepend "$esp_dir"
done
unset esp_dir

# Not ~/.local/bin: that is stowed, so new binaries there would dirty the repo
path_prepend "$XDG_DATA_HOME/esp-tools/bin"

export PATH
unset -f path_prepend path_append
