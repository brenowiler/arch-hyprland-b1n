# shellcheck shell=bash
# b1n dark · Arch + Hyprland — funções comuns dos scripts.

if [[ -t 1 ]]; then
    C_AMB=$'\e[38;2;224;162;58m'; C_CYA=$'\e[38;2;46;196;182m'; C_RED=$'\e[38;2;208;80;90m'
    C_B=$'\e[1m'; C_0=$'\e[0m'
else
    C_AMB=''; C_CYA=''; C_RED=''; C_B=''; C_0=''
fi

step() { printf '\n%s==>%s %s%s%s\n' "$C_AMB" "$C_0" "$C_B" "$*" "$C_0"; }
log()  { printf '    %s\n' "$*"; }
ok()   { printf '  %s✔%s %s\n' "$C_CYA" "$C_0" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_AMB" "$C_0" "$*" >&2; }
die()  { printf '\n%s✖ %s%s\n' "$C_RED" "$*" "$C_0" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# lista de pacotes: ignora comentários e linhas vazias
pkglist() { local f; for f in "$@"; do sed -e 's/#.*//' -e 's/[[:space:]]//g' "$f"; done | grep -v '^$'; }

# backup único (o primeiro original fica guardado; reaplicar não o sobrescreve)
B1N_BACKUP="${XDG_STATE_HOME:-$HOME/.local/state}/b1n-dark/backup"
backup_once() { # $1 arquivo/diretório
    local src="$1" dst
    [[ -e "$src" && ! -L "$src" ]] || return 0
    dst="$B1N_BACKUP${src#"$HOME"}"
    [[ -e "$dst" ]] && return 0
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
}
