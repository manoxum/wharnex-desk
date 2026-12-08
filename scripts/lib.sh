#!/usr/bin/env bash
# Funções partilhadas por build-linux.sh e build-windows.sh (não executar diretamente).

# Lê VERSION (sem "v") para $VER
read_version() { VER=$(tr -d ' \r\n' < VERSION); VER=${VER#v}; [ -n "$VER" ] || { echo "VERSION vazio" >&2; exit 1; }; }

# build_go <GOOS> <GOARCH> <pasta-de-saída> <sufixo-exe> : backend, tunnel, supervisor (sem launcher)
build_go() {
  local os=$1 arch=$2 out=$3 x=$4
  mkdir -p "$out/bin"
  ( export GOOS=$os GOARCH=$arch CGO_ENABLED=0
    cd services/backend
    go build -trimpath -buildvcs=false -tags timetzdata -o "../../$out/bin/wharnex-backend$x" ./cmd/harness
    go build -trimpath -buildvcs=false -tags timetzdata -o "../../$out/bin/wharnex-tunnel$x" ./cmd/tunnel )
}

# build_web <pasta-de-saída> : frontend e webapp (Vite) → web/frontend, web/webapp
build_web() {
  local out=$1
  mkdir -p "$out/web"
  for w in frontend webapp; do
    ( cd "services/$w" && { [ -d node_modules ] || npm ci --no-audit --no-fund --progress=false; }
      if [ "$w" = frontend ]; then
        # API na mesma origem (o gateway faz o proxy de /api); sem URL embebido
        VITE_API_URL= VITE_WHARNEX_DEVELOPMENT_MODE=false npx vite build
      else
        npx vite build
      fi )
    rm -rf "$out/web/$w"; cp -r "services/$w/dist" "$out/web/$w"
  done
}

# build_config <pasta-de-saída>
build_config() {
  local out=$1
  mkdir -p "$out/config"
  cp config/supervisor.template.json config/deps.json "$out/config/"
  cp VERSION "$out/VERSION"   # lido pelo backend (WHARNESS_ROOT/VERSION)
}
