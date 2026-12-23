#!/usr/bin/env bash
# test-instalador.sh — a rotina diária roda, e o instalador não perde nada do usuário.
# Uso: bash bin/tests/test-instalador.sh
# Roda num HOME e num clone temporários, com um crontab de mentira. Os scripts usam o primeiro bash do PATH: para
# testar com o 3.2 do macOS, ponha a pasta dele na frente.
set -euo pipefail

BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FALHAS=0

confere() { # <descrição> <comando...>
  local nome="$1"; shift
  if "$@"; then echo "ok    $nome"; else echo "FALHA $nome"; FALHAS=$((FALHAS + 1)); fi
}
ausente() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
contem() { grep -qF -- "$2" "$1"; }
aponta() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }
roda() { # <código esperado> <comando...>; saída em $TMP/log
  local esperado="$1" rc=0; shift
  "$@" > "$TMP/log" 2>&1 || rc=$?
  [ "$rc" -eq "$esperado" ] || { sed 's/^/      /' "$TMP/log"; return 1; }
}

export HOME="$TMP/casa"
unset AI_SKILLS_CONFIG_DIR AI_SKILLS_LOG_DIR AI_SKILLS_UPDATE_TIME AI_SKILLS_UPDATE_DAYS AI_SKILLS_UPDATE_SYNC \
  AI_SKILLS_UPDATE_NICEIONICE AI_SKILLS_LOG_MAX_BYTES
export AI_SKILLS_UPDATE_LANG=C GIT_CONFIG_NOSYSTEM=1
REPO="$TMP/meu clone"
AGENTES="$HOME/.claude/agents"
DIST="$REPO/arquiteto/dist/claude"

