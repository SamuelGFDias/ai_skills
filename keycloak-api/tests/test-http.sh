#!/usr/bin/env bash
# Testa as chamadas HTTP da skill com um curl falso no PATH: segredo e token fora do argv, caractere especial
# escapado no stdin, corpo grande inteiro, 403 na busca do group sem virar "não existe", e espelhamento que não
# perde subgrupo, não conta role que não gravou e não inventa role.
# Nenhum Keycloak real é tocado.
set -uo pipefail
SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export TMP HOME="$TMP/home" PATH="$TMP/bin:$PATH"

# curl falso: anota o argv, o stdin (config do -K -) e o descritor 3, e responde pelo endereço. O realm "teste" é a
# origem e o "destino", o destino. Lista paginada vem cortada como no Keycloak: 10 subgrupos sem o max=-1.
mkdir -p "$TMP/bin"
cat > "$TMP/bin/curl" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$TMP/argv"
entrada="$(cat)"
printf '%s\n' "$entrada" >> "$TMP/stdin"
[[ " $* " == *" @/dev/fd/3 "* ]] && cat <&3 > "$TMP/corpo"
[[ " $* " == *" -X POST "* && "$*" == *"/admin/realms/"* ]] && { printf '%s\n' "$*"; grep '^data-raw' <<< "$entrada"; } >> "$TMP/gravou"
lista() { # <quantos> <modelo com {}> -> [modelo1,modelo2,...]
  local i r=""
  for ((i = 1; i <= $1; i++)); do r+=",${2//\{\}/$i}"; done
  printf '[%s]' "${r#,}"
}
status=200 corpo='[]'
case "$*" in
  */openid-connect/token*) corpo='{"access_token":"<token-de-teste>"}' ;;
  */group-by-path/*) url="${!#}" id="${url##*/group-by-path/}"
    status="${STATUS_DO_GROUP:-404}" corpo="{\"error\":\"recusado\",\"id\":\"${id//\//-}\"}" ;;
  *clientId=*) corpo='[{"id":"id-do-client"}]' ;;
  *" -X POST "*) status=201 corpo='' ;;
  */groups/App/children*max=-1*) corpo="$(lista 12 '{"name":"Sub{}"}')" ;;
  */groups/App/children*) corpo="$(lista 10 '{"name":"Sub{}"}')" ;;
  */groups/App/members*max=101*) corpo="$(lista 101 '{"username":"pessoa{}"}')" ;;
  */groups/App/members*) corpo="$(lista 100 '{"username":"pessoa{}"}')" ;;
  */teste/groups/App/role-mappings/clients/*) corpo="$(cat "$TMP/roles-do-group")" ;;
  */groups/App/role-mappings*) corpo='{}' ;;
  */realms/teste/clients/*/roles*) corpo="$(cat "$TMP/roles-da-origem")" ;;
  */realms/destino/clients/*/roles*) corpo="$(cat "$TMP/roles-do-destino")" ;;
esac
printf '%s\n%s' "$corpo" "$status"
FAKE
chmod +x "$TMP/bin/curl"

SEGREDO='falso&a+b=c%41"d\e ção'          # como está no cadastro
ESCAPADO='falso&a+b=c%41\"d\\e ção'        # como o curl precisa receber na config
CADASTRO="$HOME/.claude/secrets/keycloak"
mkdir -p "$CADASTRO"/{realms,clients,users}
printf 'KEYCLOAK_BASE_URL=https://sso.example.com\nKEYCLOAK_REALM=teste\n' > "$CADASTRO/realms/r.env"
printf 'KEYCLOAK_REALM_ALIAS=r\nKEYCLOAK_CLIENT_ID=app\nKEYCLOAK_CLIENT_SECRET=%s\n' "$SEGREDO" > "$CADASTRO/clients/c.env"
printf 'KEYCLOAK_REALM_ALIAS=r\nKEYCLOAK_CLIENT_ID=admin-cli\nKEYCLOAK_USERNAME=u\nKEYCLOAK_PASSWORD=%s\n' "$SEGREDO" > "$CADASTRO/users/u.env"
printf 'KEYCLOAK_BASE_URL=https://sso.example.com\nKEYCLOAK_REALM=destino\n' > "$CADASTRO/realms/d.env"
printf 'KEYCLOAK_REALM_ALIAS=d\nKEYCLOAK_CLIENT_ID=app\nKEYCLOAK_CLIENT_SECRET=%s\n' "$SEGREDO" > "$CADASTRO/clients/d.env"

FALHAS=0
ok() { echo "OK:   $1"; }
ko() { echo "FALHA: $1"; FALHAS=$((FALHAS + 1)); }
kc() { bash "$SCRIPTS/kc.sh" "$@" > "$TMP/out" 2> "$TMP/err"; RC=$?; }

# 1) segredo do client e senha do usuário chegam pelo stdin, escapados
for caso in c:client_secret u:password; do
  rm -f "$TMP/stdin"
  kc token "${caso%%:*}"
  [[ $RC -eq 0 && "$(<"$TMP/out")" == "<token-de-teste>" ]] && ok "token (${caso#*:})" || ko "token (${caso#*:}): rc=$RC, $(<"$TMP/err")"
  grep -qxF "data-urlencode = \"${caso#*:}=$ESCAPADO\"" "$TMP/stdin" && ok "${caso#*:} escapado no stdin" || ko "${caso#*:} escapado no stdin"
done

# 2) na busca do group, só o 404 quer dizer que ele não existe
for cmd in "group-roles c /App" "assign-group-roles c /App app Papel" "mirror-group-roles c u /App app"; do
  STATUS_DO_GROUP=404 kc $cmd
  grep -q 'não existe' "$TMP/out" "$TMP/err" && ok "${cmd%% *}: 404 é group que não existe" || ko "${cmd%% *}: 404 é group que não existe"
  STATUS_DO_GROUP=403 kc $cmd
  [[ $RC -ne 0 ]] && grep -q 'Erro HTTP 403' "$TMP/err" && ! grep -q 'não existe' "$TMP/out" "$TMP/err" \
    && ok "${cmd%% *}: 403 mostra o erro e falha" || ko "${cmd%% *}: 403 mostra o erro e falha (rc=$RC)"
done

# 3) corpo grande não passa pela config do curl, que tem limite de tamanho por linha em algumas versões
GRANDE="$(printf 'x%.0s' {1..200000})"
( source "$SCRIPTS/lib-env.sh"; kc_curl -X POST https://sso.example.com/x -d "$GRANDE" ) > /dev/null
[[ "$(<"$TMP/corpo")" == "$GRANDE" ]] && ok "corpo grande chega inteiro" || ko "corpo grande chega inteiro"

# 4) espelhamento. O client de destino tem mais de 128 KB de roles: não cabem num argumento de processo
export STATUS_DO_GROUP=200
MUITAS="$(printf '{"name":"Papel","description":"%s"}' "$GRANDE")"
conta() { grep -c "$1" "$TMP/gravou" 2>/dev/null || true; }

echo '[{"name":"Papel"},{"name":"Sumida"}]' > "$TMP/roles-do-group"
echo "[$MUITAS]" > "$TMP/roles-do-destino"
rm -f "$TMP/gravou"; kc mirror-group-roles c d /App app
grep -q '+1 role' "$TMP/out" && [[ "$(conta '"Papel')" -eq 0 && "$(conta 'role-mappings')" -eq 1 && "$(<"$TMP/corpo")" == *Papel* && "$(<"$TMP/corpo")" != *Sumida* ]] \
  && ok "mirror-group-roles: conta e grava só a role que existe no destino" || ko "mirror-group-roles: conta e grava só a role que existe no destino (rc=$RC, $(<"$TMP/out"), $(cut -c1-200 "$TMP/err"))"
[[ $RC -ne 0 ]] && grep -q 'Sumida' "$TMP/err" && ok "mirror-group-roles: role que falta no destino é dita, e o comando falha" || ko "mirror-group-roles: role que falta no destino é dita, e o comando falha (rc=$RC)"

echo '[{"name":"Sumida"}]' > "$TMP/roles-do-group"
rm -f "$TMP/gravou"; kc mirror-group-roles c d /App app
[[ $RC -ne 0 && "$(conta .)" -eq 0 ]] && ok "mirror-group-roles: sem role para mapear, não grava nada" || ko "mirror-group-roles: sem role para mapear, não grava nada (rc=$RC)"

echo '[]' > "$TMP/roles-do-group"
kc mirror-group-roles c d /App app --recursive
[[ $RC -eq 0 && "$(grep -c "Sub" "$TMP/out")" -eq 12 ]] && ok "mirror-group-roles --recursive: todos os 12 subgrupos" || ko "mirror-group-roles --recursive: todos os 12 subgrupos (rc=$RC, vieram $(grep -c Sub "$TMP/out"))"

printf '[%s,{"name":"Nova","description":"linha 1\\nlinha 2\\tfim"}]' "$MUITAS" > "$TMP/roles-da-origem"
rm -f "$TMP/gravou"; kc mirror-client-roles c d app
[[ $RC -eq 0 && "$(conta 'POST')" -eq 1 && "$(conta 'Nova')" -eq 1 ]] && grep -qF 'linha 1\\nlinha 2\\tfim' "$TMP/gravou" \
  && ok "mirror-client-roles: descrição de várias linhas não vira outra role" || ko "mirror-client-roles: descrição de várias linhas não vira outra role (rc=$RC, $(conta POST) gravações, $(cut -c1-200 "$TMP/err"))"

rm -f "$TMP/gravou"; kc assign-group-roles d /App app Papel
[[ $RC -eq 0 && "$(conta 'role-mappings')" -eq 1 ]] && ok "assign-group-roles: client com muitas roles" || ko "assign-group-roles: client com muitas roles (rc=$RC, $(cut -c1-200 "$TMP/err"))"

kc group-detail c App
[[ $RC -eq 0 && "$(grep -c '"name": "Sub' "$TMP/out")" -eq 12 ]] && ok "group-detail: todos os 12 subgrupos" || ko "group-detail: todos os 12 subgrupos (rc=$RC)"
[[ "$(grep -c '"username"' "$TMP/out")" -eq 100 ]] && grep -q '100' "$TMP/err" && ok "group-detail: avisa que há mais de 100 membros" || ko "group-detail: avisa que há mais de 100 membros"

# 5) nada secreto no argv, em nenhuma das chamadas acima
[[ -s "$TMP/argv" ]] && ! grep -qF -e "$SEGREDO" -e '<token-de-teste>' -e Bearer "$TMP/argv" && ok "segredo e token fora do argv do curl" || ko "segredo e token fora do argv do curl"

echo
[[ $FALHAS -eq 0 ]] && echo "Todos os testes passaram." || { echo "$FALHAS falha(s)."; exit 1; }
