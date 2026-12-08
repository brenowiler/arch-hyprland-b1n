#!/usr/bin/env bash
# b1n dark — aplica o visual no usuário atual (NÃO use sudo).
#   /opt/b1n-dark/scripts/apply-dotfiles.sh                 aplica/reaplica tudo
#   /opt/b1n-dark/scripts/apply-dotfiles.sh --kb-layout us --kb-variant intl
#
# Hyprland, Waybar, dock, fuzzel, swaync, kitty, hyprlock, swappy, tema GTK 3/4
# (b1n-dark + cantos retos), Qt 5/6 (qt5ct/qt6ct), fontes, papel de parede,
# atalhos (~/.local/bin/b1n-*), dock com apps fixados e VS Code.
# O primeiro original de cada arquivo fica em ~/.local/state/b1n-dark/backup.
# ~/.config/hypr/b1n-local.lua é seu: criado uma vez, nunca sobrescrito.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

KB_LAYOUT="" KB_VARIANT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --kb-layout) KB_LAYOUT="$2"; shift ;;
        --kb-variant) KB_VARIANT="$2"; shift ;;
        -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
        *) die "opção desconhecida: $1" ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "rode como o seu usuário, sem sudo"

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
BIN="$HOME/.local/bin"
A="$ROOT/assets"

ICONS=Papirus-Dark
[[ -d /usr/share/icons/kora ]] && ICONS=kora

put() { # put ORIGEM DESTINO [modo]
    backup_once "$2"
    install -Dm"${3:-0644}" "$1" "$2"
}

# ------------------------------------------------------------- desktop ---
step "Hyprland, barra, dock, lançador, notificações e terminal"
for d in hypr waybar nwg-dock-hyprland fuzzel rofi swaync kitty swappy; do
    for f in "$ROOT/config/$d"/*; do put "$f" "$CFG/$d/$(basename "$f")"; done
done
sed -i "s/^icon-theme=.*/icon-theme=$ICONS/" "$CFG/fuzzel/fuzzel.ini"
# relógio da barra no idioma do sistema (a Waybar não segue o LANG sozinha)
SYS_LANG="$(sed -n 's/^LANG=//p' /etc/locale.conf 2>/dev/null)"; SYS_LANG="${SYS_LANG:-${LANG:-pt_BR.UTF-8}}"
sed -i "s/\"locale\": \"[^\"]*\"/\"locale\": \"$SYS_LANG\"/" "$CFG/waybar/config.jsonc"
sed -i "s/icon-theme: \".*\";/icon-theme: \"$ICONS\";/" "$CFG/rofi/config.rasi"

LOCAL="$CFG/hypr/b1n-local.lua"
if [[ ! -f "$LOCAL" ]]; then
    cat > "$LOCAL" <<EOF
-- Seus ajustes do Hyprland (carregado depois do hyprland.lua; o b1n não sobrescreve).
-- Exemplos:
--   hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "auto-right", scale = 1 })
--   hl.bind("SUPER + G", hl.dsp.exec_cmd("gimp"))

hl.config({ input = { kb_layout = "${KB_LAYOUT:-br}", kb_variant = "${KB_VARIANT}" } })
EOF
    ok "b1n-local.lua criado (teclado ${KB_LAYOUT:-br}${KB_VARIANT:+ $KB_VARIANT})"
elif [[ -n "$KB_LAYOUT" ]]; then
    log "b1n-local.lua já existe: teclado mantido como está"
fi

