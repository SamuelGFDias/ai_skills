#!/usr/bin/env bash
# Cria no client de destino as roles que existem no client de origem e faltam no destino
# (mesmo nome de client nos dois ambientes). Idempotente — roles já existentes são puladas.
# Uso: kc-mirror-client-roles.sh <sourceCredAlias|realmAlias> <targetCredAlias|realmAlias> <clientIdName>
#   origem/destino aceitam também um realmAlias (ver comentário em kc-list-clients.sh) — útil
#   quando não há credencial com permissão de realm-management no realm de destino: passe o
#   realm e a skill resolve sozinha uma credencial de admin do master da mesma instância.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

SRC_ALIAS="${1:?uso: kc-mirror-client-roles.sh <sourceCredAlias|realmAlias> <targetCredAlias|realmAlias> <clientIdName>}"
TGT_ALIAS="${2:?}"
CLIENT_NAME="${3:?}"

SRC_JSON="$("$SCRIPT_DIR/kc-client-roles.sh" "$SRC_ALIAS" "$CLIENT_NAME")"
TGT_JSON="$("$SCRIPT_DIR/kc-client-roles.sh" "$TGT_ALIAS" "$CLIENT_NAME")"

# JSON pelo stdin: argumento de processo tem limite de tamanho, e client com muitas roles passa dele
MISSING="$(printf '[%s,%s]' "$SRC_JSON" "$TGT_JSON" | python3 -c "
import json, sys
src, tgt = json.load(sys.stdin)
tgt_names = {r['name'] for r in tgt}
print(json.dumps([[r['name'], r.get('description') or ''] for r in src if r['name'] not in tgt_names]))
")"
COUNT="$(printf '%s' "$MISSING" | python3 -c "import json, sys; print(len(json.load(sys.stdin)))")"

if [ "$COUNT" = "0" ]; then
  echo "client '${CLIENT_NAME}': já em paridade, nada a criar."
  exit 0
fi

echo "client '${CLIENT_NAME}': criando ${COUNT} role(s) em ${TGT_ALIAS}..."
# Nome e descrição terminam em NUL: a descrição pode ter tab e quebra de linha. Descritor 3, porque o
# stdin é do comando chamado, que pode perguntar algo.
while IFS= read -r -d '' name <&3 && IFS= read -r -d '' desc <&3; do
  "$SCRIPT_DIR/kc-create-client-role.sh" "$TGT_ALIAS" "$CLIENT_NAME" "$name" "$desc"
done 3< <(printf '%s' "$MISSING" | python3 -c "
import json, sys
for role in json.load(sys.stdin):
    sys.stdout.write(''.join(text + chr(0) for text in role))
")
