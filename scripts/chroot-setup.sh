#!/usr/bin/env bash
# b1n dark · configuração do sistema — roda DENTRO do arch-chroot, chamada pelo
# install.sh. Lê /root/b1n-install.env (sem senhas).
set -Eeuo pipefail

ROOT=/opt/b1n-dark
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
# shellcheck disable=SC1091
. /root/b1n-install.env
: "${B1N_USER:?}" "${B1N_HOSTNAME:?}" "${B1N_TZ:?}" "${B1N_KEYMAP:?}" "${B1N_LOCALE:?}" "${LUKS_UUID:?}" "${CRYPT_NAME:?}"
SYS="$ROOT/system"

trap 'warn "chroot: falhou na linha $LINENO: $BASH_COMMAND"' ERR

# ------------------------------------------------------- idioma e relógio ---
step "Fuso, idioma, teclado e hostname"
ln -sf "/usr/share/zoneinfo/$B1N_TZ" /etc/localtime
hwclock --systohc
for l in "$B1N_LOCALE" en_US.UTF-8; do
    sed -i "s/^#\s*\(${l//./\\.} UTF-8\)/\1/" /etc/locale.gen
done
locale-gen >/dev/null
printf 'LANG=%s\n' "$B1N_LOCALE" > /etc/locale.conf
printf 'KEYMAP=%s\n' "$B1N_KEYMAP" > /etc/vconsole.conf
printf '%s\n' "$B1N_HOSTNAME" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $B1N_HOSTNAME.localdomain $B1N_HOSTNAME
EOF
ok "$B1N_TZ · $B1N_LOCALE · $B1N_KEYMAP · $B1N_HOSTNAME"

# ---------------------------------------------------------------- pacman ---
step "pacman"
sed -i -e 's/^#Color/Color/' -e 's/^#\?ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
grep -q '^ILoveCandy' /etc/pacman.conf || sed -i '/^Color/a ILoveCandy' /etc/pacman.conf
ok "cores e downloads paralelos"

# ------------------------------------------------------------- initramfs ---
step "initramfs (systemd + sd-encrypt)"
# shellcheck source=system/mkinitcpio-b1n.conf
. "$SYS/mkinitcpio-b1n.conf"           # define MODULES=() e HOOKS=()
sed -i -e "s/^MODULES=.*/MODULES=(${MODULES[*]})/" \
       -e "s/^HOOKS=.*/HOOKS=(${HOOKS[*]})/" /etc/mkinitcpio.conf
grep -q '^HOOKS=(.*sd-encrypt' /etc/mkinitcpio.conf || die "não consegui ajustar HOOKS em /etc/mkinitcpio.conf"
mkinitcpio -P
ok "linux e linux-lts"

# ------------------------------------------------------------------ boot ---
step "systemd-boot"
bootctl --esp-path=/boot install
OPTS="rd.luks.name=$LUKS_UUID=$CRYPT_NAME root=/dev/mapper/$CRYPT_NAME rootflags=subvol=@ rw quiet loglevel=3 nowatchdog"
install -Dm0644 "$SYS/boot/loader.conf" /boot/loader/loader.conf
mkdir -p /boot/loader/entries
entry() { # $1 arquivo  $2 título  $3 kernel  $4 initramfs
    cat > "/boot/loader/entries/$1.conf" <<EOF
title   $2
linux   /vmlinuz-$3
initrd  /$4
options $OPTS
EOF
}
entry arch          "Arch Linux · b1n dark"          linux     initramfs-linux.img
entry arch-lts      "Arch Linux · b1n dark (LTS)"    linux-lts initramfs-linux-lts.img
entry arch-fallback "Arch Linux · b1n dark (fallback)" linux   initramfs-linux-fallback.img
systemctl enable systemd-boot-update.service >/dev/null 2>&1
ok "entradas: arch, arch-lts, arch-fallback (microcódigo Intel embutido no initramfs)"

