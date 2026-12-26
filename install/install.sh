#!/usr/bin/env bash
# Replace Ubuntu with NixOS on Mini. Run from the NixOS installer USB:
#   sudo bash nix-config/install/install.sh
# Wipes nvme0n1p5 (Ubuntu) and recreates the filesystem on nvme0n1p1 (ESP),
# carrying over Windows' boot files. Windows itself (p3, p4) is never written.
set -euo pipefail

DISK=${DISK:-/dev/nvme0n1}
ESP_UUID=${ESP_UUID:-5861639b-7683-4589-babd-cd6c15bccadb}   # PARTUUID
ROOT_UUID=${ROOT_UUID:-15af033a-5e84-48c6-9db6-be670c14bfa6} # PARTUUID
ESP_VOLID=E8639040
FLAKE=${FLAKE:-$(cd "$(dirname "$0")/.." && pwd)#Mini}
WORK=/tmp/esp-work
MNT=/mnt
USB=/tmp/nixcache

die() { echo "中止: $*" >&2; exit 1; }
step() { printf '\n=== %s\n' "$*"; }

[ "$(id -u)" = 0 ] || die "sudo を付けて実行してください"
[ -d /sys/firmware/efi ] || die "UEFIモードで起動していません"
ESP=$(readlink -f "/dev/disk/by-partuuid/$ESP_UUID") || true
ROOT=$(readlink -f "/dev/disk/by-partuuid/$ROOT_UUID") || true
[ -b "$ESP" ] && [ -b "$ROOT" ] || die "対象のパーティションが見つかりません"
[ "$(lsblk -no PKNAME "$ESP")" = "$(basename "$DISK")" ] || die "ESPが想定のディスクにありません"
[ "$(lsblk -no PKNAME "$ROOT")" = "$(basename "$DISK")" ] || die "Ubuntuの領域が想定のディスクにありません"
[ "$(findmnt -no SOURCE /)" != "$ROOT" ] || die "Ubuntu上では実行できません。USBから起動してください"
! findmnt -rno TARGET -S "$ROOT" >/dev/null || die "$ROOT がマウントされています"
curl -fsI --max-time 15 https://cache.nixos.org/nix-cache-info >/dev/null || die "インターネットにつながっていません"

step "ESPの中身を読み出します（まだ何も変更しません）"
rm -rf "$WORK"; mkdir -p "$WORK/old" "$WORK/keep" "$WORK/new" "$MNT"
# Packages and an ESP backup prepared on the installer USB, if present.
if CACHE=$(blkid -L nixcache); then
  mkdir -p "$USB"
  mountpoint -q "$USB" || mount -o ro "$CACHE" "$USB"
fi
mkdir -p "$WORK/keep/EFI"
if mount -o ro "$ESP" "$WORK/old" 2>/dev/null && [ -f "$WORK/old/EFI/Microsoft/Boot/bootmgfw.efi" ]; then
  cp -r "$WORK/old/EFI/Microsoft" "$WORK/keep/EFI/"
  diff -r "$WORK/old/EFI/Microsoft" "$WORK/keep/EFI/Microsoft" || die "ESPの読み出しに失敗しました"
elif [ -f "$USB/esp.tar.gz" ]; then
  # An earlier run stopped between formatting the ESP and copying files back.
  echo "ESPにWindowsの起動ファイルがないため、USBメモリのバックアップを使います"
  tar -C "$WORK/keep" --no-same-owner -xzf "$USB/esp.tar.gz" ./EFI/Microsoft
else
  die "ESPにWindowsの起動ファイルがなく、バックアップも見つかりません"
fi
! mountpoint -q "$WORK/old" || umount "$WORK/old"
[ -f "$WORK/keep/EFI/Microsoft/Boot/bootmgfw.efi" ] || die "Windowsの起動ファイルを確保できませんでした"
echo "Windowsの起動ファイル: $(find "$WORK/keep" -type f | wc -l) 個を確保しました"

step "これから消去するもの"
lsblk -o NAME,SIZE,FSTYPE,LABEL "$DISK"
echo
echo "  $ESP   : 作り直します（Windowsの起動ファイルは書き戻します）"
echo "  $ROOT  : Ubuntu を完全に消去します"
echo "  それ以外のパーティション（Windows）には書き込みません"
echo
read -rp "消去してよければ ERASE UBUNTU と入力してください: " answer
[ "$answer" = "ERASE UBUNTU" ] || die "何も変更していません"

step "ESPを2GBのFAT32に作り直します"
mkfs.fat -F 32 -i "$ESP_VOLID" -n SYSTEM "$ESP" >/dev/null
mount "$ESP" "$WORK/new"
cp -r "$WORK/keep/EFI" "$WORK/new/"
sync
umount "$WORK/new"
mount -o ro "$ESP" "$WORK/new"
diff -r "$WORK/keep/EFI" "$WORK/new/EFI" || die "ESPの書き戻しが一致しません。再起動せずに相談してください"
df -h "$WORK/new" | tail -1
umount "$WORK/new"

step "Ubuntuの領域をNixOS用に初期化します"
mkfs.ext4 -F -q -L nixos "$ROOT"
udevadm settle
mount "$ROOT" "$MNT"
mkdir -p "$MNT/boot"
mount -o umask=0077 "$ESP" "$MNT/boot"

step "NixOSをインストールします（時間がかかります）"
CACHE_ARGS=()
if [ -f "$USB/public-key" ]; then
  CACHE_ARGS=(--option extra-substituters "file://$USB/cache?priority=10"
    --option extra-trusted-public-keys "$(cat "$USB/public-key")")
  echo "USBメモリ内のパッケージを使います"
fi
# shellcheck disable=SC2086
nixos-install --root "$MNT" --flake "$FLAKE" --no-root-passwd "${CACHE_ARGS[@]}" ${INSTALL_ARGS:-}

step "無線LANの設定を引き継ぎます"
NM=etc/NetworkManager/system-connections
install -d -m 700 "$MNT/$NM"
n=0
for f in /$NM/*.nmconnection; do
  [ -f "$f" ] || continue
  install -m 600 "$f" "$MNT/$NM/"
  n=$((n + 1))
done
echo "$n 件"

step "ログイン用のパスワードを決めてください（ユーザー: ultsaza）"
until nixos-enter --root "$MNT" -c 'passwd ultsaza'; do echo "もう一度入力してください"; done

step "確認"
[ -f "$MNT/boot/EFI/systemd/systemd-bootx64.efi" ] || die "systemd-bootがありません"
[ -f "$MNT/boot/EFI/Microsoft/Boot/bootmgfw.efi" ] || die "Windowsの起動ファイルがありません"
ls "$MNT/boot/loader/entries"
umount -R "$MNT"
echo
echo "完了しました。sudo reboot と入力し、画面が消えたらUSBメモリを抜いてください。"
