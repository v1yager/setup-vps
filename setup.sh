#!/bin/bash
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "Нужен root" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

USERNAME="krypt1n"
PASSWORD="tjoBVy"

# --- root-часть ---
apt update
apt upgrade -y
apt install -y software-properties-common build-essential curl git

apt-add-repository -y ppa:fish-shell/release-4
apt update
apt install -y fish

adduser --disabled-password --gecos "" "$USERNAME"
echo "$USERNAME:$PASSWORD" | chpasswd
usermod -aG sudo "$USERNAME"
usermod -s "$(command -v fish)" "$USERNAME"

mkdir -p "/home/$USERNAME/.config/fish"
echo 'set -g fish_greeting' >> "/home/$USERNAME/.config/fish/config.fish"
chown -R "$USERNAME":"$USERNAME" "/home/$USERNAME/.config"

# --- пользовательская часть ---
cat > /tmp/user-setup.sh <<'EOF'
#!/bin/sh
set -eu

# Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# bash
echo 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"' >> "$HOME/.bashrc"

# fish
echo '/home/linuxbrew/.linuxbrew/bin/brew shellenv fish | source' >> "$HOME/.config/fish/config.fish"

# Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
. "$HOME/.cargo/env"
rustup component add rust-analyzer

# Neovim
brew install neovim

# LazyVim config
rm -rf "$HOME/.config/nvim"
git clone https://github.com/v1yager/neovim-config.git "$HOME/.config/nvim"
EOF

chmod +x /tmp/user-setup.sh
chown "$USERNAME":"$USERNAME" /tmp/user-setup.sh

runuser -l "$USERNAME" -c "sh /tmp/user-setup.sh"

rm -f /tmp/user-setup.sh
