#!/usr/bin/env bash
# validate-skills.sh — valida as skills deste repo antes de commit (só bash; sem par .ps1).
#
# Uso:
#   bin/validate-skills.sh [--staged|--full] [skill...]
#
# Alvos:
#   skill...      -> só essas skills (nome do diretório; inexistente = ERRO)
#   --staged      -> skills com mudança staged (git diff --cached)
#   sem argumento -> skills alteradas ou não rastreadas (git diff HEAD + untracked)
#   --full        -> o repo inteiro: todas as skills (ou só as citadas), tudo que fica fora de skill,
#                    `bin/sync-skills.sh all --dry-run` (somente leitura) e, se arquiteto é alvo,
#                    `arquiteto/bin/build-agents.py --check`
#   Fora de skill (providers/, bin/, backend-wiki-skills/ e os arquivos da raiz), --staged e a execução
#   sem argumento checam o que mudou. Ali só vale a parte "em qualquer arquivo", abaixo.
#
# Checagens em qualquer arquivo (o repo é público). Com --staged leem o que vai no commit, e não o disco;
# sem ele, o disco, fora o que o .gitignore exclui:
#   ERRO  segredo em texto claro (o valor nunca é impresso): campo de senha, token ou chave com valor, "Bearer"
#         com valor, senha em URL e chave privada; valor de uma máquina: pasta pessoal (/home/<alguém>,
#         /Users/<alguém>, C:\Users\<alguém>), op:// real e nome de tailnet, no texto ou no alvo de um link;
#         arquivo que a busca não lê (UTF-16 ou binário que não é imagem nem fonte)
#   AVISO padrão de segredo em código (pode ser falso positivo)
#
# Checagens por skill:
#   ERRO  dir sem SKILL.md; frontmatter sem name (igual ao nome do dir, kebab-case) ou com
#         description vazia/em mais de uma linha; falta **Tipo:** no corpo; ~/.claude/skills citado
#         no SKILL.md; python3 -I -m py_compile em scripts/*.py; bash -n em scripts/*.sh e bin/*.sh;
#         skill nova (não existe no HEAD) sem menção "<nome>/" no README.md
#   AVISO dotfile do zsh; sem symlink ~/.claude/skills/<nome> apontando para a skill; comando de cofre
#         pessoal (op read, pass show, pb find...) fora de vault-factory
#
# Saída: uma linha por checagem (OK / ERRO / AVISO), resumo final.
# Exit: 0 sem erros (avisos não falham); 1 com algum ERRO; 2 uso inválido ou pasta sem git.
# Efeitos: não altera arquivos rastreados. Só remove scripts/__pycache__ que o py_compile gera.
set -euo pipefail
shopt -s nullglob
export LC_ALL=C   # byte a byte: acento em Latin-1 não esconde segredo, e as mensagens do bash vêm em inglês

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Campo de segredo. VS_CHAVE_RE inclui a aspa que o JSON põe depois do nome. Sem \s, para portabilidade.
VS_CAMPO_RE='(password|passwd|passphrase|senha|secret|token|(api|access|account|private)[_-]?key|(^|[^A-Za-z])(pass|pwd|pat))'
VS_CHAVE_RE="$VS_CAMPO_RE"'["'\'']?[[:space:]]*[:=][[:space:]]*'
# Segredo escrito no texto: campo = "valor" com 6 caracteres ou mais; com 8 ou mais, CAMPO=valor de .env e campo: valor
# de YAML até o fim da linha; "Bearer" com 16 ou mais; usuário e senha em URL; chave privada com o conteúdo.
VS_SECRET_RE="$VS_CHAVE_RE"'["'\''][^"'\'']{6,}'
VS_SECRET_RE="$VS_SECRET_RE|$VS_CAMPO_RE"'=[A-Za-z0-9+/_.-]{8,}'
VS_SECRET_RE="$VS_SECRET_RE|$VS_CAMPO_RE"':[[:space:]]+[^]["'\''`<>$%#{}|&*(\[:space:]][^[:space:]]{6,}[^[:space:],;)][[:space:]]*(#.*)?$'
VS_SECRET_RE="$VS_SECRET_RE"'|bearer[[:space:]]+[A-Za-z0-9_~+/=-][A-Za-z0-9._~+/=-]{15,}'
VS_SECRET_RE="$VS_SECRET_RE"'|://[^]["'\''`<>(){}|$/@:[:space:]]+:[^]["'\''`<>(){}|$/@[:space:]]+@'
VS_SECRET_RE="$VS_SECRET_RE"'|BEGIN [A-Z ]*PRIVATE KEY( BLOCK)?-----([[:space:]]*$|\\n[A-Za-z0-9+/=]{20})'
# Não é segredo, e sai da linha antes de testar VS_SECRET_RE: marcador <...>, com ou sem esquema (op://); entre aspas,
# marcador, $VAR, ${VAR}, $(comando), %VAR% ou --nome (token de design), no começo ou depois de "Bearer ", "Basic " ou
# esquema; só asteriscos, pontos ou x; valor cortado com reticências; usuario:senha@ de exemplo.
VS_PLACEHOLDER_RE="$VS_CHAVE_RE"'(["'\'']((bearer|basic) |[a-z]+:(//)?)?(<[^<>"'\'']*>|[$][({A-Za-z_]|%[A-Za-z_]+%|--[a-z])[^"'\'']*["'\'']?|["'\''][*.x]+["'\'']|[*.x]+([[:space:]]|$)|([a-z]+:(//)?)?<[^<>[:space:]"'\'']*>)'
VS_PLACEHOLDER_RE="$VS_PLACEHOLDER_RE|$VS_CHAVE_RE"'(["'\''][^"'\'']*[.][.][.][^"'\'']*["'\'']|[^[:space:]"'\'']*[.][.][.]([[:space:]]|$))'
VS_PLACEHOLDER_RE="$VS_PLACEHOLDER_RE"'|bearer[[:space:]]+[A-Za-z0-9._~+/=-]*[.][.][.]|://(usuario|user|username):(senha|password|pass)@'
# Código: o padrão de segredo pode ser só nome de variável. Nos outros arquivos ele é ERRO.
VS_CODIGO_RE='[.](sh|bash|ps1|py|js|mjs|cjs|ts|cs|qml|html)$'
# Binário que pode entrar. O resto que o git trata como binário é texto que a busca não lê.
VS_BINARIO_RE='[.](png|jpe?g|gif|webp|avif|ico|woff2?|ttf|otf)$'

