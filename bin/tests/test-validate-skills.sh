#!/usr/bin/env bash
# test-validate-skills.sh — o validador e os hooks barram segredo, valor de máquina e link de sessão, deixam passar
# exemplo e não imprimem o valor.
# Uso: bash bin/tests/test-validate-skills.sh
# Roda num repositório temporário. Nas linhas de teste, {F} vira um nome, {V} vira um valor falso e {} some, só na hora:
# escritos por extenso, o validador barraria este arquivo.
set -euo pipefail

BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FALHAS=0 N=0 REPO=""

novo_repo() {
  N=$((N + 1)); REPO="$TMP/$N"
  mkdir -p "$REPO/bin" "$REPO/alfa"
  cp "$BIN/validate-skills.sh" "$BIN/sync-skills.sh" "$REPO/bin/"   # o --full roda o sync em simulação
  printf -- '---\nname: alfa\ndescription: exemplo\n---\n\n**Tipo:** internal\n' > "$REPO/alfa/SKILL.md"
  echo 'alfa/rascunho-ignorado.md' > "$REPO/.gitignore"
  git -C "$REPO" init -q
  git -C "$REPO" add -A
  git -C "$REPO" -c user.name=t -c user.email=t@example.com -c core.hooksPath=/dev/null commit -qm base
}

monta() { # <texto com {F} e {V}>
  local t="${1//\{F\}/fulano}"
  t="${t//\{V\}/valorfalso1}"
  printf '%s\n' "${t//\{\}/}"
}