for f in "$ROOT"/config/bin/*; do put "$f" "$BIN/$(basename "$f")" 0755; done
ok "$CFG/{hypr,waybar,nwg-dock-hyprland,fuzzel,rofi,swaync,kitty,swappy} · $BIN/b1n-*"
if ! python3 -c 'import gi; gi.require_version("GtkLayerShell", "0.1")' 2>/dev/null; then
    warn "painel de volume/brilho precisa de: sudo pacman -S --needed python-gobject gtk3 gtk-layer-shell"
fi

# dock: apps fixados (só os instalados; a ordem é a da barra)
PINNED="$HOME/.cache/nwg-dock-pinned"
if [[ ! -s "$PINNED" ]]; then
    mkdir -p "$(dirname "$PINNED")"
    : > "$PINNED"
    for id in org.gnome.Nautilus google-chrome firefox kitty code org.telegram.desktop \
              com.discordapp.Discord com.github.IsmaelMartinez.teams_for_linux com.ktechpit.whatsie \
              com.spotify.Client com.obsproject.Studio io.dbeaver.DBeaver org.wireshark.Wireshark \
              org.qbittorrent.qBittorrent; do
        for dir in /usr/share/applications /var/lib/flatpak/exports/share/applications "$DATA/applications"; do
            if [[ -f "$dir/$id.desktop" ]]; then echo "$id" >> "$PINNED"; break; fi
        done
    done
    ok "dock: $(wc -l < "$PINNED") apps fixados"
fi

# ----------------------------------------------------------- GTK 3 e 4 ---
step "Tema GTK (b1n-dark, cantos retos, ícones $ICONS)"
mkdir -p "$DATA/themes"
rm -rf "$DATA/themes/b1n-dark"
cp -r "$ROOT/themes/b1n-dark" "$DATA/themes/b1n-dark"
for v in gtk-3.0 gtk-4.0; do
    backup_once "$CFG/$v/gtk.css"
    backup_once "$CFG/$v/settings.ini"
    mkdir -p "$CFG/$v"
    rm -rf "$CFG/$v/b1n-assets"
    cp -r "$A/gtk/b1n-assets" "$CFG/$v/b1n-assets"
    cat > "$CFG/$v/settings.ini" <<EOF
[Settings]
gtk-theme-name=b1n-dark
gtk-icon-theme-name=$ICONS
gtk-font-name=IBM Plex Sans 10
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-application-prefer-dark-theme=1
gtk-decoration-layout=:close
EOF
done
cp "$A/gtk/sharp-corners.css" "$CFG/gtk-3.0/gtk.css"
cat "$A/gtk/sharp-corners.css" "$A/gtk/libadwaita-vars.css" > "$CFG/gtk-4.0/gtk.css"
for v in gtksourceview-3.0 gtksourceview-4 gtksourceview-5; do
    install -Dm0644 "$A/gtksourceview/b1n-dark.xml" "$DATA/$v/styles/b1n-dark.xml"
done
ok "$DATA/themes/b1n-dark · gtk.css (GTK 3 e libadwaita)"

# ---------------------------------------------------------------- Qt ---
step "Apps Qt 5 e 6 (qt5ct/qt6ct)"
install_qtct() { # $1 qt5ct|qt6ct  $2 fonte geral  $3 fonte fixa
    local d="$CFG/$1"
    backup_once "$d/$1.conf"
    mkdir -p "$d/colors" "$d/qss" "$d/assets"
    install -m 0644 "$A/qt/b1n-dark.conf" "$d/colors/b1n-dark.conf"
    install -m 0644 "$A"/qt/assets/*.svg "$d/assets/"
    sed "s|@ASSETS@|$d/assets|g" "$A/qt/b1n-dark.qss" > "$d/qss/b1n-dark.qss"
    sed -e "s|@CONFDIR@|$d|g" -e "s|@ICONS@|$ICONS|" \
        -e "s|@GENERAL@|$2|" -e "s|@FIXED@|$3|" "$A/qt/qtct.conf.in" > "$d/$1.conf"
}
install_qtct qt5ct "IBM Plex Sans,10,-1,5,50,0,0,0,0,0" "JetBrains Mono,10,-1,5,50,0,0,0,0,0"
install_qtct qt6ct "IBM Plex Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
put "$ROOT/config/environment.d/90-b1n-dark.conf" "$CFG/environment.d/90-b1n-dark.conf"
ok "paleta b1n, Fusion reto, IBM Plex Sans / JetBrains Mono"

# -------------------------------------------------- fontes e papel de parede ---
step "Tipografia e papel de parede"
put "$A/fontconfig/99-b1n-typography.conf" "$CFG/fontconfig/conf.d/99-b1n-typography.conf"
install -Dm0644 "$A/wallpaper/b1n-dark-3840x2160.jpg" "$DATA/backgrounds/b1n-dark.jpg"
have fc-cache && fc-cache -f >/dev/null 2>&1 || true
ok "IBM Plex Sans + JetBrains Mono · ~/.local/share/backgrounds/b1n-dark.jpg"

# ---------------------------------------------------------------- apps ---
step "Perfis de apps"
VSC="$CFG/Code/User/settings.json"
if [[ ! -s "$VSC" ]]; then
    install -Dm0644 "$ROOT/config/apps/vscode-settings.json" "$VSC"
    ok "VS Code: JetBrains Mono e paleta b1n"
else
    log "VS Code já tem settings.json: mantido (modelo em $ROOT/config/apps/vscode-settings.json)"
fi
WS="$CFG/wireshark/recent_common"
if [[ ! -f "$WS" ]]; then
    install -Dm0644 /dev/null "$WS"
    echo 'gui.qt.font_name: JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1' > "$WS"
    ok "Wireshark: JetBrains Mono nos painéis"
fi

# recarrega o que estiver rodando (quando reaplicado de dentro do Hyprland)
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    "$BIN/b1n-session" || true
    hyprctl reload >/dev/null 2>&1 || true
    pkill -SIGUSR2 -x waybar 2>/dev/null || true
    swaync-client -rs >/dev/null 2>&1 || true
    log "Hyprland recarregado; a dock relê o estilo com Super+Shift+W"
fi
ok "visual b1n dark aplicado"
