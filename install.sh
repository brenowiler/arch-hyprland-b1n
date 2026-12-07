#!/usr/bin/env bash
# b1n dark · Arch Linux + Hyprland — instalador.
#
# Rode como root a partir da ISO oficial do Arch (boot UEFI, com internet):
#   bash install.sh
#
# O que ele faz (depois de pedir confirmação):
#   1. APAGA O DISCO escolhido inteiro: GPT, EFI 1 GiB + LUKS2 no resto
#   2. btrfs dentro do LUKS: @ @home @snapshots @var_log @pkg (zstd, noatime)
#   3. pacstrap com tudo de packages/base.txt, desktop.txt e apps.txt
#   4. systemd-boot, initramfs com systemd + sd-encrypt, linux e linux-lts
#   5. usuário (sudo via wheel), root bloqueado, greetd + tuigreet
#   6. snapper + snap-pac (snapshot antes/depois de cada pacman)
#   7. AUR (yay): Chrome, VS Code, HopToDesk, ícones Kora; Flathub: Discord etc.
#   8. visual b1n dark do usuário (Hyprland, Waybar, dock, tema GTK/Qt)
#
# Variáveis opcionais (pulam a pergunta): B1N_DISK, B1N_HOSTNAME, B1N_USER,
# B1N_TZ, B1N_KEYMAP, B1N_LOCALE. Senhas são sempre digitadas.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

MNT=/mnt
LOG=/tmp/b1n-install.log
CRYPT_NAME=cryptroot
BTRFS_OPTS="noatime,compress=zstd:1,space_cache=v2"
SUBVOLS=("@:/" "@home:/home" "@snapshots:/.snapshots" "@var_log:/var/log" "@pkg:/var/cache/pacman/pkg")

trap 'warn "falhou na linha $LINENO: $BASH_COMMAND"; warn "log completo: $LOG"' ERR

