#!/usr/bin/env bash
# Espelha, de uma credencial/realm de origem para um de destino, os client-role-mappings
# de um group (por path). Cria o group no destino se não existir. Idempotente. Role que não existe no
# client de destino é listada em stderr e fica de fora; nesse caso o comando termina com erro.
# Uso: kc-mirror-group-roles.sh <sourceCredAlias|realmAlias> <targetCredAlias|realmAlias> <groupPath> <clientIdName> [--recursive]
#   groupPath ex: /MeuApp/Administrador
#   --recursive: aplica também a todos os subgrupos (por nome) da origem
#   origem/destino aceitam também um realmAlias (ver comentário em kc-list-clients.sh) — útil
#   quando não há credencial com permissão de realm-management no realm de destino: passe o
#   realm e a skill resolve sozinha uma credencial de admin do master da mesma instância.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib-env.sh
source "$SCRIPT_DIR/lib-env.sh"

RECURSIVE=0
ARGS=()
for a in "$@"; do
  if [ "$a" = "--recursive" ]; then RECURSIVE=1; else ARGS+=("$a"); fi
done
set -- "${ARGS[@]}"

SRC_ALIAS="${1:?uso: kc-mirror-group-roles.sh <sourceCredAlias|realmAlias> <targetCredAlias|realmAlias> <groupPath> <clientIdName> [--recursive]}"
TGT_ALIAS="${2:?}"
GROUP_PATH="${3:?}"
CLIENT_NAME="${4:?}"

resolve_target_credential "$SRC_ALIAS"
SRC_CRED_ALIAS="$CRED_ALIAS"
SRC_BASE="$KEYCLOAK_BASE_URL"
SRC_REALM="$TARGET_REALM"

resolve_target_credential "$TGT_ALIAS"
TGT_CRED_ALIAS="$CRED_ALIAS"
TGT_BASE="$KEYCLOAK_BASE_URL"
TGT_REALM="$TARGET_REALM"

SRC_TOKEN="$("$SCRIPT_DIR/kc-token.sh" "$SRC_CRED_ALIAS")"
TGT_TOKEN="$("$SCRIPT_DIR/kc-token.sh" "$TGT_CRED_ALIAS")"

client_uuid() { # base realm token clientName
  local resp
  resp="$(api_request GET "$1/admin/realms/$2/clients?clientId=$4" -H "Authorization: Bearer $3")" || exit 1
  echo "$resp" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d[0]['id'] if d else '')"
}

SRC_CLIENT_UUID="$(client_uuid "$SRC_BASE" "$SRC_REALM" "$SRC_TOKEN" "$CLIENT_NAME")"
TGT_CLIENT_UUID="$(client_uuid "$TGT_BASE" "$TGT_REALM" "$TGT_TOKEN" "$CLIENT_NAME")"
[ -n "$SRC_CLIENT_UUID" ] || { echo "client '$CLIENT_NAME' não encontrado na origem" >&2; exit 1; }
[ -n "$TGT_CLIENT_UUID" ] || { echo "client '$CLIENT_NAME' não encontrado no destino" >&2; exit 1; }

ensure_group_path() { # base realm token cleanPath -> cria hierarquia faltante, imprime id final
  local base="$1" realm="$2" token="$3" path="$4"
  local parent_id="" accum=""
  IFS='/' read -ra segs <<< "$path"
  for seg in "${segs[@]}"; do
    [ -z "$seg" ] && continue
    accum="${accum:+$accum/}$seg"
    local id
    id="$(group_id_by_path "$base" "$realm" "$token" "$accum")" || exit 1
    if [ -n "$id" ]; then
      parent_id="$id"
    else
      local create_url
      if [ -z "$parent_id" ]; then
        create_url="$base/admin/realms/$realm/groups"
      else
        create_url="$base/admin/realms/$realm/groups/$parent_id/children"
      fi
      local hdrs status loc
      hdrs="$(mktemp)"
      status="$(kc_curl -o /dev/null -D "$hdrs" -w '%{http_code}' -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
        -d "{\"name\":\"$seg\"}" "$create_url")"
      loc="$(tr -d '\r' < "$hdrs" | grep -i '^location:' | awk '{print $2}')"
      rm -f "$hdrs"
      if [ -z "$loc" ]; then
        echo "erro: falha ao criar segmento de group '$seg' (path acumulado: '$accum') em '$create_url' — resposta HTTP $status sem header Location; abortando para evitar corromper a hierarquia de groups no destino" >&2
        exit 1
      fi
      parent_id="${loc##*/}"
    fi
  done
  echo "$parent_id"
}