# Valor de uma máquina (AGENTS.md, regra 8): pasta pessoal, op:// real e nome de tailnet. Marcador <...> não casa.
# Pasta pessoal: /home/ e /Users/ em começo de caminho (também /c/Users/ e /mnt/c/Users/; no meio de uma URL ou de um
# caminho é rota), \home\ do WSL, C:\Users\ e a pasta que o Claude dá a cada projeto (-home-alguem-...).
VS_CASA_RE='((^|[^A-Za-z0-9_.~/})-]|//)(/mnt)?(/[A-Za-z])?/(home|Users)/|\\home\\+|(/-(home|Users)|[A-Za-z]--Users)-|[A-Za-z]:[\\/]+[Uu]sers[\\/]+)'
VS_MAQUINA_RE="$VS_CASA_RE"'[A-Za-z0-9_]|op://[A-Za-z0-9_-]|[A-Za-z0-9-]+\.ts\.net'
# Nomes de exemplo, removidos da linha antes de testar VS_MAQUINA_RE. Exemplo novo entra aqui.
VS_CASA_EXEMPLO_RE="$VS_CASA_RE"'(usuario|user|me|x|data)([^A-Za-z0-9._-]|$)'
VS_OP_EXEMPLO_RE='op://(cofre|c|Private/(exemplo|registry|x))([^A-Za-z0-9_.-]|$)'
# Pastas da raiz que não são skill.
VS_FORA_RE='^(bin|providers|docker|backend-wiki-skills|\.githooks|\.agents|\.git|\.github)$'

