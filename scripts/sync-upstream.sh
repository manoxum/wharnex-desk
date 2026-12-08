#!/usr/bin/env bash
# Traz as alterações do projeto de origem (wharnex) para services/{backend,frontend,webapp,desktop}.
# Os serviços são cópias vendorizadas; as adaptações do Wharnex Desk que não existem na origem
# (ficheiros *_windows.go / *_unix.go listados em scripts/local-files.txt) são preservadas, e os
# ficheiros alterados à mão (listados em scripts/patched-files.txt) NÃO são sobrescritos: são mostrados
# para revisão manual.
#   UPSTREAM  repositório git ou pasta local (omissão https://github.com/manoxum/wharnex.git)
#   REF       ramo/tag (omissão main)
#   APPLY=1   aplica; sem isto faz só um ensaio (lista as diferenças)
set -euo pipefail
cd "$(dirname "$0")/.."
UP=${UPSTREAM:-https://github.com/manoxum/wharnex.git}; REF=${REF:-main}
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
git clone --quiet --depth 1 --branch "$REF" "$UP" "$TMP/up"
for s in backend frontend webapp desktop; do
  EXCL=(--exclude node_modules --exclude dist --exclude Dockerfile --exclude nginx.conf)
  while read -r f; do [ -z "$f" ] || [[ "$f" = \#* ]] || EXCL+=(--exclude "/${f#services/$s/}"); done < <(cat scripts/local-files.txt scripts/patched-files.txt | grep "^services/$s/" || true)
  if [ -n "${APPLY:-}" ]; then rsync -ac "${EXCL[@]}" "$TMP/up/services/$s/" "services/$s/"; else rsync -acni --out-format='%i %n' "${EXCL[@]}" "$TMP/up/services/$s/" "services/$s/" | grep -v '^\.' || true; fi
done
echo "Revise os ficheiros em scripts/patched-files.txt contra a origem e atualize VERSION com scripts/sync-version.sh."
