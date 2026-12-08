#!/usr/bin/env bash
# Pós-instalação do Omarchy: tema Minimalist, Claude Desktop, apps e tiling opcional.
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/brenowiler/arch-hyprland-b1n/main/omarchy/pos-instalacao.sh)
#
# Opções (sem opção, pergunta o que fazer):
#   --flutuante   desliga o tiling: todas as áreas de trabalho com janelas flutuantes
#   --tiling      volta ao tiling padrão do Omarchy (dwindle)
#   --manter      não mexe no layout, só instala o tema
#   --sem-tema    não reinstala o tema
#   --claude      instala o Claude Desktop sem perguntar
#   --sem-claude  não instala o Claude Desktop
#   --apps        instala os apps abaixo sem perguntar
#   --sem-apps    não instala os apps
#
# Apps: qBittorrent, Firefox, DBeaver, Wireshark e Telegram (repositório oficial);
#       VS Code, HopToDesk e Teams (teams-for-linux, cliente não oficial) do AUR.
#
# Usa só os comandos do próprio Omarchy (4.x), então sobrevive às atualizações:
#   omarchy-theme-install                   clona o tema em ~/.config/omarchy/themes e aplica
#   omarchy-hyprland-workspace-layout-default  layout padrão das áreas de trabalho
# No modo flutuante as janelas têm barra de título com minimizar, maximizar e
# fechar (o script instala o plugin e religa a dock, se preciso).
# Depois, cada área de trabalho ainda pode trocar de layout com Super+L
# (tiling → flutuante → rolagem).
set -euo pipefail

THEME_URL="https://github.com/athoulmuwafiq/omarchy-minimalist-theme.git"
THEME_NAME="minimalist"

c_ok=$'\e[32m' c_warn=$'\e[33m' c_err=$'\e[31m' c_dim=$'\e[2m' c_off=$'\e[0m'
step() { printf '\n\e[1m==> %s\e[0m\n' "$*"; }
ok()   { printf '  %s✔%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '  %s!%s %s\n' "$c_warn" "$c_off" "$*"; }
die()  { printf '  %s✖%s %s\n' "$c_err" "$c_off" "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# Lê a resposta do teclado mesmo quando o script vem por pipe (curl | bash).
ask() {
    local prompt=$1 default=$2 reply
    if [[ -r /dev/tty ]]; then
        read -r -p "$prompt" reply </dev/tty || reply=""
    else
        reply=""
    fi
    printf '%s' "${reply:-$default}"
}

LAYOUT="" THEME=1 CLAUDE="" APPS=""
for arg in "$@"; do
    case $arg in
        --flutuante|--floating) LAYOUT=floating ;;
        --tiling)               LAYOUT=dwindle ;;
        --manter)               LAYOUT=keep ;;
        --sem-tema)             THEME=0 ;;
        --claude)               CLAUDE=1 ;;
        --sem-claude)           CLAUDE=0 ;;
        --apps)                 APPS=1 ;;
        --sem-apps)             APPS=0 ;;
        -h|--help)
            echo "uso: pos-instalacao.sh [--flutuante | --tiling | --manter] [--sem-tema] [--claude | --sem-claude] [--apps | --sem-apps]"
            exit 0 ;;
        *) die "opção desconhecida: $arg (use --help)" ;;
    esac
done

# ------------------------------------------------------------------ checagens
step "Verificando o Omarchy"
[[ $EUID -ne 0 ]] || die "rode como seu usuário, sem sudo (o tema fica na sua pasta pessoal)"
have omarchy-theme-install || die "Omarchy não encontrado: este script é para uma instalação do Omarchy"
have git || die "git não encontrado"
version=$(omarchy-version 2>/dev/null || true)
ok "Omarchy ${version:-(versão desconhecida)}"
if have omarchy-hyprland-workspace-layout-default; then
    LAYOUT_CMD=1
else
    LAYOUT_CMD=0
    warn "este Omarchy não tem o layout flutuante nativo (precisa do 4.x): atualize com omarchy-update"
fi
IN_SESSION=0
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && have hyprctl && IN_SESSION=1

# ---------------------------------------------------------------------- tema
if (( THEME )); then
    step "Tema Minimalist (macOS Space Gray / Graphite)"
    printf '  %s%s%s\n' "$c_dim" "$THEME_URL" "$c_off"
    # omarchy-theme-install reclona (atualiza) e aplica com omarchy-theme-set
    if omarchy-theme-install "$THEME_URL"; then
        ok "tema '$THEME_NAME' instalado e aplicado"
    else
        die "falha ao instalar o tema (veja a mensagem acima; conexão com o GitHub?)"
    fi