# ------------------------------------------------------------- usuário ---
step "Usuário $B1N_USER"
getent group wireshark >/dev/null || groupadd -r wireshark
if ! id "$B1N_USER" >/dev/null 2>&1; then
    useradd -m -G wheel,video,input,wireshark -s /bin/bash "$B1N_USER"
fi
install -Dm0440 "$SYS/sudoers.d/10-wheel" /etc/sudoers.d/10-wheel
visudo -cf /etc/sudoers.d/10-wheel >/dev/null
ok "grupos wheel, video, input, wireshark · sudo pelo grupo wheel"

# ------------------------------------------------------- arquivos do sistema ---
step "Login, energia, memória e navegadores"
install -Dm0644 "$SYS/greetd/config.toml" /etc/greetd/config.toml
# gnome-keyring desbloqueado no login (Chrome, VS Code e outros guardam senhas nele)
if ! grep -q pam_gnome_keyring /etc/pam.d/greetd; then
    printf 'auth       optional     pam_gnome_keyring.so\nsession    optional     pam_gnome_keyring.so auto_start\n' >> /etc/pam.d/greetd
fi
install -Dm0644 "$SYS/logind.conf.d/90-b1n.conf" /etc/systemd/logind.conf.d/90-b1n.conf
install -Dm0644 "$SYS/zram-generator.conf" /etc/systemd/zram-generator.conf
install -Dm0644 "$ROOT/config/apps/firefox-policies.json" /usr/lib/firefox/distribution/policies.json
ok "greetd + tuigreet · tampa não suspende · zram · Firefox compacto"

# Wi-Fi ligado já no primeiro boot (sem rfkill/nmcli manual)
install -Dm0644 "$SYS/NetworkManager.state" /var/lib/NetworkManager/NetworkManager.state
install -Dm0644 "$SYS/systemd/b1n-wifi-unblock.service" /etc/systemd/system/b1n-wifi-unblock.service

step "Serviços"
for s in b1n-wifi-unblock NetworkManager bluetooth greetd fstrim.timer power-profiles-daemon thermald systemd-timesyncd; do
    systemctl enable "$s" >/dev/null 2>&1 && log "$s" || warn "não habilitou $s"
done
ok "serviços habilitados"

# --------------------------------------------------------------- snapper ---
step "Snapshots (snapper + snap-pac)"
sed -i 's/subvolid=[0-9]*,//; s/,subvolid=[0-9]*//' /etc/fstab   # rollback não depende de id
if [[ ! -f /etc/snapper/configs/root ]]; then
    umount /.snapshots
    rmdir /.snapshots
    snapper --no-dbus -c root create-config /
    btrfs subvolume delete /.snapshots >/dev/null
    mkdir /.snapshots
    mount /.snapshots
fi
chmod 750 /.snapshots
snapper --no-dbus -c root set-config \
    TIMELINE_CREATE=no NUMBER_LIMIT=15 NUMBER_LIMIT_IMPORTANT=5 \
    ALLOW_GROUPS=wheel SYNC_ACL=yes
systemctl enable snapper-cleanup.timer >/dev/null 2>&1
snapper --no-dbus -c root create -t single -c important -d "b1n: instalação limpa" || true
ok "@snapshots em /.snapshots · snapshot pré/pós em cada pacman · 15 mantidos"

# ------------------------------------------------------------------ apps ---
bash "$ROOT/scripts/apps.sh" --user "$B1N_USER" || warn "algum app falhou; depois do boot rode: sudo /opt/b1n-dark/scripts/apps.sh"

# --------------------------------------------------------------- visual ---
step "Visual b1n dark para $B1N_USER"
as_user() { runuser -u "$B1N_USER" -- env HOME="/home/$B1N_USER" USER="$B1N_USER" LOGNAME="$B1N_USER" "$@"; }
as_user bash "$ROOT/scripts/apply-dotfiles.sh" \
    --kb-layout "${B1N_XKB_LAYOUT:-br}" --kb-variant "${B1N_XKB_VARIANT:-}"
as_user xdg-user-dirs-update >/dev/null 2>&1 || true
ok "configurações em /home/$B1N_USER/.config"
