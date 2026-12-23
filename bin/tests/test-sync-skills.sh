#!/usr/bin/env bash
# test-sync-skills.sh — o sync instala as skills e só apaga o que ele criou.
# Uso: bash bin/tests/test-sync-skills.sh
# Roda num HOME e num repo temporários, em modo symlink, em modo cópia e, se houver pwsh, com o sync-skills.ps1.
set -euo pipefail

BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FALHAS=0

confere() { # <descrição> <comando...>
  local nome="$1"; shift
  if "$@"; then echo "ok    $MODO: $nome"; else echo "FALHA $MODO: $nome"; FALHAS=$((FALHAS + 1)); fi
}
ausente() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
contem() { grep -qF -- "$2" "$1"; }

sincroniza() { # <alvo> [--dry-run]; saída em $TMP/log
  case "$MODO" in
    ps1) HOME="$CASA" pwsh -NoProfile -File "$REPO/bin/sync-skills.ps1" -Cli "$1" ${2:+-DryRun} ;;
    *) HOME="$CASA" FORCE_LINK_MODE="$MODO" bash "$REPO/bin/sync-skills.sh" "$@" ;;
  esac > "$TMP/log" 2>&1
}

MODOS="symlink copy"
if command -v pwsh > /dev/null; then MODOS="$MODOS ps1"; fi
for MODO in $MODOS; do
  CASA="$TMP/$MODO/casa" REPO="$TMP/$MODO/repo"
  SKILLS="$CASA/.claude/skills"
  mkdir -p "$REPO/bin" "$REPO/alfa" "$REPO/beta" "$CASA/.gemini/config" "$TMP/$MODO/outro"
  cp "$BIN/sync-skills.sh" "$BIN/sync-skills.ps1" "$REPO/bin/"
  echo alfa > "$REPO/alfa/SKILL.md"
  echo beta > "$REPO/beta/SKILL.md"

  sincroniza claude
  confere "instala as skills" contem "$SKILLS/alfa/SKILL.md" alfa

  # O que é do usuário: skill local, link para outro projeto (inteiro e quebrado) e cópia adaptada de uma skill.
  mkdir "$SKILLS/minha"; echo dado > "$SKILLS/minha/SKILL.md"
  ln -s "$TMP/$MODO/outro" "$SKILLS/projeto"
  ln -s "$TMP/$MODO/fora-do-ar" "$SKILLS/quebrado"
  cp -RL "$SKILLS/alfa" "$SKILLS/alfa-minha"
  # A skill alfa sai do repo, e entra uma com o nome da skill local.
  mv "$REPO/alfa" "$TMP/$MODO/alfa-que-saiu"
  mkdir "$REPO/minha"; echo repo > "$REPO/minha/SKILL.md"

  sincroniza claude --dry-run
  confere "dry-run não muda nada" contem "$SKILLS/minha/SKILL.md" dado
  confere "dry-run avisa o que guardaria" contem "$TMP/log" skills-reserva

  sincroniza claude
  confere "tira a skill que saiu do repo" ausente "$SKILLS/alfa"
  confere "mantém link para outro projeto" test -L "$SKILLS/projeto"
  confere "mantém link quebrado de outro projeto" test -L "$SKILLS/quebrado"
  confere "mantém cópia adaptada" contem "$SKILLS/alfa-minha/SKILL.md" alfa
  confere "instala a skill de mesmo nome" contem "$SKILLS/minha/SKILL.md" repo
  confere "guarda a skill local de mesmo nome" contem "$(echo "$CASA"/.claude/skills-reserva/*/minha/SKILL.md)" dado
  sincroniza claude
  confere "não guarda de novo na rodada seguinte" test "$(find "$CASA/.claude/skills-reserva" -name SKILL.md | wc -l)" -eq 1

  # Um item só na lista: é o caso em que o PowerShell troca lista por texto.
  mkdir -p "$CASA/.config/kilo"
  echo '{"skills": {"paths": ["/opt/outras"]}}' > "$CASA/.config/kilo/kilo.jsonc"
  echo '{"entries": [{"path": "/opt/outras"}]}' > "$CASA/.gemini/config/skills.json"
  for _ in 1 2; do sincroniza kilo; sincroniza gemini; done
  confere "kilo: acrescenta sem perder o que havia" \
    test "$(jq -c .skills.paths "$CASA/.config/kilo/kilo.jsonc")" = "[\"/opt/outras\",\"$REPO\"]"
  confere "gemini: acrescenta sem perder o que havia" \
    test "$(jq -c '[.entries[].path]' "$CASA/.gemini/config/skills.json")" = "[\"/opt/outras\",\"$REPO\"]"
  printf '{\n  // nota\n  "skills": {}\n}\n' > "$CASA/.config/kilo/kilo.jsonc"
  sincroniza kilo
  confere "kilo: não regrava arquivo com comentário" contem "$CASA/.config/kilo/kilo.jsonc" '// nota'

  # Pasta de skills que é um link para o próprio clone, e argumento errado: para sem mexer em nada.
  mv "$SKILLS" "$TMP/$MODO/skills-de-antes"
  ln -s "$REPO" "$SKILLS"
  if sincroniza claude; then echo aceitou > "$TMP/log"; fi
  confere "recusa o próprio clone como destino" contem "$TMP/log" "clone deste repo"
  confere "o clone fica inteiro" contem "$REPO/beta/SKILL.md" beta
  if sincroniza --dryrun; then echo aceitou > "$TMP/log"; fi
  confere "recusa argumento desconhecido" test "$(cat "$TMP/log")" != aceitou
done

[ "$FALHAS" -eq 0 ] || { echo "$FALHAS falha(s)"; exit 1; }
echo "tudo certo ($MODOS)"
