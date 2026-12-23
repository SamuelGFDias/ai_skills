#!/usr/bin/env bash
# sync-agents.sh — instala os agentes do arquiteto no diretório real de cada CLI,
# por symlink apontando para a config COMMITADA em arquiteto/dist/<cli>/.
#
# Por que symlink? Os agentes gerados são versionados no repo. Um git pull
# atualiza o conteúdo apontado; o symlink sempre reflete a última versão —
# sem rodar gerador nem copiar arquivos na mão.
#
# Override pessoal (não versionado): cli/<cli>/models.local.json, mesmo formato de models.json,
# mesclado por papel/campo sobre ele (ex.: {"executor-padrao": {"model": "opus", "effort": "high"}}).
# Os papéis citados nele NÃO viram symlink: são gerados já mesclados e copiados como arquivo real
# no destino, então um git pull de models.json/dist nunca sobrescreve a sua escolha. Os demais papéis
# continuam symlink. Para gerar o arquivo a partir dos defaults: bin/init-local-models.py <cli> [papéis...].
# Mudou o arquivo local, ou roles/ de um papel sobrescrito? Rode este script de novo.
#
# Só apaga o que veio daqui: link para dist/ ou cópia de uma versão que está no git (o Git Bash copia em vez de linkar).
# Qualquer outro arquivo com o nome de um papel vai para uma pasta "-reserva", ao lado da pasta de agentes, com aviso.
#
# Uso:
#   bin/sync-agents.sh                   # cria/atualiza symlinks em todos os CLIs
#   bin/sync-agents.sh claude            # só um CLI (claude|kilo|codex|gemini|antigravity|opencode)
#   bin/sync-agents.sh --dry-run         # só mostra o que faria (todos os CLIs)
#   bin/sync-agents.sh claude --dry-run  # só mostra o que faria (um CLI)
#   bin/sync-agents.sh --check           # valida drift do dist (roles+models vs commitado), todos os CLIs
#   bin/sync-agents.sh --check claude    # valida drift de um CLI só
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$REPO_DIR/dist"

ALL_CLIS=(claude kilo codex gemini antigravity opencode)

# alvo real de cada CLI:  dist/<cli> -> <dir real>/<arquivo>. Em case, porque o bash do macOS (3.2) não tem array associativo.
target_de() {
  case "$1" in
    claude)      echo "$HOME/.claude/agents" ;;
    kilo)        echo "$HOME/.config/kilo/agent" ;;
    codex)       echo "$HOME/.codex/agents" ;;
    gemini)      echo "$HOME/.gemini/agents" ;;
    antigravity) echo "$HOME/.gemini/config/agents" ;;
    opencode)    echo "$HOME/.config/opencode/agent" ;;
    *) return 1 ;;
  esac
}

# --check pode vir em qualquer posição ($1 ou $2), seguido opcionalmente do nome do cli
if [[ "${1:-}" == "--check" || "${2:-}" == "--check" ]]; then
  cli_arg=""
  for a in "$@"; do
    [[ "$a" == "--check" ]] && continue
    cli_arg="$a"
  done
  if [[ -n "$cli_arg" ]]; then
    python3 "$REPO_DIR/bin/build-agents.py" --check "$cli_arg" || exit $?
  else
    python3 "$REPO_DIR/bin/build-agents.py" --check || exit $?
  fi
  exit 0
fi

MODE="apply"
CLI_FILTER=""
for a in "$@"; do
  if [[ "$a" == "--dry-run" ]]; then
    MODE="dry-run"
  else
    CLI_FILTER="$a"
  fi
done

if [[ -n "$CLI_FILTER" ]]; then
  if ! target_de "$CLI_FILTER" >/dev/null; then
    echo "CLI desconhecido: '$CLI_FILTER' (use: ${ALL_CLIS[*]})" >&2
    exit 1
  fi
  CLIS=("$CLI_FILTER")
else
  CLIS=("${ALL_CLIS[@]}")
fi

LOCAL_TMP="$(mktemp -d)"
trap 'rm -rf "$LOCAL_TMP"' EXIT
AGORA="$(date +%Y%m%d-%H%M%S)"

# libera <caminho>: abre espaço para o agente daqui. Apaga o que veio deste repo e guarda o resto.
libera() {
  local reserva
  [ -e "$1" ] || [ -L "$1" ] || return 0
  if [ -L "$1" ]; then
    case "$(readlink "$1")" in
      "$DIST_DIR"/*) if [ "$MODE" = "apply" ]; then rm -f "$1"; fi; return 0 ;;
    esac
  elif git -C "$REPO_DIR" cat-file -e "$(git -C "$REPO_DIR" hash-object "$1")" 2>/dev/null; then
    if [ "$MODE" = "apply" ]; then rm -f "$1"; fi
    return 0
  fi
  reserva="$(dirname "$1")-reserva/$AGORA"
  echo "  AVISO: $1 tem conteúdo que não é deste repo; $MODE: guarda em $reserva" >&2
  if [ "$MODE" = "apply" ]; then mkdir -p "$reserva"; mv "$1" "$reserva/"; fi
}

for cli in "${CLIS[@]}"; do
  src="$DIST_DIR/$cli"
  dst="$(target_de "$cli")"
  [ -d "$src" ] || { echo "  AVISO: sem dist/$cli — rode bin/build-agents.py $cli e commite." >&2; continue; }
  if [ "$MODE" = "apply" ]; then mkdir -p "$dst"; fi

  # override local: gera só os papéis sobrescritos, já mesclados, num diretório temporário
  local_dir="$LOCAL_TMP/$cli"
  if [ -f "$REPO_DIR/cli/$cli/models.local.json" ]; then
    python3 "$REPO_DIR/bin/build-agents.py" "$cli" --local-out "$local_dir"
  fi

  for file in "$src"/*; do
    [ -f "$file" ] || continue
    name="$(basename "$file")"
    link="$dst/$name"

    if [ -f "$local_dir/$name" ]; then
      if [ ! -L "$link" ] && [ -f "$link" ] && cmp -s "$local_dir/$name" "$link"; then
        continue  # override local já aplicado
      fi
      libera "$link"  # antes do cp: num symlink, o cp escreveria em dist/ por cima do versionado
      echo "$MODE: cp (override local) $local_dir/$name -> $link"
      if [ "$MODE" = "apply" ]; then cp "$local_dir/$name" "$link"; fi
      continue
    fi

    if [ -L "$link" ] && [ "$(readlink "$link")" = "$file" ]; then
      continue  # já ok
    fi
    if [ ! -L "$link" ] && [ -f "$link" ] && cmp -s "$file" "$link"; then
      case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) continue ;; esac  # lá o ln -s copia: já está em dia
    fi
    libera "$link"
    echo "$MODE: ln -s $file $link"
    if [ "$MODE" = "apply" ]; then ln -s "$file" "$link"; fi
  done

  # segunda passada: remove symlinks órfãos — criados por este script (apontam
  # para dentro de $src) mas cujo arquivo de origem não existe mais.
  for link in "$dst"/*; do
    [ -L "$link" ] || continue
    target="$(readlink "$link")"
    case "$target" in
      "$src"/*) : ;;
      *) continue ;;  # não é nosso — não toca
    esac
    [ -e "$target" ] && continue  # destino ainda existe, ok
    echo "$MODE: rm $link  # órfão, apontava para $target"
    if [ "$MODE" = "apply" ]; then rm -f "$link"; echo "  removido órfão: $link"; fi
  done
done

echo "Feito ($MODE)."
