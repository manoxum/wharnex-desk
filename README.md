# wharnex-desk

Distribuição **desktop nativa** do [Wharnex](https://github.com/manoxum/wharnex) para **Linux e Windows, sem Docker**.
Cada serviço do `compose.yml` original passa a ser um processo nativo gerido por um supervisor, tudo ligado só a
`127.0.0.1`, com os dados no diretório do utilizador. O Docker deixa de ser necessário para correr a aplicação; só é
usado (opcionalmente, ligando-se ao daemon do anfitrião) para a **monitorização de contentores** e para o modo de
execução `docker`. Nada corre dentro do Docker.

Abordagem e estrutura derivadas do projeto de referência `flowcore-desk` (launcher + supervisor + Electron).

## Serviços (compose → nativo)

| Compose | Nativo | Porta (127.0.0.1) |
|---|---|---|
| `database` (postgres 17) | `deps/postgres` (binários 17.12.0, theseus-rs), `initdb` automático | 6981 |
| `minio` (pgsty/silo) | `deps/silo` (`RELEASE.2026-10-18T00-00-00Z`) | 6982 (API), 6983 (consola) |
| `tunnel` | `bin/wharnex-tunnel` (opcional: a falha não derruba a stack) | 6984 |
| `backend` | `bin/wharnex-backend` (Go, `cmd/harness`) | 6980 (+ pprof 6985) |
| `frontend` | `web/frontend` servido pelo supervisor | gateway 6969 |
| `webapp` | `web/webapp` servido pelo supervisor | gateway remoto 6970 |
| `gateway` (nginx) | gateway do supervisor (`/api` → backend, SPA, WebSocket/streams, sem timeouts de leitura) | 6969 / 6970 |

O gateway **6969** serve o frontend e `/api/` (apaga o cabeçalho `X-Wharnex-Remote`); o **6970** serve o webapp do
ingress remoto (origem dos túneis) e marca `X-Wharnex-Remote: 1`. O supervisor recusa gateways fora de loopback.
As portas podem ser mudadas no assistente de setup.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `services/backend`, `frontend`, `webapp`, `desktop` | Código do Wharnex (cópia limpa, sem Docker). O backend tem pequenos ajustes para compilar no Windows (ver `scripts/patched-files.txt`) |
| `launcher/` | `wharnex-desk[.exe]`: splash → preparação (segredos, dependências, initdb) → serviços → Desktop; atualizador por releases GitHub. Modos `--services`, `--bootstrap`, `--restart`, `--stop`, `--update`, `--no-desktop`, `--version` |
| `supervisor/` | `wharnex-supervisor[.exe]`: arranca/vigia/para os processos (ordem, `waitTcp/waitHttp`, `oneShot`, `optional`, reinício `on-failure`, comando de paragem do Postgres) e serve os gateways |
| `desktop/` | Electron: splash (`--splash`), **assistente de setup** (Acesso · Planeador · Execução · Docker · Revisão) e o Desktop completo do Wharnex (`services/desktop`, copiado no empacotamento) |
| `config/` | `supervisor.template.json` (processos e gateways) e `deps.json` (URLs + sha256 das dependências de terceiros) |
| `scripts/` | `build-linux.sh`, `build-windows.sh`, `release.sh`, `sign-windows.sh`, `winres.sh`, `sync-version.sh`, `sync-upstream.sh` |
| `installer/` | `install.sh` + `.desktop` + unidade systemd `--user` (Linux); `install.ps1` + `wharnex-desk.iss` (Windows) |

## Dados, segredos e modelo de execução

A instalação é **por utilizador** (o backend precisa do `HOME`, git, ssh e dos projetos do utilizador; por isso não corre como serviço de sistema/SYSTEM).

* App (substituída pelas atualizações): Linux `~/.local/opt/wharnex-desk`, Windows `%LOCALAPPDATA%\Programs\WharnexDesk`.
* Dados: Linux `${XDG_DATA_HOME:-~/.local/share}/wharnex-desk`, Windows `%LOCALAPPDATA%\WharnexDesk`
  (`deps/`, `postgres/`, `minio/`, `state/`, `config/`, `logs/`, `run/`, `setup.env`).
* **Segredos gerados no primeiro arranque** (`config/secrets.env`, 0600, crypto/rand, nunca regenerados): palavra-passe da base,
  utilizador/palavra-passe do MinIO, token do tunnel. Não existem segredos no repositório nem no pacote.
* `setup.env` (assistente, 0600) tem a última palavra sobre os valores por omissão.
* Serviços: Linux `systemctl --user` (`wharnex-desk.service`) ou processo direto; Windows processo direto do utilizador (`-AutoStart` no `install.ps1` arranca-os no início de sessão).

## Docker (opcional)

* O backend liga-se ao daemon do anfitrião (`DOCKER_HOST`, definível no passo “Docker” do setup) apenas para listar/ver logs/arrancar/parar contentores.
* **Execução de comandos dos planos:** omissão `docker` (como no original; requer Docker e a imagem do runner). Sem Docker, escolha `local` no setup:
  os comandos correm **diretamente no utilizador, sem fronteira de contentor**, e exige consentimento explícito (`HARNESS_ALLOW_LOCAL_SANDBOX`).
* Não suportado nesta distribuição: a auto-evolução por stack Docker (`WHARNESS_SERVICES_MODE=stack`, handover/rolling) e os helpers de ponte `terminald/hostpty` (o backend corre no anfitrião).

## Build

Requisitos: Go ≥ 1.22 (o backend usa a versão do seu `go.mod`), Node 22, npm; `zip`/`tar`; para Windows com assinatura `osslsigncode` ou Java (jsign).

```bash
scripts/build-linux.sh      # dist/linux  + dist/release/wharnex-desk-<ver>-linux-amd64.tar.gz
scripts/build-windows.sh    # dist/win32  + dist/release/wharnex-desk-<ver>-windows-amd64.zip  (assina; SIGN=off salta)
# opções: SKIP_DESKTOP=1  SKIP_WEB=1  NO_SYNC=1  (VERSION vem de manoxum/wharnex em origin/main; NO_SYNC usa o local)
```

Os scripts **não publicam**. Para publicar uma release (requer `gh` com escrita): `PUBLISH=1 scripts/release.sh` (variáveis `PLATFORM`, `RELEASE_REPO`).
Windows: compilar `installer/wharnex-desk.iss` com Inno Setup (`iscc /DVersion=<ver>`) → `WharnexDesk-Setup-<ver>.exe`.

## Instalação

```bash
# Linux (a partir do .tar.gz da release ou de dist/linux)
./installer/install.sh            # --uninstall [--purge] para remover
```
```powershell
# Windows
.\installer\install.ps1           # -AutoStart, -Uninstall [-Purge]
```
No primeiro arranque o launcher descarrega **PostgreSQL 17 e Silo** (≈80 MB, sha256 verificado contra `config/deps.json`), gera os segredos e inicializa a base.
Depois abre o assistente de setup, grava `setup.env` e reinicia os serviços.

## Atualizações

`version.json` (`project`, `version`, `repo`) no pacote indica ao launcher onde procurar: a maior release estável com tag `wharnex-desk-v<versão>` em `manoxum/wharnex-desk`;
sha256 conferido contra `SHA256SUMS`, aplicação com rollback (`bin/`, `web/`, `desktop/`, launcher, config do pacote; **nunca** dados, `deps/` nem segredos).
`WHARNEX_DESK_UPDATE=off` desativa; `WHARNEX_DESK_UPDATE_REPO`, `_API`, `_TOKEN` ajustam a origem.

## Testes

```bash
(cd supervisor && go test ./...)     # supervisor falso (processos fake), gateway, cabeçalhos, loopback
(cd launcher && go test ./...)       # segredos, dependências (download/sha256/extração segura), atualizador, template
(cd desktop && npm test)             # esquema/validação do setup
(cd services/backend && go build ./... && GOOS=windows go build ./cmd/...)
```

## Estado / por validar

* **Validado em Linux** (build + stack real com Postgres 17 e Silo: bootstrap, arranque, gateways, `/api/health`, `--restart`, `--stop`). **Não testado em Windows nem em Electron com ecrã**: só cross-compilação e testes unitários.
* Backend no Windows compila, mas funcionalidades dependentes de Unix (PTY/terminais, git bridge, alguns recuperadores) não foram validadas.
* Pacote PostgreSQL para Windows (theseus-rs, MSVC) pode precisar do runtime VC++ instalado.
* O Desktop completo do Wharnex é carregado dentro do shell Electron; o empacotamento e o arranque real precisam de validação em máquina com ambiente gráfico (há fallback `WHARNEX_DESK_SHELL=simple`).
* O frontend é construído com `VITE_WHARNESS_INSTANCE_ID` vazio (a etiqueta da instância vive só no runtime/Desktop).
* Releases binárias ainda não publicadas; certificado de assinatura Windows próprio (gerado em `~/.config/wharnex-desk-signing`) a substituir por um de CA pública.
* `database-init` (`createdb`) regista um erro inofensivo (“already exists”) em cada arranque após o primeiro.