VS_MODE="default"
VS_FULL=0
VS_ERRORS=0
VS_WARNINGS=0
VS_NAMES=()
VS_TARGETS=()
VS_FORA=()

usage() {
  cat <<'EOF'
Uso: bin/validate-skills.sh [--staged|--full] [skill...]

  skill...      valida só essas skills
  --staged      valida as skills com mudança staged (usado pelo pre-commit)
  (sem args)    valida as skills alteradas ou não rastreadas
  --full        o repo inteiro (ou só as skills citadas e tudo que fica fora de skill), com
                sync-skills --dry-run e, se arquiteto é alvo, build-agents --check
EOF
  return 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --staged) VS_MODE="staged" ;;
    --full) VS_FULL=1 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "opção desconhecida: $1" >&2; usage >&2; exit 2 ;;
    *) VS_NAMES+=("${1%/}") ;;
  esac
  shift
done

vs_ok() { printf 'OK     %s\n' "$*"; return 0; }
vs_erro() { printf 'ERRO   %s\n' "$*"; VS_ERRORS=$((VS_ERRORS + 1)); return 0; }
vs_aviso() { printf 'AVISO  %s\n' "$*"; VS_WARNINGS=$((VS_WARNINGS + 1)); return 0; }

# git neste repo, com o caminho literal e sem escape de acento (escapado, ele não casa com pasta nenhuma).
vs_git() { git -C "$REPO_DIR" -c core.quotePath=false --literal-pathspecs "$@"; }

# vs_fm_value <SKILL.md> <chave> -> valor da chave no frontmatter (vazio se ausente).
vs_fm_value() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    infm && index($0, k ":") == 1 {
      v = substr($0, length(k) + 2)
      sub(/^[ \t]+/, "", v); sub(/[ \t\r]+$/, "", v)
      q = substr(v, 1, 1)
      if ((q == "\"" || q == "'\''") && substr(v, length(v), 1) == q) v = substr(v, 2, length(v) - 2)
      print v; exit
    }
  ' "$1"
  return 0
}

# vs_fm_multilinha <SKILL.md> <chave> -> "sim" se o valor é bloco (| ou >) ou continua em linhas indentadas.
vs_fm_multilinha() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    found && /^[[:space:]]/ { print "sim"; exit }
    found { exit }
    infm && index($0, k ":") == 1 {
      v = substr($0, length(k) + 2); sub(/^[ \t]+/, "", v)
      if (v ~ /^[|>]/) { print "sim"; exit }
      found = 1
    }
  ' "$1"
  return 0
}

# vs_skill_novo <skill> -> código 0 se a skill não existe no HEAD.
vs_skill_novo() {
  local no_head
  no_head="$(vs_git ls-tree --name-only HEAD -- "$1" 2>/dev/null || true)"
  if [ -z "$no_head" ]; then
    return 0
  fi
  return 1
}

# vs_alterados -> imprime os caminhos alterados: só os staged com --staged; senão, também os não rastreados.
vs_alterados() {
  if [ "$VS_MODE" = "staged" ]; then
    vs_git diff --cached --name-only --diff-filter=d
  else
    vs_git diff --name-only HEAD 2>/dev/null || true
    vs_git ls-files --others --exclude-standard
  fi
  return 0
}