# Clone com dois commits: no primeiro, o executor-padrao tem uma versão antiga.
mkdir -p "$HOME" "$REPO" "$TMP/falsos"
cp -R "$BIN" "$BIN/../arquiteto" "$REPO/"
rm -f "$REPO"/arquiteto/cli/*/models.local.json
git config --global user.name teste
git config --global user.email teste@example.com
git -C "$REPO" init -q
cp "$DIST/executor-padrao.md" "$TMP/atual.md"
echo "versão antiga" > "$DIST/executor-padrao.md"
git -C "$REPO" add -A; git -C "$REPO" commit -qm antiga
cp "$TMP/atual.md" "$DIST/executor-padrao.md"
git -C "$REPO" add -A; git -C "$REPO" commit -qm atual
git clone -q --bare "$REPO" "$TMP/remoto.git"
git -C "$REPO" remote add origin "$TMP/remoto.git"

cat > "$TMP/falsos/crontab" <<'EOF_CRONTAB'
#!/bin/sh
if [ "$1" = -l ]; then cat "$HOME/crontab.txt" 2>/dev/null; else cat > "$HOME/crontab.txt"; fi
EOF_CRONTAB
printf '#!/bin/sh\n' > "$TMP/falsos/claude"
cp "$TMP/falsos/claude" "$TMP/falsos/opencode"
chmod +x "$TMP/falsos"/*
export PATH="$TMP/falsos:$PATH"

# --- rotina diária
CRON="$HOME/crontab.txt"
LOG="$HOME/.local/state/ai-skills/update-daily.log"
confere "simula o agendamento sem mexer em nada" roda 0 "$REPO/bin/install.sh" --schedule --dry-run
confere "a simulação não cria o crontab" ausente "$CRON"
confere "agenda" roda 0 "$REPO/bin/update-daily.sh" --install --no-sync --time 07:30
# O cron entrega ao sh tudo o que vem depois dos cinco campos de horário.
confere "a linha agendada roda no sh" roda 0 sh -c "$(sed -E 's/^([^ ]+ ){5}//' "$CRON")"
confere "a rotina chega ao fim" contem "$LOG" "fim: ok"
echo '0 1 * * * outra-tarefa' >> "$CRON"
confere "agenda de novo" roda 0 "$REPO/bin/install.sh" --time 08:00
confere "fica uma entrada só, e a outra tarefa continua" \
  test "$(grep -c update-daily "$CRON") $(grep -c outra-tarefa "$CRON")" = "1 1"
confere "desagenda" roda 0 "$REPO/bin/install.sh" --uninstall
confere "sobra só a outra tarefa" test "$(cat "$CRON")" = '0 1 * * * outra-tarefa'
: > "$CRON"
roda 0 "$REPO/bin/update-daily.sh" --install
confere "desagenda quando só há a rotina" roda 0 "$REPO/bin/update-daily.sh" --uninstall
confere "o crontab fica vazio" test ! -s "$CRON"

# --- modelo padrão do opencode
OPENCODE="$HOME/.config/opencode/opencode.jsonc"
printf '{\n  // nota\n  "theme": "x"\n}\n' > "$OPENCODE"
confere "opencode com comentário não para o instalador" roda 0 "$REPO/bin/install.sh"
confere "opencode: o comentário fica" contem "$OPENCODE" '// nota'
echo '{"theme": "x"}' > "$OPENCODE"
roda 0 "$REPO/bin/install.sh"
confere "opencode: acrescenta o modelo e mantém o resto" \
  test "$(jq -r 'has("model"), .theme' "$OPENCODE" | paste -sd' ' -)" = "true x"

# --- instruções globais
printf 'antes\n\n<!-- BEGIN ai-skills:import (x) -->\n@ai-skills.md\n\ndepois\n' > "$HOME/.claude/CLAUDE.md"
cp "$HOME/.claude/CLAUDE.md" "$TMP/sem-fim.md"
confere "bloco sem a linha END não para o instalador" roda 0 "$REPO/bin/sync-global-config.sh" claude --yes
confere "avisa do bloco sem a linha END" contem "$TMP/log" "sem a linha END"
confere "e não mexe no arquivo" cmp -s "$TMP/sem-fim.md" "$HOME/.claude/CLAUDE.md"
printf 'antes\n\n<!-- BEGIN ai-skills:uso-skills -->\nvelho\n<!-- END ai-skills:uso-skills -->\n\ndepois\n' > "$HOME/.claude/CLAUDE.md"
roda 0 "$REPO/bin/sync-global-config.sh" claude
confere "troca o bloco antigo e mantém o que o usuário escreveu" \
  test "$(grep -cE '^(antes|depois|@ai-skills.md)$' "$HOME/.claude/CLAUDE.md") $(grep -c velho "$HOME/.claude/CLAUDE.md")" = "3 0"

# --- agentes do arquiteto
SYNC="$REPO/arquiteto/bin/sync-agents.sh"
confere "simula os agentes" roda 0 "$SYNC" gemini --dry-run
confere "a simulação não cria a pasta" ausente "$HOME/.gemini/agents"
confere "recusa CLI desconhecido" roda 1 "$SYNC" outro
confere "o instalador já criou os links" aponta "$AGENTES/executor-padrao.md" "$DIST/executor-padrao.md"
cp "$TMP/falsos/claude" "$TMP/falsos/agy"
roda 0 "$REPO/bin/install.sh"
confere "com o agy, instala os papéis do Antigravity" \
  aponta "$HOME/.gemini/config/agents/executor-padrao.md" "$REPO/arquiteto/dist/antigravity/executor-padrao.md"
rm "$TMP/falsos/agy"

rm "$AGENTES"/executor-*.md "$AGENTES/revisor-padrao.md"
echo "versão antiga" > "$AGENTES/executor-padrao.md"              # cópia que o instalador fez no Windows
echo "do usuário" > "$AGENTES/executor-critico.md"
echo "do usuário" > "$TMP/fora.md"; ln -s "$TMP/fora.md" "$AGENTES/revisor-padrao.md"
ln -s "$DIST/papel-que-saiu.md" "$AGENTES/papel-que-saiu.md"
confere "simula com arquivo do usuário no caminho" roda 0 "$SYNC" claude --dry-run
confere "a simulação avisa o que guardaria" contem "$TMP/log" agents-reserva
confere "e não guarda" ausente "$HOME/.claude/agents-reserva"
confere "sincroniza com arquivo do usuário no caminho" roda 0 "$SYNC" claude
confere "troca a cópia antiga por link" aponta "$AGENTES/executor-padrao.md" "$DIST/executor-padrao.md"
confere "troca o arquivo do usuário por link" aponta "$AGENTES/executor-critico.md" "$DIST/executor-critico.md"
confere "guarda o arquivo e o link do usuário, e só eles" \
  test "$(ls "$HOME"/.claude/agents-reserva/*/)" = $'executor-critico.md\nrevisor-padrao.md'
confere "o conteúdo guardado é o do usuário" contem "$(echo "$HOME"/.claude/agents-reserva/*/executor-critico.md)" "do usuário"
confere "tira o link do papel que saiu" ausente "$AGENTES/papel-que-saiu.md"

echo '{"executor-padrao": {"model": "opus"}}' > "$REPO/arquiteto/cli/claude/models.local.json"
for _ in 1 2; do roda 0 "$SYNC" claude; done
confere "escolha local vira arquivo" test ! -L "$AGENTES/executor-padrao.md"
confere "escolha local vale" contem "$AGENTES/executor-padrao.md" "model: opus"
confere "escolha local não altera o dist" git -C "$REPO" diff --quiet
confere "não guardou mais nada" test "$(find "$HOME/.claude/agents-reserva" ! -type d | wc -l)" -eq 2

[ "$FALHAS" -eq 0 ] || { echo "$FALHAS falha(s)"; exit 1; }
echo "tudo certo (bash $BASH_VERSION)"
