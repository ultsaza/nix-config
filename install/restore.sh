#!/usr/bin/env bash
# Restore personal data on the fresh NixOS system. Run as ultsaza from kitty:
#   bash nix-config/install/restore.sh gs://<bucket>
# Safe to re-run: each step skips work that is already done.
set -euo pipefail
umask 077
BUCKET=${1:?"バケット名を指定してください（例: gs://migration-xxxx）"}
GPG_TTY=$(tty); export GPG_TTY
cd "$HOME"
step() { printf '\n=== %s\n' "$*"; }
[ "$(id -u)" != 0 ] || { echo "sudo を付けずに実行してください"; exit 1; }

step "1/8 Google Cloud にログイン"
gcloud auth print-access-token >/dev/null 2>&1 || gcloud auth login

step "2/8 鍵を復元（バックアップ時のパスフレーズを入力）"
if [ ! -e .ssh/id_ed25519 ]; then
  mkdir -p nixos-migration
  gcloud storage cp "$BUCKET/keys/keys.tar.gz.gpg" nixos-migration/
  # Decrypt in a throwaway home: gpg's first run in ~/.gnupg would enable
  # keyboxd there, which hides the restored pubring.kbx.
  tmp=$(mktemp -d)
  GNUPGHOME=$tmp gpg --decrypt --no-symkey-cache nixos-migration/keys.tar.gz.gpg > nixos-migration/keys.tar.gz
  GNUPGHOME=$tmp gpgconf --kill all || true
  rm -rf "$tmp"
  gpgconf --kill all || true
  rm -f .gnupg/common.conf
  tar -xzf nixos-migration/keys.tar.gz
  rm -f nixos-migration/keys.tar.gz
  chmod 700 .ssh .gnupg
fi

[ -e .gitconfig ] || gcloud storage cp "$BUCKET/home/gitconfig" .gitconfig

step "3/8 GitHub にログイン"
gh auth status >/dev/null 2>&1 || gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git

step "4/8 シェルの部品"
clone() { [ -e "$2" ] || git clone -q --depth 1 "$1" "$2"; }
clone https://github.com/ohmyzsh/ohmyzsh.git .oh-my-zsh
clone https://github.com/romkatv/powerlevel10k.git powerlevel10k
P=.oh-my-zsh/custom/plugins
clone https://github.com/zsh-users/zsh-autosuggestions.git $P/zsh-autosuggestions
clone https://github.com/zsh-users/zsh-syntax-highlighting.git $P/zsh-syntax-highlighting
clone https://github.com/chrissicool/zsh-256color.git $P/zsh-256color
clone https://github.com/matheusml/zsh-ai.git $P/zsh-ai

step "5/8 デスクトップの設定"
clone_full() { [ -e "$2" ] || git clone -q "$1" "$2"; }
clone_full https://github.com/ultsaza/dotfiles.git dotfiles
[ -e nix-config ] || git clone -q -b nixos https://github.com/ultsaza/nix-config.git nix-config
mkdir -p .config/chezmoi
[ -e .config/chezmoi/chezmoi.toml ] || printf 'sourceDir = "%s/dotfiles"\n' "$HOME" > .config/chezmoi/chezmoi.toml
chezmoi apply --force

step "6/8 壁紙と Downloads"
mkdir -p Pictures/wallpapers Downloads
gcloud storage rsync -r "$BUCKET/Pictures/wallpapers" Pictures/wallpapers
gcloud storage rsync -r "$BUCKET/Downloads" Downloads

step "7/8 リポジトリ"
mkdir -p dev
for r in oripa seccon-cfw-keyrec japan-resume undergraduate-thesis x-mcp catech wasabi my-marp-template compete-rs; do
  clone_full "https://github.com/ultsaza/$r.git" "dev/$r" || echo "取得できませんでした: $r"
done

step "8/8 コマンド履歴、サービス、Dockerのデータ（GPG鍵のパスフレーズを入力）"
mkdir -p nixos-migration
fetch() { [ -s "nixos-migration/$(basename "$1")" ] || gcloud storage cp "$BUCKET/$1" nixos-migration/; }
if [ ! -e nixos-migration/history.done ]; then
  fetch final/zsh_history.gpg
  gpg --decrypt nixos-migration/zsh_history.gpg > nixos-migration/zsh_history
  cp nixos-migration/zsh_history .zsh_history
  touch nixos-migration/history.done
fi
if [ ! -e services ]; then
  fetch final/services.tar.gz.gpg
  gpg --decrypt nixos-migration/services.tar.gz.gpg > nixos-migration/services.tar.gz
  sudo tar -C "$HOME" --numeric-owner -xzf nixos-migration/services.tar.gz
  rm -f nixos-migration/services.tar.gz
  sudo chown "$(id -u):$(id -g)" services
fi
for v in kkg3d_postgres kkg3d_artifacts; do
  sudo docker volume inspect "$v" >/dev/null 2>&1 && continue
  fetch "docker/$v.tar.gz"
  sudo docker volume create "$v" >/dev/null
  sudo tar -C "$(sudo docker volume inspect -f '{{.Mountpoint}}' "$v")" --numeric-owner -xzf "nixos-migration/$v.tar.gz"
done

echo
echo "完了しました。sudo reboot で再起動してください。"