# vs_alvos -> imprime, uma por linha, os nomes de diretório candidatos (sem validar existência).
vs_alvos() {
  local c
  if [ ${#VS_NAMES[@]} -gt 0 ]; then
    for c in "${VS_NAMES[@]}"; do printf '%s\n' "$c"; done
    return 0
  fi
  if [ "$VS_FULL" -eq 1 ]; then
    vs_git ls-files --cached --others --exclude-standard
  else
    vs_alterados
  fi | VS_RE="$VS_FORA_RE" awk -F/ 'NF > 1 && $1 !~ ENVIRON["VS_RE"] { print $1 }' | sort -u
  return 0
}

# vs_alvos_fora -> imprime o que não é skill: pasta de VS_FORA_RE ou arquivo da raiz. Tudo com --full; com nome
# de skill e sem --full, nada; senão, só o que mudou.
vs_alvos_fora() {
  if [ "$VS_FULL" -eq 1 ]; then
    vs_git ls-files --cached --others --exclude-standard
  elif [ ${#VS_NAMES[@]} -eq 0 ]; then
    vs_alterados
  fi | VS_RE="$VS_FORA_RE" awk -F/ 'NF == 1 || $1 ~ ENVIRON["VS_RE"] { print $1 }' | sort -u
  return 0
}

# vs_grep_exceto <regex> <regex-de-exemplo> <i ou vazio> <caminho> -> linhas (arquivo:linha:texto) que casam com <regex>
# mesmo depois de trocar cada exemplo por um espaço (um por vez: o vizinho pode ser um valor real). Link entra como uma
# linha com o alvo, que é o que o git publica. A saída tem o conteúdo: quem chama só pode mostrar arquivo:linha.
# No disco são duas buscas: em git antigo (2.25), --untracked pula o arquivo versionado que o .gitignore exclui.
vs_grep_exceto() {
  local re="$1" exemplo="$2" i="$3" caminho="$4" onde="--untracked --no-untracked" maiuscula="" busca linha sha arq
  if [ "$VS_MODE" = staged ]; then onde=--cached; fi
  if [ -n "$i" ]; then maiuscula=I; fi
  {
    for busca in $onde; do
      vs_git grep --no-color --no-column $busca -nHIE$i -e "$re" -- "$caminho" || true
    done
    vs_git ls-files -s -- "$caminho" | sed -nE 's/^120000 ([0-9a-f]+) [0-9]/\1/p' | while IFS=$'\t' read -r sha arq; do
      printf '%s:1:%s\n' "$arq" "$(vs_git cat-file blob "$sha")"
    done
  } | awk '!visto[$0]++' | while IFS= read -r linha; do
        if printf '%s\n' "$linha" | sed -E -e ':a' -e "s#$exemplo# #$maiuscula" -e 'ta' | grep -qE$i -e "$re"; then
          printf '%s\n' "$linha"
        fi
      done
  return 0
}

# vs_ilegivel <caminho> -> arquivo que o git trata como binário e a busca pula, fora VS_BINARIO_RE. É o caso do UTF-16,
# que o ">" do Windows PowerShell 5 grava.
vs_ilegivel() {
  local onde="--cached --others --exclude-standard" campo="w/-text"
  if [ "$VS_MODE" = staged ]; then onde=--cached campo="i/-text"; fi
  vs_git ls-files --eol $onde -- "$1" \
    | VS_RE="$VS_BINARIO_RE" awk -F'\t' -v campo="$campo" 'index($1, campo) && tolower($2) !~ ENVIRON["VS_RE"] { print $2 }'
  return 0
}

# vs_onde <sim|nao> -> dos resultados na entrada (arquivo:linha:texto), os que estão (sim) ou não (nao) em código, como
# "arquivo:linha arquivo:linha"
vs_onde() {
  VS_RE="$VS_CODIGO_RE" awk -v quero="$1" 'match($0, /:[0-9]+:/) {
    if ((tolower(substr($0, 1, RSTART - 1)) ~ ENVIRON["VS_RE"]) == (quero == "sim")) print substr($0, 1, RSTART + RLENGTH - 2)
  }' | paste -sd' ' -
  return 0
}

# vs_check_publico <nome> -> segredo e valor de máquina, na skill, pasta ou arquivo da raiz <nome>.
vs_check_publico() {
  local alvo="$1" hits texto codigo
  hits="$(vs_grep_exceto "$VS_SECRET_RE" "$VS_PLACEHOLDER_RE" i "$alvo")"
  texto="$(printf '%s\n' "$hits" | vs_onde nao)"
  codigo="$(printf '%s\n' "$hits" | vs_onde sim)"
  if [ -n "$texto" ]; then
    vs_erro "$alvo: possível segredo em texto claro em $texto (valor não exibido; em exemplo, use marcador <...>)"
  fi
  if [ -n "$codigo" ]; then
    vs_aviso "$alvo: padrão de segredo em código em $codigo (revisar; pode ser falso positivo; valor não exibido)"
  fi
  if [ -z "$hits" ]; then
    vs_ok "$alvo: sem segredo em texto claro"
  fi

  hits="$(vs_ilegivel "$alvo")"
  if [ -n "$hits" ]; then
    vs_erro "$alvo: arquivo que esta busca não lê (UTF-16 ou binário); se for texto, grave em UTF-8: $(printf '%s\n' "$hits" | paste -sd' ' -)"
  fi

  hits="$(vs_grep_exceto "$VS_MAQUINA_RE" "$VS_CASA_EXEMPLO_RE|$VS_OP_EXEMPLO_RE" "" "$alvo")"
  if [ -n "$hits" ]; then
    vs_erro "$alvo: valor de uma máquina (pasta pessoal, op:// real ou tailnet) em $(printf '%s\n' "$hits" | cut -d: -f1,2 | paste -sd' ' -) (o repo é público: use marcador <...> e deixe o valor em configuração local; AGENTS.md regra 8)"
  else
    vs_ok "$alvo: sem valor de máquina (pasta pessoal, op://, tailnet)"
  fi
  return 0
}

# vs_estado_link <skill> -> imprime ok | ausente | outro:<destino> | real
vs_estado_link() {
  local link="$HOME/.claude/skills/$1" alvo_real link_real
  alvo_real="$(cd -P "$REPO_DIR/$1" && pwd)"
  if [ -L "$link" ]; then
    link_real="$(cd -P "$link" 2>/dev/null && pwd || true)"
    if [ "$link_real" = "$alvo_real" ]; then
      echo "ok"
    else
      echo "outro:$(readlink "$link")"
    fi
  elif [ -e "$link" ]; then
    echo "real"
  else
    echo "ausente"
  fi
  return 0
}

vs_check_skill() {
  local skill="$1"
  local dir="$REPO_DIR/$skill"
  local md="$dir/SKILL.md"
  local name desc multi hits out f py_err sh_err pyfiles shfiles

  name="$(vs_fm_value "$md" name)"
  desc="$(vs_fm_value "$md" description)"
  multi="$(vs_fm_multilinha "$md" description)"

  if [ -z "$name" ]; then
    vs_erro "$skill: frontmatter sem 'name' (ou sem frontmatter)"
  elif [ "$name" != "$skill" ]; then
    vs_erro "$skill: name '$name' difere do nome do diretório"
  elif ! [[ "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    vs_erro "$skill: name não é kebab-case"
  else
    vs_ok "$skill: name"
  fi

  if [ -n "$multi" ]; then
    vs_erro "$skill: description em mais de uma linha (use uma linha)"
  elif [ -z "$desc" ]; then
    vs_erro "$skill: description vazia ou ausente"
  else
    vs_ok "$skill: description"
  fi

  if grep -qF '**Tipo:**' "$md"; then
    vs_ok "$skill: **Tipo:** no corpo"
  else
    vs_erro "$skill: falta **Tipo:** no corpo"
  fi

  hits="$(grep -nF '~/.claude/skills' "$md" || true)"
  if [ -n "$hits" ]; then
    vs_erro "$skill: SKILL.md cita ~/.claude/skills (linha $(printf '%s\n' "$hits" | cut -d: -f1 | paste -sd' ' -)); use ~/.config/ai/skills"
  else
    vs_ok "$skill: não cita ~/.claude/skills"
  fi

  vs_check_publico "$skill"

  pyfiles=("$dir"/scripts/*.py)
  py_err=0
  if [ ${#pyfiles[@]} -eq 0 ]; then
    vs_ok "$skill: py_compile (sem scripts/*.py)"
  else
    for f in "${pyfiles[@]}"; do
      if ! out="$(python3 -I -m py_compile "$f" 2>&1)"; then
        vs_erro "$skill: py_compile falhou em ${f#"$REPO_DIR/"}: $(printf '%s\n' "$out" | tail -n 1)"
        py_err=1
      fi
    done
    rm -rf "$dir/scripts/__pycache__"
    if [ "$py_err" -eq 0 ]; then
      vs_ok "$skill: py_compile (${#pyfiles[@]} arquivo(s))"
    fi
  fi

  shfiles=("$dir"/scripts/*.sh "$dir"/bin/*.sh)
  sh_err=0
  if [ ${#shfiles[@]} -eq 0 ]; then
    vs_ok "$skill: bash -n (sem scripts/bin *.sh)"
  else
    for f in "${shfiles[@]}"; do
      if ! out="$(bash -n "$f" 2>&1)"; then
        # Só o número da linha: o bash repete o texto dela, que pode ter um segredo.
        vs_erro "$skill: bash -n falhou em ${f#"$REPO_DIR/"}:$(printf '%s\n' "$out" | sed -nE '1s/.*: line ([0-9]+):.*/\1/p')"
        sh_err=1
      fi
    done
    if [ "$sh_err" -eq 0 ]; then
      vs_ok "$skill: bash -n (${#shfiles[@]} arquivo(s))"
    fi
  fi

  if vs_skill_novo "$skill"; then
    if grep -qE "(^|[^A-Za-z0-9_-])${skill}/" "$REPO_DIR/README.md" 2>/dev/null; then
      vs_ok "$skill: skill nova mencionada no README.md"
    else
      vs_erro "$skill: skill nova sem menção '$skill/' no README.md"
    fi
  else
    vs_ok "$skill: README (não é skill nova)"
  fi

  # Arquivo pessoal do zsh: cada máquina tem o seu; a skill fala em "arquivo de ambiente do shell".
  hits="$(cd "$REPO_DIR" && grep -rnIE --exclude-dir=__pycache__ --exclude-dir=node_modules -e '\.zshrc\.d|\.zshenv' -- "$skill" || true)"
  if [ -n "$hits" ]; then
    vs_aviso "$skill: dotfile do usuário em $(printf '%s\n' "$hits" | cut -d: -f1,2 | paste -sd' ' -) (AGENTS.md regra 8)"
  else
    vs_ok "$skill: sem dotfile do usuário"
  fi

  # Comando de cofre pessoal fora de vault-factory/providers: skills
  # consumidoras leem segredo por referência via vault-read. Só arquivo:linha; o conteúdo nunca é impresso.
  case "$skill" in
    vault-factory)
      vs_ok "$skill: comando de cofre permitido nesta skill"
      ;;
    *)
      hits="$(cd "$REPO_DIR" && grep -rnIE --include='*.md' --include='*.sh' --include='*.py' --include='*.js' --exclude-dir=__pycache__ --exclude-dir=node_modules --exclude-dir=tests -e '\bop (read|item|signin|whoami|inject|run)\b' -e '\bop-sa\b' -e '\bpass show\b' -e '\bgopass (show|insert|ls)\b' -e '\bpb (find|import|export)\b' -e 'GLAB_USE_OP_PLUGIN' -- "$skill" || true)"
      if [ -n "$hits" ]; then
        vs_aviso "$skill: comando de cofre específico fora de vault-factory/providers (usar vault-read; ver vault-factory/docs/contrato-provider.md) em $(printf '%s\n' "$hits" | cut -d: -f1,2 | paste -sd' ' -)"
      else
        vs_ok "$skill: sem comando de cofre específico"
      fi
      ;;
  esac

  case "$(vs_estado_link "$skill")" in
    ok) vs_ok "$skill: symlink ~/.claude/skills/$skill" ;;
    ausente) vs_aviso "$skill: falta symlink ~/.claude/skills/$skill (rode bin/sync-skills.sh claude)" ;;
    real) vs_aviso "$skill: ~/.claude/skills/$skill é diretório real, não symlink (ok só no modo cópia do Windows)" ;;
    outro:*) vs_aviso "$skill: ~/.claude/skills/$skill aponta para outro lugar ($(vs_estado_link "$skill" | cut -d: -f2-))" ;;
  esac
  return 0
}