valida() { # <código esperado> <descrição> [argumentos do validador, padrão --staged]
  local esperado="$1" nome="$2" rc=0; shift 2
  [ $# -gt 0 ] || set -- --staged
  bash "$REPO/bin/validate-skills.sh" "$@" > "$TMP/log" 2>&1 || rc=$?
  if [ "$rc" -ne "$esperado" ]; then
    echo "FALHA esperava exit $esperado, veio $rc: $nome"; FALHAS=$((FALHAS + 1))
  elif grep -qE 'valorfalso1|fulano' "$TMP/log"; then
    echo "FALHA imprimiu o valor: $nome"; FALHAS=$((FALHAS + 1))
  else
    echo "ok    $nome"
  fi
}

# --- conteúdo: uma linha por caso, num .md da raiz
novo_repo
while IFS='|' read -r esperado linha; do
  [ -n "$esperado" ] || continue
  monta "$linha" > "$REPO/nota.md"
  git -C "$REPO" add nota.md
  if [ "$esperado" = barra ]; then valida 1 "barra $linha"; else valida 0 "passa $linha"; fi
done <<'EOF_CASOS'
barra|/home/{F}/x
barra|docker run -v /home/{F}:/data
barra|file:///home/{F}/x
barra|/Users/{F}/x
barra|/c/Users/{F}/x
barra|/mnt/c/Users/{F}/x
barra|C:\Users\{F}\x
barra|c:/users/{F}/x
barra|"C:\\Users\\{F}"
barra|\\wsl.localhost\Ubuntu\home\{F}
barra|/tmp/claude-1/-home-{F}-repos-x
barra|projects/C--Users-{F}-x
barra|/home/user /home/{F}
barra|op://{F}/Item/campo
barra|maquina.{F}.ts.net
barra|password: "{V}"
barra|{"client_secret": "{V}"}
barra|senha = '{V}'
barra|API_KEY={V}
barra|token: "<token>" password: "{V}"
barra|senha: {V}
barra|  - password: {V}   # nota
barra|DB_PASS={V}
barra|api-key: {V}
barra|Password={V};
barra|Authorization: Bearer {V}{V}
barra|postgres://{F}:{V}@banco.exemplo.com/x
barra|-----BEGIN RSA PRIV{}ATE KEY-----
passa|/home/user/x e /home/me/y
passa|/home/<usuario>/x
passa|src/app/home/home.component.ts
passa|https://exemplo.com/home/index.html
passa|GET /api/home/resumo
passa|${BASE}/home/index
passa|C:\Users\<usuario>\x
passa|op://<cofre>/<item>/<campo>
passa|<maquina>.<tailnet>.ts.net
passa|client_secret: "op://<cofre>/<item>/<campo>"
passa|token: "Bearer <token>"
passa|PASSWORD="$SENHA_DO_COFRE"
passa|PASSWORD="${SENHA_DO_COFRE}"
passa|password: "${{ secrets.SENHA }}"
passa|PASSWORD="%SENHA%"
passa|password: "********"
passa|TOKEN="$(vault-read "$REF")"
passa|"token": "--cor-primaria"
passa|senha: é obrigatória e vem do cofre
passa|token: op://<cofre>/<item>/<campo>
passa|token: ${{ secrets.TOKEN }}
passa|password: xxxxxxxxxx
passa|Enviar(cancellationToken: cancellationToken);
passa|bypass: configurado
passa|Authorization: Bearer <token>
passa|Authorization: Bearer $TOKEN_DE_ACESSO
passa|Authorization: Bearer {V}{V}...
passa|chave_privada = "-----BEGIN PRIV{}ATE KEY-----\n..."
passa|postgres://usuario:senha@banco.exemplo.com/x
passa|postgres://<usuario>:<senha>@banco.exemplo.com/x
passa|git@github.com:dono/repo.git
passa|http://localhost:4200/@angular
EOF_CASOS

# --- o que chega (ou não) ao validador
PESSOAL="$(monta '/home/{F}/x')"

novo_repo
valida 0 "nada staged"
valida 1 "skill que não existe" nao-existe
valida 0 "repositório inteiro" --full alfa

echo "$PESSOAL" > "$REPO/notação.md"; git -C "$REPO" add -A
valida 1 "arquivo com acento no nome"

novo_repo
echo "$PESSOAL" > "$REPO/alfa/novo.md"; git -C "$REPO" add -A; echo limpo > "$REPO/alfa/novo.md"
valida 1 "corrigido no disco e não no índice"
git -C "$REPO" add -A
valida 0 "corrigido também no índice"

novo_repo
echo "$PESSOAL" > "$REPO/alfa/rascunho-ignorado.md"
echo limpo > "$REPO/alfa/novo.md"; git -C "$REPO" add -A
echo "$PESSOAL" > "$REPO/alfa/fora-do-commit.md"
valida 0 "arquivo ignorado ou fora do commit não trava"
valida 1 "sem --staged, o arquivo novo do disco conta" alfa
[ "$(grep -o 'alfa/fora-do-commit.md:1' "$TMP/log" | wc -l)" -eq 1 ] || { echo "FALHA o mesmo achado saiu repetido"; FALHAS=$((FALHAS + 1)); }

novo_repo
echo "$PESSOAL" > "$REPO/alfa/rascunho-ignorado.md"; git -C "$REPO" add -f alfa/rascunho-ignorado.md
git -C "$REPO" -c user.name=t -c user.email=t@example.com -c core.hooksPath=/dev/null commit -qm versionado
valida 1 "arquivo no .gitignore, mas versionado, conta" alfa

novo_repo
ln -s "$PESSOAL" "$REPO/alfa/atalho"; git -C "$REPO" add -A
valida 1 "link para pasta pessoal, dentro da skill"
novo_repo
ln -s "$PESSOAL" "$REPO/projeto"
valida 0 "link na raiz, fora do git" --full alfa
git -C "$REPO" add -A
valida 1 "link na raiz, no commit"

novo_repo
mkdir "$REPO/docs"; echo "$PESSOAL" > "$REPO/docs/x.md"; git -C "$REPO" add -A
valida 1 "pasta sem SKILL.md"

novo_repo
printf '\377\376n\0o\0t\0a\0' > "$REPO/nota.md"; git -C "$REPO" add -A
valida 1 ".md em UTF-16"
mv "$REPO/nota.md" "$REPO/nota.reg"; git -C "$REPO" add -A
valida 1 "outro texto em UTF-16"
printf '\211PNG\0\0' > "$REPO/nota.reg"; mv "$REPO/nota.reg" "$REPO/nota.png"; git -C "$REPO" add -A
valida 0 "imagem"

novo_repo
for tipo in yaml env json txt; do monta 'token="{V}"' > "$REPO/alfa/x.$tipo"; git -C "$REPO" add -A
  valida 1 "segredo em .$tipo"; done

novo_repo
mkdir "$REPO/alfa/scripts"
monta 'token="{V}"' > "$REPO/alfa/scripts/x.sh"; git -C "$REPO" add -A
valida 0 "segredo em código só avisa"
grep -q 'AVISO.*alfa/scripts/x.sh:1' "$TMP/log" || { echo "FALHA o aviso não diz onde"; FALHAS=$((FALHAS + 1)); }
monta 'login( "{V}" ' > "$REPO/alfa/scripts/x.sh"; git -C "$REPO" add -A
valida 1 "erro de sintaxe não mostra a linha"

novo_repo
valida 0 "--full sem nome, com o repo limpo" --full
echo "$PESSOAL" > "$REPO/alfa/nota.md"; git -C "$REPO" add -A
git -C "$REPO" -c user.name=t -c user.email=t@example.com -c core.hooksPath=/dev/null commit -qm publicado
valida 1 "--full sem nome vê o que já foi commitado" --full

# --- commit com os hooks ativos
commita() { # <código esperado> <mensagem>
  local rc=0
  git -C "$REPO" -c user.name=t -c user.email=t@example.com -c core.hooksPath=.githooks commit -m "$2" > "$TMP/log" 2>&1 || rc=$?
  if [ "$rc" -eq "$1" ]; then echo "ok    commit: $2"; else echo "FALHA esperava exit $1, veio $rc no commit: $2"; FALHAS=$((FALHAS + 1)); fi
}
novo_repo
cp -R "$BIN/../.githooks" "$REPO/"
echo "$PESSOAL" > "$REPO/alfa/nota.md"; git -C "$REPO" add -A
commita 1 "docs: pasta pessoal no que está staged"
echo limpo > "$REPO/alfa/nota.md"; git -C "$REPO" add -A
commita 1 "docs: veja https://claude.ai/code/session_exemplo"
commita 1 "docs: nota

Co-Authored-By: alguém <x@example.com>"
commita 0 "docs: nota"

[ "$FALHAS" -eq 0 ] || { echo "$FALHAS falha(s)"; exit 1; }
echo "tudo certo"
