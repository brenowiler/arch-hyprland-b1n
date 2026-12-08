#!/usr/bin/env bash
# b1n dark — confere os arquivos do projeto (e, no sistema instalado, as configs aplicadas).
#   scripts/check.sh            valida o repositório
#   scripts/check.sh --home     valida também o que está em ~/.config
set -Euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"
FAIL=0
bad() { warn "$*"; FAIL=1; }

HOMECHK=0
[[ "${1:-}" == "--home" ]] && HOMECHK=1

step "Scripts"
SH_FILES=() PY_FILES=()
for f in "$ROOT"/install.sh "$ROOT"/scripts/*.sh "$ROOT"/config/bin/*; do
    [[ -f "$f" ]] || continue
    if head -n1 "$f" | grep -q python; then PY_FILES+=("$f"); continue; fi
    SH_FILES+=("$f")
    bash -n "$f" || bad "sintaxe: $f"
done
if have shellcheck; then
    (cd "$ROOT" && shellcheck -S warning -x "${SH_FILES[@]}") && ok "shellcheck" || bad "shellcheck"
else
    log "shellcheck não instalado (sudo pacman -S shellcheck): pulado"
fi

for f in "${PY_FILES[@]}"; do
    python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$f" || bad "sintaxe: $f"
done

step "JSON"
for f in "$ROOT"/config/swaync/config.json "$ROOT"/config/apps/*.json; do
    python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' "$f" || bad "JSON inválido: $f"
done
python3 -I -c '
import json,sys
t="\n".join(l for l in open(sys.argv[1]).read().split("\n") if not l.lstrip().startswith("//"))
d=json.loads(t)
for m in d["modules-left"]+d["modules-center"]+d["modules-right"]:
    assert m == "tray" or m in d, "módulo sem configuração: "+m
' "$ROOT/config/waybar/config.jsonc" && ok "waybar, swaync e perfis de apps" || bad "waybar config.jsonc"

step "Pacotes"
if have pacman; then
    mapfile -t pk < <(pkglist "$ROOT/packages/base.txt" "$ROOT/packages/desktop.txt" "$ROOT/packages/apps.txt")
    miss=$(for p in "${pk[@]}"; do pacman -Si "$p" >/dev/null 2>&1 || echo "$p"; done)
    [[ -z "$miss" ]] && ok "${#pk[@]} pacotes existem nos repositórios" || bad "não encontrados: $miss"
else
    log "sem pacman: pulado"
fi

step "Hyprland e apps"
hypr_cfg="$ROOT/config/hypr/hyprland.lua"
[[ $HOMECHK -eq 1 ]] && hypr_cfg="$HOME/.config/hypr/hyprland.lua"
if have Hyprland; then
    out="$(Hyprland --verify-config -c "$hypr_cfg" 2>&1 | sed -n '/Config parsing result/,$p')"
    if grep -q 'config ok' <<<"$out"; then ok "Hyprland: $hypr_cfg"; else bad "Hyprland: $out"; fi
else
    log "Hyprland não instalado: pulado"
fi
fz="$ROOT/config/fuzzel/fuzzel.ini"
[[ $HOMECHK -eq 1 ]] && fz="$HOME/.config/fuzzel/fuzzel.ini"
if have fuzzel; then
    fuzzel --config "$fz" --check-config && ok "fuzzel" || bad "fuzzel: $fz"
fi

echo
if [[ $FAIL -eq 0 ]]; then ok "tudo certo"; else die "há problemas acima"; fi