vs_check_full() {
  local out
  if out="$(bash "$REPO_DIR/bin/sync-skills.sh" all --dry-run 2>&1)"; then
    vs_ok "sync-skills: all --dry-run (somente leitura)"
  else
    vs_erro "sync-skills: all --dry-run falhou: $(printf '%s\n' "$out" | tail -n 2 | paste -sd' ' -)"
  fi
  return 0
}

vs_check_arquiteto() {
  local out
  if out="$(cd "$REPO_DIR" && python3 arquiteto/bin/build-agents.py --check 2>&1)"; then
    vs_ok "arquiteto: build-agents.py --check (dist/ em dia)"
  else
    vs_erro "arquiteto: build-agents.py --check falhou (dist/ defasado; rode build-agents.py all e commite dist/): $(printf '%s\n' "$out" | tail -n 1)"
  fi
  return 0
}

main() {
  local alvo
  vs_git rev-parse --git-dir >/dev/null || exit 2
  while IFS= read -r alvo; do
    [ -n "$alvo" ] || continue
    # Com --staged, pasta que já não está no disco ainda vai no commit.
    if [ ! -d "$REPO_DIR/$alvo" ] && [ "$VS_MODE" != staged ]; then
      if [ ${#VS_NAMES[@]} -gt 0 ]; then
        vs_erro "$alvo: skill não existe neste repo"
      fi
      continue
    fi
    if [ ! -f "$REPO_DIR/$alvo/SKILL.md" ]; then
      vs_erro "$alvo: dir sem SKILL.md"
      vs_check_publico "$alvo"
      continue
    fi
    VS_TARGETS+=("$alvo")
  done <<< "$(vs_alvos)"

  while IFS= read -r alvo; do
    [ -n "$alvo" ] || continue
    # Link na raiz que não está no git aponta para outro repo e não vai no commit.
    if [ -L "$REPO_DIR/$alvo" ] && [ -z "$(vs_git ls-files -- "$alvo")" ]; then continue; fi
    VS_FORA+=("$alvo")
    vs_check_publico "$alvo"
  done <<< "$(vs_alvos_fora)"

  if [ ${#VS_TARGETS[@]} -eq 0 ] && [ ${#VS_FORA[@]} -eq 0 ]; then
    echo "Nenhuma skill alvo."
  fi

  local s arq=0
  for s in ${VS_TARGETS[@]+"${VS_TARGETS[@]}"}; do
    vs_check_skill "$s"
    if [ "$s" = "arquiteto" ]; then arq=1; fi
  done

  if [ "$VS_FULL" -eq 1 ]; then
    vs_check_full
    if [ "$arq" -eq 1 ]; then
      vs_check_arquiteto
    fi
  fi

  echo "Resumo: ${#VS_TARGETS[@]} skill(s) validada(s), ${#VS_FORA[@]} item(ns) fora de skill, $VS_ERRORS erro(s), $VS_WARNINGS aviso(s)."
  if [ "$VS_ERRORS" -eq 0 ]; then
    exit 0
  fi
  exit 1
}

main