fi

# ------------------------------------------------------------ Claude Desktop
# App oficial da Anthropic para Linux (beta). No Arch ele vem do pacote
# claude-desktop, que reempacota o .deb oficial de downloads.claude.ai.
if pacman -Q claude-desktop >/dev/null 2>&1; then
    step "Claude Desktop"
    ok "já instalado ($(pacman -Q claude-desktop | cut -d' ' -f2)) — atualiza junto com o sistema"
else
    if [[ -z $CLAUDE ]]; then
        step "Claude Desktop"
        case $(ask "  Instalar o Claude Desktop (app oficial da Anthropic)? [S/n] " s) in
            [nN]*) CLAUDE=0 ;;
            *)     CLAUDE=1 ;;
        esac
    else
        step "Claude Desktop"
    fi
    if (( CLAUDE )); then
        echo "  instalando (pede a senha do sudo)…"
        if have omarchy-install-ai-claude; then
            installer=(omarchy-install-ai-claude)        # instalador do próprio Omarchy
        elif have omarchy-pkg-aur-add; then
            installer=(omarchy-pkg-aur-add claude-desktop)
        elif have yay; then
            installer=(yay -S --needed --noconfirm claude-desktop)
        else
            installer=()
        fi
        if (( ${#installer[@]} == 0 )); then
            warn "sem yay para instalar do AUR: instale com 'yay -S claude-desktop'"
        elif "${installer[@]}" && pacman -Q claude-desktop >/dev/null 2>&1; then
            ok "Claude Desktop instalado — abra pelo menu de apps (Super + Espaço)"
        else
            warn "o Claude Desktop não instalou (veja a mensagem acima); o resto continua"
        fi
    else
        ok "pulado"
    fi
fi

# ---------------------------------------------------------------------- apps
# repositório oficial: pacote → nome que aparece
REPO_APPS=(qbittorrent firefox dbeaver wireshark-qt telegram-desktop)
# AUR: "pacote|nome"
AUR_APPS=("visual-studio-code-bin|Visual Studio Code" "hoptodesk-bin|HopToDesk" "teams-for-linux-bin|Teams (teams-for-linux)")

installed() { pacman -Q "$1" >/dev/null 2>&1; }

step "Apps"
echo "  qBittorrent, Firefox, DBeaver, Wireshark, Telegram, VS Code, HopToDesk e Teams"
if [[ -z $APPS ]]; then
    case $(ask "  Instalar os que faltarem? [S/n] " s) in
        [nN]*) APPS=0 ;;
        *)     APPS=1 ;;
    esac
fi

if (( APPS )); then
    failed=()

    missing=()
    for pkg in "${REPO_APPS[@]}"; do installed "$pkg" || missing+=("$pkg"); done
    if (( ${#missing[@]} )); then
        echo "  repositório oficial: ${missing[*]} (pede a senha do sudo)…"
        if have omarchy-pkg-add; then
            omarchy-pkg-add "${missing[@]}" || true
        else
            sudo pacman -S --needed --noconfirm "${missing[@]}" || true
        fi
        for pkg in "${missing[@]}"; do installed "$pkg" || failed+=("$pkg"); done
    fi

    for entry in "${AUR_APPS[@]}"; do
        pkg=${entry%%|*} name=${entry#*|}
        # VS Code também pode estar instalado como "code" (versão open source do repositório)
        if installed "$pkg" || { [[ $pkg == visual-studio-code-bin ]] && installed code; }; then
            continue
        fi
        echo "  AUR: $name…"
        if [[ $pkg == visual-studio-code-bin ]] && have omarchy-install-editor-vscode; then
            # instalador do Omarchy: também liga o chaveiro e o tema do Omarchy no VS Code
            omarchy-install-editor-vscode >/dev/null 2>&1 || true
        elif have omarchy-pkg-aur-add; then
            omarchy-pkg-aur-add "$pkg" || true
        elif have yay; then
            yay -S --needed --noconfirm "$pkg" || true
        fi
        installed "$pkg" || failed+=("$name")
    done

    # Wireshark: capturar tráfego sem sudo exige o grupo wireshark
    if installed wireshark-qt && ! id -nG 2>/dev/null | grep -qw wireshark; then
        if sudo usermod -aG wireshark "$USER"; then
            ok "Wireshark: você entrou no grupo wireshark (vale após sair e entrar de novo)"
        fi
    fi

    if (( ${#failed[@]} )); then
        warn "não instalou: ${failed[*]} — tente de novo com --apps (o resto continua)"
    else
        ok "apps instalados — abra pelo menu (Super + Espaço)"
    fi
else
    ok "pulado"
fi

# -------------------------------------------------------------------- layout
if [[ -z $LAYOUT ]]; then
    step "Tiling"
    echo "  Com o tiling desligado, toda janela abre flutuando (em cascata, com barra de"
    echo "  título para arrastar), como no macOS/Windows. Dá para religar quando quiser."
    case $(ask "  Desligar o tiling em todas as áreas de trabalho? [S/n] " s) in
        [nN]*) LAYOUT=keep ;;
        *)     LAYOUT=floating ;;
    esac
fi

# Janelas flutuantes ganham barra de título com minimizar, maximizar e fechar
# (plugin omarchy-hyprland-titlebars). Minimizar guarda a janela na dock do
# Omarchy, que a traz de volta: com a dock desligada o botão não faz nada.
if [[ $LAYOUT == floating ]]; then
    step "Barra de título com minimizar, maximizar e fechar"
    if [[ -f /usr/lib/omarchy-hyprland-titlebars/titlebars.so ]]; then
        ok "plugin de barra de título já instalado"
    elif have omarchy-pkg-add; then
        echo "  instalando omarchy-hyprland-titlebars (pede a senha do sudo)…"
        if omarchy-pkg-add omarchy-hyprland-titlebars; then
            ok "plugin de barra de título instalado"
        else
            warn "não instalou o plugin: as janelas flutuam, mas sem barra de título"
        fi
    else
        warn "instale o pacote omarchy-hyprland-titlebars para ter a barra de título"
    fi
    if have omarchy-dock && [[ $(omarchy-dock visibility 2>/dev/null) == off ]]; then
        omarchy-dock visibility first-app && ok "dock religada (é onde ficam as janelas minimizadas)"
    fi
fi

if [[ $LAYOUT != keep ]]; then
    step "Layout padrão: $([[ $LAYOUT == floating ]] && echo 'flutuante (sem tiling)' || echo 'tiling')"
    (( LAYOUT_CMD )) || die "sem o comando de layout do Omarchy 4.x: rode omarchy-update e tente de novo"
    dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/workspace-layouts"
    if (( IN_SESSION )); then
        # O comando do Omarchy muda o padrão, mas guarda o layout atual das áreas
        # que já têm janelas (em $dir/N.lua) para não mexer nelas. Aqui o pedido é
        # "todas": cada uma dessas passa para o novo layout e volta a seguir o padrão.
        omarchy-hyprland-workspace-layout-default "$LAYOUT"
        converted=0
        for f in "$dir"/[0-9]*.lua; do
            [[ -f $f ]] || continue
            ws=$(basename "$f" .lua)
            mode=$(sed -n 's/.*mode = "\([a-z]*\)".*/\1/p' "$f")
            [[ $mode == "$LAYOUT" ]] && { rm -f "$f"; continue; }
            if hyprctl eval "o.workspace_mode({ workspace = \"$ws\", mode = \"$LAYOUT\" })" >/dev/null 2>&1; then
                rm -f "$f"
                converted=$((converted + 1))
            else
                warn "área $ws não mudou (troque nela com Super + L)"
            fi
        done
        if (( converted )); then
            if have omarchy-shell; then omarchy-shell -q omarchy.workspaces refresh 2>/dev/null || true; fi
            ok "aplicado em todas as áreas de trabalho ($converted já tinham janelas abertas)"
        else
            ok "aplicado em todas as áreas de trabalho"
        fi
    else
        # fora do Hyprland (ex.: TTY): grava a escolha, que vale no próximo login,
        # e tira os layouts próprios de áreas antigas para todas seguirem o padrão
        mkdir -p "$dir"
        rm -f "$dir"/[0-9]*.lua
        printf 'o.workspace_mode({ default = "%s" })\n' "$LAYOUT" > "$dir/default.lua"
        ok "salvo em $dir/default.lua — vale a partir do próximo login"
    fi
fi

step "Pronto"
cat <<EOF
  Trocar de tema:            Super + Ctrl + Shift + Espaço
  Botões da janela:          −  minimizar (vai para a dock)  □  maximizar
                             ◫  encaixar no tiling  ×  fechar  · duplo clique na barra maximiza
  Layout só desta área:      Super + L  (tiling → flutuante → rolagem)
  Uma janela ainda em tiling: Super + T solta/encaixa só ela
  Religar o tiling geral:    omarchy-hyprland-workspace-layout-default dwindle
  Desligar de novo:          omarchy-hyprland-workspace-layout-default floating
EOF