# ------------------------------------------------------------ checagens ---
preflight() {
    step "Checando o ambiente"
    [[ $EUID -eq 0 ]] || die "rode como root (na ISO do Arch você já é root)"
    [[ "$ROOT" != "$MNT" && "$ROOT" != "$MNT"/* ]] || die "não rode de dentro de $MNT (ele é usado na instalação): copie a pasta para /root"
    [[ -d /sys/firmware/efi/efivars ]] || die "boot não está em modo UEFI: reinicie a ISO em UEFI (desative o CSM/Legacy no setup da ASUS)"
    have pacstrap && have arch-chroot && have cryptsetup && have sgdisk \
        || die "faltam ferramentas da ISO (pacstrap, arch-chroot, cryptsetup, sgdisk): use a ISO oficial do Arch"
    if ! curl -fsS --max-time 10 -o /dev/null https://archlinux.org; then
        die "sem internet. Wi-Fi: iwctl → station wlan0 connect NOME_DA_REDE"
    fi
    timedatectl set-ntp true 2>/dev/null || true
    ok "UEFI, ferramentas e internet ok"
}

# ------------------------------------------------------------ perguntas ---
ask() { # $1 variável  $2 pergunta  $3 padrão
    local __v="$1" __q="$2" __d="${3:-}" __a=""
    if [[ -n "${!__v:-}" ]]; then return 0; fi
    read -rp "  $__q${__d:+ [$__d]}: " __a
    printf -v "$__v" '%s' "${__a:-$__d}"
}

ask_secret() { # $1 variável  $2 descrição
    local __v="$1" __d="$2" a b
    while :; do
        read -rsp "  $__d: " a; echo
        read -rsp "  repita: " b; echo
        if [[ -z "$a" ]]; then warn "não pode ser vazia"; continue; fi
        if [[ "$a" != "$b" ]]; then warn "não conferem, tente de novo"; continue; fi
        if [[ ${#a} -lt 8 ]]; then warn "use pelo menos 8 caracteres"; continue; fi
        printf -v "$__v" '%s' "$a"; return 0
    done
}

part() { # nome da partição N do disco $1 (nvme0n1 → nvme0n1p1, sda → sda1)
    if [[ "$1" =~ [0-9]$ ]]; then echo "${1}p$2"; else echo "$1$2"; fi
}

choose_disk() {
    [[ -n "${B1N_DISK:-}" ]] && return 0
    step "Disco de destino (SERÁ APAGADO)"
    local live="" disks=() i=1 d
    live="$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null | sed 's/[0-9]*$//; s/p$//')" || true
    while read -r d; do
        [[ -n "$live" && "$d" == "$live" ]] && continue
        # disco com algo montado (o pendrive da ISO, o pendrive com o projeto) não entra na lista
        if lsblk -lno MOUNTPOINTS "$d" | grep -q '[^[:space:]]'; then
            log "(ignorado, em uso: $d)"; continue
        fi
        disks+=("$d")
    done < <(lsblk -dpno NAME,TYPE -e 7,11 | awk '$2=="disk"{print $1}')
    [[ ${#disks[@]} -gt 0 ]] || die "nenhum disco livre encontrado"
    for d in "${disks[@]}"; do
        printf '    %s%d)%s %-16s %8s  %-5s %s\n' "$C_AMB" "$i" "$C_0" "$d" \
            "$(lsblk -dno SIZE "$d" | xargs)" "$(lsblk -dno TRAN "$d" | xargs)" "$(lsblk -dno MODEL "$d" | xargs)"
        i=$((i + 1))
    done
    local n
    read -rp "  número do disco: " n
    [[ "$n" =~ ^[0-9]+$ && $n -ge 1 && $n -le ${#disks[@]} ]] || die "escolha inválida"
    B1N_DISK="${disks[$((n - 1))]}"
}

questions() {
    choose_disk
    [[ -b "$B1N_DISK" ]] || die "$B1N_DISK não é um disco"
    step "Sistema"
    ask B1N_HOSTNAME "nome da máquina (hostname)" "arch-b1n"
    [[ "$B1N_HOSTNAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] || die "hostname inválido"
    ask B1N_USER "seu usuário" ""
    [[ "$B1N_USER" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || die "usuário inválido (minúsculas, números, - e _)"
    ask B1N_TZ "fuso horário" "America/Sao_Paulo"
    [[ -f "/usr/share/zoneinfo/$B1N_TZ" ]] || die "fuso $B1N_TZ não existe"
    ask B1N_KEYMAP "teclado (br-abnt2 ou us)" "br-abnt2"
    ask B1N_LOCALE "idioma" "pt_BR.UTF-8"
    case "$B1N_KEYMAP" in
        br*) B1N_XKB_LAYOUT=br; B1N_XKB_VARIANT="" ;;
        us-acentos|us-intl) B1N_XKB_LAYOUT=us; B1N_XKB_VARIANT=intl ;;
        *) B1N_XKB_LAYOUT="${B1N_KEYMAP%%-*}"; B1N_XKB_VARIANT="" ;;
    esac

    step "Senhas"
    log "A senha do disco é pedida em todo boot, antes do login."
    ask_secret LUKS_PASS "senha do disco (LUKS)"
    log "A senha do usuário serve para o login e para o sudo (o root fica bloqueado)."
    ask_secret USER_PASS "senha do usuário $B1N_USER"

    step "Resumo"
    lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS "$B1N_DISK" | sed 's/^/    /'
    log ""
    log "disco      $B1N_DISK  ${C_RED}(tudo nele será apagado)${C_0}"
    log "hostname   $B1N_HOSTNAME"
    log "usuário    $B1N_USER"
    log "fuso       $B1N_TZ · teclado $B1N_KEYMAP ($B1N_XKB_LAYOUT${B1N_XKB_VARIANT:+ $B1N_XKB_VARIANT}) · idioma $B1N_LOCALE"
    echo
    local c
    read -rp "  Para continuar digite APAGAR: " c
    [[ "$c" == "APAGAR" ]] || die "cancelado, nada foi alterado"
}

# ---------------------------------------------------------------- disco ---
partition() {
    step "Particionando $B1N_DISK"
    umount -R "$MNT" 2>/dev/null || true
    cryptsetup close "$CRYPT_NAME" 2>/dev/null || true
    swapoff -a 2>/dev/null || true
    wipefs -af "$B1N_DISK" >/dev/null
    sgdisk --zap-all "$B1N_DISK" >/dev/null
    sgdisk -n1:0:+1G -t1:ef00 -c1:EFI \
           -n2:0:0    -t2:8309 -c2:cryptroot "$B1N_DISK" >/dev/null
    partprobe "$B1N_DISK"; udevadm settle
    P_EFI="$(part "$B1N_DISK" 1)"; P_ROOT="$(part "$B1N_DISK" 2)"
    [[ -b "$P_EFI" && -b "$P_ROOT" ]] || die "partições não apareceram ($P_EFI, $P_ROOT)"
    ok "$P_EFI (EFI 1 GiB) · $P_ROOT (LUKS2)"

    step "Criptografando $P_ROOT (LUKS2, argon2id)"
    printf '%s' "$LUKS_PASS" | cryptsetup luksFormat --type luks2 --batch-mode \
        --pbkdf argon2id --label cryptroot --key-file=- "$P_ROOT"
    printf '%s' "$LUKS_PASS" | cryptsetup open --allow-discards --persistent \
        --key-file=- "$P_ROOT" "$CRYPT_NAME"
    LUKS_UUID="$(blkid -s UUID -o value "$P_ROOT")"
    ok "LUKS aberto em /dev/mapper/$CRYPT_NAME (UUID $LUKS_UUID)"

    step "btrfs e subvolumes"
    mkfs.fat -F32 -n EFI "$P_EFI" >/dev/null
    mkfs.btrfs -f -L archroot "/dev/mapper/$CRYPT_NAME" >/dev/null
    mount "/dev/mapper/$CRYPT_NAME" "$MNT"
    local s
    for s in "${SUBVOLS[@]}"; do btrfs subvolume create "$MNT/${s%%:*}" >/dev/null; done
    umount "$MNT"
    for s in "${SUBVOLS[@]}"; do
        local sv="${s%%:*}" mp="$MNT${s#*:}"
        mkdir -p "$mp"
        mount -o "$BTRFS_OPTS,subvol=$sv" "/dev/mapper/$CRYPT_NAME" "$mp"
    done
    mkdir -p "$MNT/boot"
    mount -o fmask=0077,dmask=0077 "$P_EFI" "$MNT/boot"
    ok "montado em $MNT: ${SUBVOLS[*]%%:*}"
}

# ---------------------------------------------------------------- base ---
install_base() {
    step "Espelhos do pacman"
    if have reflector && reflector --country Brazil,'United States' --protocol https --age 24 \
            --sort rate --number 12 --save /etc/pacman.d/mirrorlist 2>/dev/null; then
        ok "reflector: 12 espelhos mais rápidos (Brasil/EUA)"
    else
        warn "reflector falhou; seguindo com a lista da ISO"
    fi
    sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf

    step "pacstrap (base + Hyprland + apps) — demora alguns minutos"
    pacman -Sy --noconfirm archlinux-keyring >/dev/null
    local pkgs
    mapfile -t pkgs < <(pkglist "$ROOT/packages/base.txt" "$ROOT/packages/desktop.txt" "$ROOT/packages/apps.txt")
    pacstrap -K "$MNT" "${pkgs[@]}"
    genfstab -U "$MNT" > "$MNT/etc/fstab"
    cp /etc/pacman.d/mirrorlist "$MNT/etc/pacman.d/mirrorlist"
    ok "${#pkgs[@]} pacotes instalados; fstab gerado"
}

# --------------------------------------------------------------- chroot ---
configure() {
    step "Copiando o projeto para /opt/b1n-dark"
    rm -rf "$MNT/opt/b1n-dark"
    mkdir -p "$MNT/opt"
    cp -a "$ROOT" "$MNT/opt/b1n-dark"
    rm -rf "$MNT/opt/b1n-dark/.git"
    ok "/opt/b1n-dark (scripts e temas ficam no sistema para reaplicar depois)"

    umask 077
    cat > "$MNT/root/b1n-install.env" <<EOF
B1N_USER='$B1N_USER'
B1N_HOSTNAME='$B1N_HOSTNAME'
B1N_TZ='$B1N_TZ'
B1N_KEYMAP='$B1N_KEYMAP'
B1N_LOCALE='$B1N_LOCALE'
B1N_XKB_LAYOUT='$B1N_XKB_LAYOUT'
B1N_XKB_VARIANT='$B1N_XKB_VARIANT'
LUKS_UUID='$LUKS_UUID'
CRYPT_NAME='$CRYPT_NAME'
EOF
    umask 022
    arch-chroot "$MNT" bash /opt/b1n-dark/scripts/chroot-setup.sh

    step "Senha do usuário"
    printf '%s:%s\n' "$B1N_USER" "$USER_PASS" | arch-chroot "$MNT" chpasswd
    arch-chroot "$MNT" passwd -l root >/dev/null
    ok "senha definida para $B1N_USER; root bloqueado (use sudo)"
    rm -f "$MNT/root/b1n-install.env"
    import_wifi
}

# Redes Wi-Fi conectadas na ISO (iwctl) viram conexões do NetworkManager:
# o sistema instalado já sobe conectado. Fica no disco criptografado, só root lê.
import_wifi() {
    step "Wi-Fi"
    local f name ssid psk dst n=0
    shopt -s nullglob
    for f in /var/lib/iwd/*.psk; do
        name="$(basename "$f" .psk)"
        if [[ "$name" == =* ]]; then   # iwd grava SSIDs com caracteres especiais em hex
            ssid="$(printf '%b' "$(sed 's/../\\x&/g' <<<"${name#=}")")"
        else
            ssid="$name"
        fi
        psk="$(sed -n 's/^Passphrase=//p' "$f" | head -1)"
        [[ -n "$psk" ]] || psk="$(sed -n 's/^PreSharedKey=//p' "$f" | head -1)"
        [[ -n "$ssid" && -n "$psk" ]] || continue
        dst="$MNT/etc/NetworkManager/system-connections/b1n-wifi-$n.nmconnection"
        mkdir -p "$(dirname "$dst")"
        (
            umask 077
            printf '%s\n' "[connection]" "id=$ssid" "uuid=$(cat /proc/sys/kernel/random/uuid)" \
                "type=wifi" "autoconnect=true" "" \
                "[wifi]" "mode=infrastructure" "ssid=$ssid" "" \
                "[wifi-security]" "key-mgmt=wpa-psk" "psk=$psk" "" \
                "[ipv4]" "method=auto" "" "[ipv6]" "method=auto" > "$dst"
        )
        chmod 600 "$dst"
        ok "rede \"$ssid\" copiada da ISO: o sistema já sobe conectado"
        n=$((n + 1))
    done
    shopt -u nullglob
    [[ $n -gt 0 ]] || log "nenhum Wi-Fi da ISO para copiar (no cabo, ou conecte depois com nmcli)"
}

finish() {
    step "Finalizando"
    cp "$LOG" "$MNT/var/log/b1n-install.log" 2>/dev/null || true
    sync
    umount -R "$MNT"
    cryptsetup close "$CRYPT_NAME"
    ok "instalação concluída"
    cat <<EOF

    ${C_B}Pronto.${C_0} Remova o pendrive e reinicie:  ${C_AMB}reboot${C_0}

    No boot: digite a senha do disco → login no tuigreet ($B1N_USER) → Hyprland.
    Atalhos principais: Super+Enter terminal · Super+Espaço apps · Super+Q fecha
    Log desta instalação: /var/log/b1n-install.log

EOF
}

main() {
    exec > >(tee -a "$LOG") 2>&1
    printf '%s\n  b1n dark · Arch Linux + Hyprland%s\n' "$C_AMB" "$C_0"
    preflight
    questions
    partition
    install_base
    configure
    finish
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi
