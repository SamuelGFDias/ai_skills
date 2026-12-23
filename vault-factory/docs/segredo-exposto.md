# Segredo exposto em arquivo versionado

Use quando o validador (ou uma revisão) apontar um segredo em texto claro num arquivo do repositório.
O alerta mostra **uma** ocorrência; o valor pode estar em outras linhas, em outros arquivos e no
histórico. Corrigir só a linha apontada não prova que o valor saiu.

## Regras

- Nunca imprima o valor: nem no terminal, nem no chat, nem em log. Extraia para um arquivo temporário
  com permissão `0600` e use `-f` nas buscas.
- Só declare "removido" com **zero ocorrências no disco e no índice** e relatando à parte o que
  continua no histórico.
- Reescrever o histórico **não invalida o segredo**: quem o copiou antes continua com ele. A ação que
  neutraliza o vazamento é trocar a credencial na origem. Reescreva o histórico só depois disso, e só
  com confirmação do usuário (exige force-push e todos os clones precisam ser refeitos).
- Confirme com o usuário se o valor é uma credencial real ou só um exemplo, antes de qualquer ação
  destrutiva.

## Passo a passo

**0. Trocar a credencial primeiro.** Peça ao usuário para trocá-la na origem (Passbolt, AD, Vault etc.)
antes de limpar: enquanto ela vale, quem copiou o valor continua com o acesso. Só dispensa a troca o
valor que nunca saiu da máquina (passo 3 vazio).

**1 a 3. Achar**, sem mudar nada:

```bash
# 1. extrair o valor sem imprimir: pega o que vem depois do nome do campo na linha apontada.
#    O exemplo lê do disco. Se o alerta veio do pre-commit, o que vale é o índice: comece com
#    git show ':<caminho>' | sed -n '<N>p'. Valor que só está num commit: git show '<commit>:<caminho>'.
#    Serve para chave = 'valor', "chave": "valor", CHAVE=valor, chave: valor e --opcao 'valor'. Sem
#    aspas, vai até espaço, vírgula ou ponto e vírgula. Outros formatos pedem outra expressão depois do if:
#      Bearer:              /bearer\s+([^\s"\x27]+)/i
#      URL com credencial:  m{://[^:/@\s]+:([^\s/@]+)@}
cd "$(git rev-parse --show-toplevel)"; umask 077; SEG=$(mktemp); echo "SEG=$SEG"
sed -n '<N>p' '<caminho>' | perl -ne '
  print "$+\n" if /(?:password|passwd|passphrase|senha|secret|token|\w[_-]?key|pwd)
    (?:["\x27]?\s*[:=]\s*|\s+(?=["\x27]))(?:"([^"]+)"|\x27([^\x27]+)\x27|([^\s,;"\x27]+))/xi' > "$SEG"
# valor vazio ou curto casa com tudo: sem o arquivo, os passos seguintes param com erro
[ "$(wc -m < "$SEG")" -gt 6 ] || { rm -f "$SEG"; echo "extração vazia ou curta: ajuste o padrão" >&2; }

# 2. onde o valor aparece hoje: arquivos versionados, arquivos novos e índice (só caminho e linha)
onde() { for o in "" --untracked --cached; do git grep $o "$@" -F -f "$SEG" -- .; done; }
onde -n | cut -d: -f1,2 | sort -u

# 3. onde aparece no histórico (quantos commits e quais arquivos)
git rev-list --all | while read c; do git grep -l -F -f "$SEG" "$c" -- .; done \
  | sed 's/^[0-9a-f]*://' | sort | uniq -c
```

**4. Trocar.** Confira antes a lista do passo 2: os comandos mudam todos esses arquivos e atualizam o
índice. Eles usam a variável `SEG` e a função `onde`. Se cada comando abre um shell novo, como no
terminal de um agente, defina as duas de novo (o passo 1 mostra o caminho do `SEG`).

```bash
cd "$(git rev-parse --show-toplevel)"
# trocar TODAS as ocorrências por um marcador, sem mostrar o valor
onde -lz | sort -zu | SEG="$SEG" xargs -0r perl -pi -e \
  'BEGIN { open F, "<", $ENV{SEG}; chomp($v = <F>) } s/\Q$v\E/<segredo>/g'
# atualizar no índice os arquivos que ainda têm o valor lá (o git add leva cada um inteiro)
git grep --cached -lz -F -f "$SEG" -- . | xargs -0r git add -u --
# procurar de novo: tem de voltar vazio antes do commit
onde -n | cut -d: -f1,2 | sort -u

# voltou vazio: apagar o temporário
rm -f "$SEG"
```

## Depois

1. Se o usuário quiser limpar o histórico: faça num clone temporário (`git filter-branch` ou
   `git filter-repo`), confira que nenhum commit alcançável contém o valor, mostre o resultado e só
   então faça o force-push com a confirmação dele.
2. Avise que o force-push **não apaga os commits antigos do servidor**:
   - GitLab: ficam nas refs de MR até o administrador limpá-las.
   - GitHub: continuam abrindo pelo SHA, nas refs de PR e nos forks. Push nenhum altera `refs/pull/*`
     (confira com `git ls-remote <url> 'refs/pull/*'`), e o suporte só remove em alguns casos. Sem depender
     dele: publique o histórico limpo num repositório novo e deixe o antigo privado.
   - Se o repositório é público, considere o valor copiado no momento do push.
3. Apague o clone temporário e qualquer arquivo com o valor.
