#!/usr/bin/env bash

set -Eeuo pipefail

# Administrator verification
if [[ $EUID -ne 0 ]]; then
  echo "Run the script as root!"
  exit 1
fi

# OS check
if [[ ! -f /etc/os-release ]]; then
  echo "Unable to determine the OS!"
  exit 1
fi

source /etc/os-release

if [[ "$ID" != "ubuntu" && "$ID" != "debian" ]]; then
  echo "Only Ubuntu and Debian are supported!"
  exit 1
fi

USERNAME="krypt1n"
USER_HOME="$(getent passwd "$USERNAME" | cut -d: -f6)"

if [[ -z "$USER_HOME" || ! -d "$USER_HOME" ]]; then
  echo "User not found or home directory missing"
  exit 1
fi

run_as_user() {
  runuser -u "$USERNAME" -- \
    env HOME="$USER_HOME" \
    USER="$USERNAME" \
    LOGNAME="$USERNAME" \
    "$@"
}

silent() {
  "$@" >/dev/null || {
    echo "Ошибка выполнения: $*" >&2
    return 1
  }
}

# Logging
LOG_FILE="/var/log/vps-setup.log"
exec > >(tee -a "$LOG_FILE") 2>&1

install_fish() {
  echo "Install Fish..."

  silent apt update
  silent apt install -y fish

  FISH_PATH="$(command -v fish)"

  if ! grep -Fxq "$FISH_PATH" /etc/shells; then
    echo "$FISH_PATH" >>/etc/shells
  fi

  chsh -s "$FISH_PATH" "$USERNAME"
}

prepare_homebrew() {
  mkdir -p /home/linuxbrew/.linuxbrew

  chown -R "$USERNAME":"$(id -gn "$USERNAME")" \
    /home/linuxbrew/.linuxbrew
}

install_homebrew() {
  echo "Install Homebrew..."

  if ! run_as_user bash -c \
    'command -v brew >/dev/null 2>&1'; then

    silent run_as_user bash -c \
      'NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
  fi
}

configure_homebrew() {
  echo "Configure Homebrew..."

  run_as_user mkdir -p "$USER_HOME/.config/fish"

  run_as_user fish -c \
    'fish_add_path /home/linuxbrew/.linuxbrew/bin /home/linuxbrew/.linuxbrew/sbin'

  run_as_user fish -c \
    'echo "eval (/home/linuxbrew/.linuxbrew/bin/brew shellenv)" >> ~/.config/fish/config.fish'
}

install_rust() {
  echo "Install Rust..."

  if [[ ! -x "$USER_HOME/.cargo/bin/rustup" ]]; then
    silent run_as_user bash -c \
      'curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y'
  fi

  run_as_user fish -c \
    'fish_add_path ~/.cargo/bin'

  silent run_as_user "$USER_HOME/.cargo/bin/rustup" component add rust-analyzer
}

install_neovim() {
  echo "Install Neovim..."

  silent run_as_user /home/linuxbrew/.linuxbrew/bin/brew install neovim

  if [[ ! -d "$USER_HOME/.config/nvim" ]]; then
    silent run_as_user git clone \
      https://github.com/v1yager/neovim-config.git \
      "$USER_HOME/.config/nvim"
  fi
}

main() {
  echo "=== Begin setup VPS ==="

  install_fish
  prepare_homebrew() install_homebrew
  configure_homebrew
  install_rust
  install_neovim

  echo "=== Setup complete! ==="
}

main "$@"

