#!/usr/bin/env bash
# Testa o init.sh das quatro skills que têm um. Eles são cópias: três iguais, e o da vault-factory com um trecho a
# mais (vault-read). Mudou um, mude os outros. Cada caso usa um HOME temporário e uma cópia da pasta scripts/.
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

FALHAS=0
confere() { # rótulo esperado obtido
  if [[ "$2" == "$3" ]]; then echo "OK:   $1"; else echo "FALHA: $1 (esperado: $2; veio: $3)"; FALHAS=$((FALHAS + 1)); fi
}

for s in azuredevops-api nuget-factory; do
  confere "$s: init.sh igual ao da keycloak-api" "" "$(diff "$REPO/keycloak-api/scripts/init.sh" "$REPO/$s/scripts/init.sh")"
done
confere "vault-factory: init.sh só acrescenta linhas" 0 "$(diff "$REPO/keycloak-api/scripts/init.sh" "$REPO/vault-factory/scripts/init.sh" | grep -c '^<')"

for s in azuredevops-api keycloak-api nuget-factory vault-factory; do
  mkdir -p "$TMP/$s"
  cp -r "$REPO/$s/scripts" "$TMP/$s/"
  SCRIPTS="$TMP/$s/scripts"
  CLI="$(head -n 1 "$SCRIPTS/.expose")"
  GERADO="alias $CLI=\"$SCRIPTS/$CLI.sh\""
  init() { HOME="$1" bash "$SCRIPTS/init.sh" > /dev/null 2>&1; }

  # arquivo novo, e segunda execução sem mudar nada
  H="$TMP/$s/novo"; mkdir "$H"
  init "$H"; cp "$H/.zshrc" "$H/antes"; init "$H"
  confere "$s: alias uma vez" 1 "$(grep -cxF "$GERADO" "$H/.zshrc")"
  confere "$s: segunda execução não muda o arquivo" "$(<"$H/antes")" "$(<"$H/.zshrc")"

  # bloco do formato anterior (sem linha de fim) seguido de aliases da pessoa, com o .zshrc num link
  H="$TMP/$s/antigo"; mkdir "$H"
  PESSOA="alias gs='git status'"$'\n'"alias curto=\"$SCRIPTS/$CLI.sh\""
  printf 'export A=1\n\n# %s skill aliases\n%s\n%s\n' "$s" "$GERADO" "$PESSOA" > "$H/dotfile"
  chmod 640 "$H/dotfile"; ln -s dotfile "$H/.zshrc"
  init "$H"
  confere "$s: bloco antigo trocado, resto igual" "export A=1

# BEGIN $s skill aliases
$(sed -n "/^# BEGIN/,/^# END/p" "$TMP/$s/novo/.zshrc" | sed '1d;$d')
# END $s skill aliases
$PESSOA" "$(<"$H/dotfile")"
  confere "$s: link e permissão mantidos" "dotfile 640" "$(readlink "$H/.zshrc") $(stat -c %a "$H/dotfile" 2>/dev/null || stat -f %Lp "$H/dotfile")"

  # arquivo da pessoa com o nome do comando
  H="$TMP/$s/bin-da-pessoa"; mkdir -p "$H/.local/bin"; echo "da pessoa" > "$H/.local/bin/$CLI"
  init "$H"
  confere "$s: arquivo da pessoa em ~/.local/bin fica" "da pessoa" "$(head -n 1 "$H/.local/bin/$CLI")"
done

echo
[[ $FALHAS -eq 0 ]] && echo "Todos os testes passaram." || { echo "$FALHAS falha(s)."; exit 1; }
