#!/usr/bin/env bash
# b1n dark — apps de fora dos repositórios oficiais.
#   AUR (via yay):  packages/aur.txt      — Chrome, VS Code, HopToDesk, ícones Kora
#   Flathub:        packages/flatpak.txt  — Discord, Teams, Whatsie, Spotify, Telegram, OBS
#
# Roda como root. O install.sh chama no chroot; depois do boot dá para repetir:
#   sudo /opt/b1n-dark/scripts/apps.sh              (tudo)
#   sudo /opt/b1n-dark/scripts/apps.sh --only aur   (ou --only flatpak)
# É idempotente: o que já está instalado é pulado.
set -Euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

U="${SUDO_USER:-}"
ONLY=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --user) U="$2"; shift ;;
        --only) ONLY="$2"; shift ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) die "opção desconhecida: $1" ;;
    esac
    shift
done
[[ $EUID -eq 0 ]] || die "rode com sudo"
[[ -n "$U" && "$U" != root ]] || die "informe o usuário: --user NOME (o AUR não compila como root)"
id "$U" >/dev/null 2>&1 || die "usuário $U não existe"
UHOME="$(getent passwd "$U" | cut -d: -f6)"
FAIL=0

as_user() { runuser -u "$U" -- env HOME="$UHOME" USER="$U" LOGNAME="$U" "$@"; }

# ------------------------------------------------------------------- AUR ---
aur() {
    step "AUR (yay)"
    # sudo sem senha só durante a compilação; o arquivo some no fim, mesmo com erro
    local tmp_sudo=/etc/sudoers.d/99-b1n-aur-build
    printf '%s ALL=(ALL) NOPASSWD: /usr/bin/pacman\n' "$U" > "$tmp_sudo"
    chmod 0440 "$tmp_sudo"
    trap 'rm -f /etc/sudoers.d/99-b1n-aur-build' RETURN

    if ! have yay; then
        local b; b="$(as_user mktemp -d)"
        if as_user git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$b/yay-bin" \
            && (cd "$b/yay-bin" && as_user makepkg -si --noconfirm --needed); then
            ok "yay instalado"
        else
            warn "não consegui instalar o yay"; FAIL=1; return 0
        fi
        rm -rf "$b"
    fi

    local p
    while IFS= read -r p; do
        if pacman -Q "$p" >/dev/null 2>&1; then log "$p já instalado"; continue; fi
        if as_user yay -S --needed --noconfirm --removemake --cleanafter \
                --answerclean None --answerdiff None --answeredit None "$p"; then
            ok "$p"
        else
            warn "falhou: $p"; FAIL=1
        fi
    done < <(pkglist "$ROOT/packages/aur.txt")

    # Chrome: perfil novo já nasce com tema GTK (b1n-dark), modo do sistema e abas na barra
    if [[ -d /opt/google/chrome ]]; then
        install -Dm0644 "$ROOT/config/apps/chrome-initial-preferences.json" /opt/google/chrome/initial_preferences
        ok "Chrome: preferências iniciais do b1n"
    fi
}

# --------------------------------------------------------------- Flatpak ---
flatpaks() {
    step "Flathub"
    have flatpak || { warn "flatpak não instalado"; FAIL=1; return 0; }
    flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    local apps=() a
    mapfile -t apps < <(pkglist "$ROOT/packages/flatpak.txt")
    for a in "${apps[@]}"; do
        if flatpak info --system "$a" >/dev/null 2>&1; then log "$a já instalado"; continue; fi
        if flatpak install --system --noninteractive -y flathub "$a"; then ok "$a"; else warn "falhou: $a"; FAIL=1; fi
    done
    # apps Flatpak leem o gtk.css/settings do usuário (cantos retos, tema escuro)
    flatpak override --system \
        --filesystem=xdg-config/gtk-3.0:ro --filesystem=xdg-config/gtk-4.0:ro \
        --filesystem=xdg-data/themes:ro --filesystem=xdg-data/icons:ro
    ok "Flatpaks leem o tema GTK do usuário"
}

case "$ONLY" in
    ""|aur) aur ;;&
    ""|flatpak) flatpaks ;;
    aur) : ;;
    *) die "--only aceita aur ou flatpak" ;;
esac

if [[ $FAIL -ne 0 ]]; then
    warn "alguns itens falharam (sem internet? AUR fora do ar?). Repita depois: sudo $ROOT/scripts/apps.sh"
    exit 1
fi
ok "apps prontos"
