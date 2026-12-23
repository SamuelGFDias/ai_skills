#!/usr/bin/env bash
# init.sh — expõe os scripts desta skill fora do diretório de skills do Claude:
# symlink em ~/.local/bin (já no PATH) + alias no ~/.zshrc, para uso em qualquer diretório/shell.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_NAME="$(basename "$(dirname "$SCRIPT_DIR")")"
BIN_DIR="$HOME/.local/bin"
RC_FILE="$HOME/.zshrc"
INICIO="# BEGIN $SKILL_NAME skill aliases"
FIM="# END $SKILL_NAME skill aliases"
TITULO_ANTIGO="# $SKILL_NAME skill aliases"   # formato anterior do bloco, sem linha de fim

mkdir -p "$BIN_DIR"

echo "Expondo scripts de $SCRIPT_DIR ..."

# Todo *.sh fica executável, mesmo o que não for exposto (scripts internos chamados via exec
# por um wrapper, ex: kc.sh delegando para kc-token.sh).
for script in "$SCRIPT_DIR"/*.sh; do
  chmod +x "$script"
done

# Por padrão expõe (symlink + alias) todo *.sh da pasta. Se existir scripts/.expose, só os nomes
# listados nele (um por linha, sem .sh) são expostos — usado quando a skill tem um CLI único
# (ex: kc.sh) que já delega para os scripts individuais, e só o CLI deve virar comando de shell.
EXPOSE_FILE="$SCRIPT_DIR/.expose"
if [ -f "$EXPOSE_FILE" ]; then
  mapfile -t TO_EXPOSE < <(grep -v '^\s*#' "$EXPOSE_FILE" | grep -v '^\s*$')
else
  TO_EXPOSE=()
  for script in "$SCRIPT_DIR"/*.sh; do
    name="$(basename "$script" .sh)"
    [ "$name" = "init" ] && continue
    TO_EXPOSE+=("$name")
  done
fi

# vault-read é a interface principal da skill: sempre exposto, mesmo com .expose listando só o pb.
case " ${TO_EXPOSE[*]} " in
  *" vault-read "*) ;;
  *) TO_EXPOSE+=("vault-read") ;;
esac

BLOCO="$INICIO"
for name in "${TO_EXPOSE[@]}"; do
  script="$SCRIPT_DIR/$name.sh"
  if [ ! -f "$script" ]; then
    echo "  AVISO: $EXPOSE_FILE lista '$name' mas $script não existe — pulando." >&2
    continue
  fi

  # Só troca o link desta skill (ou um link quebrado): arquivo ou link da pessoa com o mesmo nome fica.
  link="$BIN_DIR/$name"
  if [ -e "$link" ] && [[ "$(readlink "$link")" != */"$SKILL_NAME/scripts/$name.sh" ]]; then
    echo "  AVISO: $link já existe e não é link desta skill; não foi trocado. Se não precisar dele, apague e rode de novo." >&2
  else
    ln -sf "$script" "$link"
    echo "  symlink: $link -> $script"
  fi

  BLOCO+=$'\n'"alias $name=\"$script\""
  echo "  alias:   $name (em $RC_FILE)"
done
BLOCO+=$'\n'"$FIM"

# Troca o bloco desta skill no lugar, ou acrescenta ao fim do arquivo. Do bloco sai só alias gerado aqui
# (alias <nome>=".../<skill>/scripts/<nome>.sh"): o que a pessoa escreveu junto dele fica.
if [ -f "$RC_FILE" ] && grep -qxF -e "$INICIO" -e "$TITULO_ANTIGO" "$RC_FILE"; then
  tmp_rc="$(mktemp)"
  BLOCO="$BLOCO" awk -v inicio="$INICIO" -v fim="$FIM" -v antigo="$TITULO_ANTIGO" -v skill="$SKILL_NAME" '
    function gerado(l,   nome, alvo) {
      if (l !~ /^alias [^ =]+="/) return 0
      nome = substr(l, 7, index(l, "=") - 7)
      alvo = "/" skill "/scripts/" nome ".sh\""
      return substr(l, length(l) - length(alvo) + 1) == alvo
    }
    $0 == inicio || $0 == antigo {
      if (!trocado) print ENVIRON["BLOCO"]
      trocado = 1
      bloco = ($0 == inicio) ? "novo" : "antigo"
      next
    }
    $0 == fim { bloco = ""; next }
    bloco != "" && gerado($0) { next }
    bloco == "antigo" { bloco = "" }
    { print }
  ' "$RC_FILE" > "$tmp_rc"
  # cat, e não mv: mantém a permissão do arquivo e o link simbólico de quem guarda o .zshrc em outro lugar.
  if ! cmp -s "$tmp_rc" "$RC_FILE" && ! cat "$tmp_rc" > "$RC_FILE"; then
    echo "ERRO: não consegui gravar $RC_FILE. O conteúdo completo está em $tmp_rc" >&2
    exit 1
  fi
  rm -f "$tmp_rc"
else
  printf '\n%s\n' "$BLOCO" >> "$RC_FILE"
fi

echo
echo "Feito. Rode 'source ~/.zshrc' ou abra um novo terminal para usar os comandos."
