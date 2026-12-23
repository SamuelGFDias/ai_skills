#!/usr/bin/env bash
# Lista de forma simples as roles mapeadas (realm + client) de um group/subgroup, resolvido
# por PATH (não id) — alternativa mais legível a kc-group-detail.sh quando só se quer ver as
# roles (sem members nem subgrupos), sem precisar descobrir o groupId antes.
# Uso: kc-group-roles.sh <credAlias|realmAlias> <groupPath> [clientIdName]
#   groupPath ex: /MeuApp/Administrador
#   clientIdName (opcional): filtra a saída só pras roles desse client.
#   1º argumento: ver comentário em kc-list-clients.sh (aceita também um realmAlias — resolve
#   sozinho uma credencial de admin do master da mesma instância).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./lib-env.sh
source "$SCRIPT_DIR/lib-env.sh"

ARG1="${1:?uso: kc-group-roles.sh <credAlias|realmAlias> <groupPath> [clientIdName]}"
GROUP_PATH="${2:?informe o groupPath, ex: /MeuApp/Administrador}"
CLIENT_ID_NAME="${3:-}"

resolve_target_credential "$ARG1"

TOKEN="$("$SCRIPT_DIR/kc-token.sh" "$CRED_ALIAS")"

GROUP_ID="$(group_id_by_path "$KEYCLOAK_BASE_URL" "$TARGET_REALM" "$TOKEN" "${GROUP_PATH#/}")" || exit 1
if [ -z "$GROUP_ID" ]; then
  echo "ERRO: group '${GROUP_PATH}' não existe no realm ${TARGET_REALM}." >&2
  exit 1
fi

ROLE_MAPPINGS="$(api_request GET "${KEYCLOAK_BASE_URL}/admin/realms/${TARGET_REALM}/groups/${GROUP_ID}/role-mappings" \
  -H "Authorization: Bearer ${TOKEN}")" || exit 1

# JSON pelo stdin: argumento de processo tem limite de tamanho, e group com muitas roles passa dele
printf '%s' "$ROLE_MAPPINGS" | python3 -c "
import json, sys
mappings = json.load(sys.stdin)
group_path = sys.argv[1]
client_filter = sys.argv[2]

realm_roles = sorted(r.get('name') for r in mappings.get('realmMappings', []))
client_mappings = mappings.get('clientMappings', {}) or {}

if client_filter:
    client_data = client_mappings.get(client_filter)
    role_names = sorted(rr.get('name') for rr in (client_data.get('mappings', []) if client_data else []))
    print(f\"Roles de '{client_filter}' no group '{group_path}':\")
    if role_names:
        for name in role_names:
            print(f'  - {name}')
    else:
        print('  (nenhuma)')
else:
    print(f'Group: {group_path}')
    print()
    print('Realm roles:')
    if realm_roles:
        for name in realm_roles:
            print(f'  - {name}')
    else:
        print('  (nenhuma)')
    print()
    if client_mappings:
        print('Client roles:')
        for client_name in sorted(client_mappings.keys()):
            role_names = sorted(rr.get('name') for rr in client_mappings[client_name].get('mappings', []))
            print(f'  {client_name}:')
            for name in role_names:
                print(f'    - {name}')
    else:
        print('Client roles: (nenhuma)')
" "$GROUP_PATH" "$CLIENT_ID_NAME"
