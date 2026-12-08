#!/usr/bin/env bash
# Atualiza ./VERSION com o VERSION do projeto de origem (wharnex) em origin/main (remoto, não a cópia local).
#   UPSTREAM_REPO  omissão manoxum/wharnex
#   UPSTREAM_REF   omissão main
#   NO_SYNC=1      não consulta o remoto (usa o VERSION existente)
set -euo pipefail
cd "$(dirname "$0")/.."
[ -z "${NO_SYNC:-}" ] || { echo "NO_SYNC: VERSION mantido ($(cat VERSION 2>/dev/null))"; exit 0; }
REPO=${UPSTREAM_REPO:-manoxum/wharnex}; REF=${UPSTREAM_REF:-main}
v=""
if command -v gh >/dev/null; then
  v=$(gh api -H "Accept: application/vnd.github.raw" "repos/$REPO/contents/VERSION?ref=$REF" 2>/dev/null || true)
fi
if [ -z "$v" ] && command -v curl >/dev/null; then
  v=$(curl -fsSL "https://raw.githubusercontent.com/$REPO/$REF/VERSION" 2>/dev/null || true)
fi
v=$(printf '%s' "$v" | tr -d ' \r\n')
if ! printf '%s' "$v" | grep -Eq '^v?[0-9]+(\.[0-9]+)*$'; then
  echo "Não foi possível obter um VERSION válido de $REPO@$REF (obtido: '${v:0:40}'). Use NO_SYNC=1 para usar o VERSION local." >&2
  exit 1
fi
old=$(cat VERSION 2>/dev/null || true)
printf '%s\n' "$v" > VERSION
echo "VERSION: ${old:-<vazio>} → $v ($REPO@$REF)"