group_role_names() { # base realm token groupId clientUuid -> nomes em ordem, um por linha
  local resp
  resp="$(api_request GET "$1/admin/realms/$2/groups/$4/role-mappings/clients/$5" -H "Authorization: Bearer $3")" || exit 1
  echo "$resp" | python3 -c "import sys,json; print(chr(10).join(r['name'] for r in json.load(sys.stdin)))" | sort -u
}

FALTOU_ROLE=0

do_group() {
  local path="$1"
  local clean="${path#/}"

  local src_group_id
  src_group_id="$(group_id_by_path "$SRC_BASE" "$SRC_REALM" "$SRC_TOKEN" "$clean")" || exit 1
  if [ -z "$src_group_id" ]; then
    echo "  [pular] '$path' não existe na origem"
    return
  fi

  local tgt_group_id
  tgt_group_id="$(ensure_group_path "$TGT_BASE" "$TGT_REALM" "$TGT_TOKEN" "$clean")"

  local src_names tgt_names missing
  src_names="$(group_role_names "$SRC_BASE" "$SRC_REALM" "$SRC_TOKEN" "$src_group_id" "$SRC_CLIENT_UUID")" || exit 1
  tgt_names="$(group_role_names "$TGT_BASE" "$TGT_REALM" "$TGT_TOKEN" "$tgt_group_id" "$TGT_CLIENT_UUID")" || exit 1
  missing="$(comm -23 <(echo "$src_names") <(echo "$tgt_names") 2>/dev/null | grep -v '^$' || true)"

  if [ -z "$missing" ]; then
    local n
    n="$(echo "$src_names" | grep -c . || true)"
    echo "  '$path': já em paridade ($n roles)"
  else
    local tgt_roles_full payload added absent
    tgt_roles_full="$(api_request GET "$TGT_BASE/admin/realms/$TGT_REALM/clients/$TGT_CLIENT_UUID/roles" -H "Authorization: Bearer $TGT_TOKEN")" || exit 1
    # JSON pelo stdin: argumento de processo tem limite de tamanho, e client com muitas roles passa dele
    payload="$(printf '%s' "$tgt_roles_full" | python3 -c "
import json, sys
names = set(sys.argv[1].split(chr(10)))
print(json.dumps([r for r in json.load(sys.stdin) if r['name'] in names]))
" "$missing")"
    added="$(printf '%s' "$payload" | python3 -c "import sys,json; print(chr(10).join(r['name'] for r in json.load(sys.stdin)))" | sort -u)"
    absent="$(comm -23 <(echo "$missing") <(echo "$added") | grep -v '^$' || true)"
    if [ -n "$added" ]; then
      api_request POST "$TGT_BASE/admin/realms/$TGT_REALM/groups/$tgt_group_id/role-mappings/clients/$TGT_CLIENT_UUID" \
        -H "Authorization: Bearer $TGT_TOKEN" -H "Content-Type: application/json" -d "$payload" >/dev/null || exit 1
      echo "  '$path': +$(echo "$added" | grep -c .) role(s) adicionada(s)"
    fi
    if [ -n "$absent" ]; then
      FALTOU_ROLE=1
      echo "  '$path': $(echo "$absent" | grep -c .) role(s) de fora, não existem no client '$CLIENT_NAME' do destino: $(echo "$absent" | paste -sd' ' -)" >&2
    fi
  fi

  if [ "$RECURSIVE" = "1" ]; then
    local children children_resp
    # max=-1: sem ele, o Keycloak devolve só os 10 primeiros subgrupos
    children_resp="$(api_request GET "$SRC_BASE/admin/realms/$SRC_REALM/groups/$src_group_id/children?max=-1" -H "Authorization: Bearer $SRC_TOKEN")" || exit 1
    children="$(echo "$children_resp" | python3 -c "import sys,json; print(chr(10).join(c['name'] for c in json.load(sys.stdin)))")"
    while IFS= read -r child; do
      [ -z "$child" ] && continue
      do_group "$path/$child"
    done <<< "$children"
  fi
}

echo "Espelhando group role-mappings do client '${CLIENT_NAME}': ${SRC_ALIAS} -> ${TGT_ALIAS}"
do_group "$GROUP_PATH"

if [ "$FALTOU_ROLE" = "1" ]; then
  echo "Crie as roles que faltam com 'kc mirror-client-roles $SRC_ALIAS $TGT_ALIAS $CLIENT_NAME' e rode este comando de novo." >&2
  exit 1
fi
