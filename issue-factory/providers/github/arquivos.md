# Provider: GitHub

Comandos concretos para o fluxo genérico de `issue-factory` quando o tracker é o GitHub
(`gh` CLI). Ler antes de executar qualquer comando `gh` neste provider.

## Pré-requisitos

- `gh` CLI instalado e autenticado (`gh auth status`).
- Repositório no formato `<dono>/<repo>`. Labels e milestones
  vivem sempre dentro de um repositório específico, nunca compartilhados entre repositórios.
- Escopo `repo` no token (a maioria dos fluxos abaixo já funciona com o escopo padrão de
  `gh auth login`); operações em GitHub Projects (v2) exigem escopo `project`
  (`gh auth refresh -s project`), só necessário se o fluxo de projeto for usado.

## Coleta de informações interativas

Mapeamento dos itens genéricos do `SKILL.md` para o GitHub:

| Item genérico | Equivalente no GitHub | Observação |
|---|---|---|
| Usuário (assignee) | `--assignee <login>` | Aceita `@me` para autoatribuir. Não há atribuição por grupo. |
| Milestone | `--milestone <título>` | Por repositório — precisa existir antes (ver "Criar milestone" abaixo) ou ser criado na hora. |
| Projeto | `owner/repo` (`-R`) | Não existe agrupamento de repositórios como `grupo/subgrupo` — cada repo é isolado. |
| Label de status | label comum (ex: `in-progress`, `backlog`) | Sem separação de escopo por grupo — todas as labels vivem no mesmo repositório. |
| Label do projeto/módulo | label de domínio (ex: `modulo:iam`, `debito-tecnico`) | Convenção local por repositório — ver labels já criadas com `gh label list -R owner/repo`. |

Sem valor de "grupo" a perguntar — pedir direto **repositório**, **assignee**, **milestone** e
**labels** (status + módulo/domínio), salvo se já informados.

## Fluxo — Verificar autenticação

```bash
gh auth status
```

## Fluxo — Criar labels (idempotente)

```bash
gh label create "<nome>" --color "<hex-sem-#>" --description "<descrição>" --force -R owner/repo
```

`--force` atualiza cor/descrição se a label já existir, em vez de falhar — seguro para rodar
sempre antes de criar issues, sem checar existência primeiro.

## Fluxo — Verificar se já existe issue aberta sobre o assunto (anti-duplicata)

Obrigatório antes de criar qualquer issue (passo 2 do `SKILL.md`). Buscar por termos-chave da
demanda no repositório de destino:

```bash
# No repositório específico — qualificador in:title,body restringe a busca
gh issue list -R owner/repo --state open --search "<termos-chave> in:title,body"

# Alternativa global (busca em todos os repositórios do usuário/organização)
gh search issues --owner org-ou-usuario --state open <termo1> <termo2> in:title,body
```

- `gh issue list --search` usa a mesma sintaxe de qualificadores do `gh search issues`
  (`in:title`, `in:body`, `is:open`, etc.).
- No `gh search issues` cada termo é um argumento. Termos juntos entre aspas viram busca pela frase
  exata e deixam duplicata passar.
- Se a busca retornar correspondência clara, **não criar**: reportar a issue existente ao usuário.
- As duas buscas trazem só issues; para ver também os PRs, `gh search issues --include-prs`.
- As duas param em 30 resultados; `--limit` aumenta.

## Fluxo — Criar Issue

`gh issue create` aceita `-F/--body-file`, que lê o arquivo diretamente: preserva UTF-8 e evita
truncamento.

```bash
mkdir -p .tmp

cat > .tmp/issue_desc.md << 'EOF'
## Contexto
...

## Comportamento atual
...
EOF

gh issue create \
  -R owner/repo \
  --title "Título da issue" \
  --body-file .tmp/issue_desc.md \
  --label "modulo:iam,debito-tecnico" \
  --assignee "@me" \
  --milestone "Nome do milestone"

rm -f .tmp/issue_desc.md
```

- `--label` aceita lista separada por vírgula, cada label precisa já existir no repositório
  (criar antes com `gh label create`, ver acima) — não há distinção de labels
  "de grupo" vs. "de projeto", todas vivem no mesmo namespace do repo.
- `--milestone` só funciona se o milestone já existir (ver "Criar milestone" abaixo); passar o
  nome, não o número.
- Sem `-b` para corpo longo — sempre `--body-file` quando o corpo tiver Markdown
  estruturado ou acentuação.

## Fluxo — Adicionar Comentário com Solução

```bash
cat > .tmp/comentario.md << 'EOF'
## Solução implementada

**Commit:** <hash>

Descrição técnica do que foi feito.

**Arquivos alterados:**
- `caminho/do/arquivo`
EOF

gh issue comment <numero> -R owner/repo --body-file .tmp/comentario.md
rm -f .tmp/comentario.md
```

## Fluxo — Fechar Issue

```bash
# Remover label de status, se usada
gh issue edit <numero> -R owner/repo --remove-label "in-progress"

# Fechar com motivo (completed | "not planned"; duplicate só nas versões mais novas do gh)
gh issue close <numero> -R owner/repo --reason completed
```

Fechar uma issue no GitHub **não** bloqueia editar milestone ou labels depois — não é preciso
"reabrir para mexer em data".

## Fluxo — Issues de Spec (pai + sub-issues nativas)

Padrão genérico no `SKILL.md` ("Issues de Spec"). Sub-issues são nativas do GitHub (REST) e a API
pede o **id** interno da issue filha (campo `id`), **não** o número:

```bash
R=owner/repo
# labels (idempotente)
gh label create spec --color 5319E7 --description "Issue-pai de uma spec" --force -R $R
gh label create "spec:016" --color C5B3F2 --description "Spec 016" --force -R $R
gh label create speckit --color 0E8A16 --description "Gerar plan/tasks via Spec Kit" --force -R $R

# criar e capturar número + id
URL=$(gh issue create -R $R --title "..." --body-file .tmp/pai.md --label "spec,spec:016" --assignee "@me")
PAI=${URL##*/}
URL=$(gh issue create -R $R --title "..." --body-file .tmp/filha.md --label "enhancement,spec:016,module:iam" --assignee "@me")
FILHA=${URL##*/}
FILHA_ID=$(gh api repos/$R/issues/$FILHA --jq .id)

# vincular filha ao pai
gh api repos/$R/issues/$PAI/sub_issues -X POST -F sub_issue_id=$FILHA_ID

# listar / conferir progresso
gh api repos/$R/issues/$PAI/sub_issues --jq '.[] | "#\(.number) \(.state) \(.title)"'
gh api repos/$R/issues/$PAI --jq .sub_issues_summary
```

Dependência entre filhas: texto `Depende de #N` na seção `## Dependências` (opcional: `gh api
repos/$R/issues/N/dependencies/blocked_by -X POST -F issue_id=<id>`).

Fechar: filha com `gh issue close <n> --reason completed` depois de conferir o `[x]` no
`tasks.md` do commit; pai só quando `sub_issues_summary` mostrar todas concluídas.

## Fluxo — Milestones

GitHub só tem `due_on` (data de entrega) nativamente — **não existe campo de `start_date`** para
milestone nem para issue via REST/`gh` (só é possível simular com um campo customizado em
GitHub Projects v2, que é outra API).

```bash
# Criar milestone
gh api repos/{owner}/{repo}/milestones -X POST \
  -f title="Agosto/2026" \
  -f description="Milestone referente a Agosto de 2026" \
  -f due_on="2026-08-31T23:59:59Z"

# Listar milestones existentes
gh api repos/{owner}/{repo}/milestones

# Atribuir milestone a uma issue já criada
gh issue edit <numero> -R owner/repo --milestone "Agosto/2026"

# Remover milestone de uma issue
gh issue edit <numero> -R owner/repo --remove-milestone
```

## Fluxo — Buscar Issues por Usuário

```bash
# Num repositório específico
gh issue list -R owner/repo --assignee usuario --state all --limit 1000

# Em todos os repositórios de um usuário/organização, com filtro de data
gh search issues --owner org-ou-usuario --assignee usuario \
  --created "2026-07-01..2026-07-31" --limit 1000
```

`gh search issues` cobre múltiplos repositórios de uma vez — não precisa listar repositórios um
a um antes. Sem `--state` ele traz abertas e fechadas (o valor `all` não existe nele). O período vai
num `--created` só: repetir a opção faz valer apenas a última. Sem `--limit`, os dois comandos param
em 30 resultados; na busca, o máximo é 1000.

## Fluxo — Descobrir se uma Issue já foi Atribuída a Alguém no Passado

O GitHub expõe isso diretamente na **timeline** da issue:

```bash
gh api repos/{owner}/{repo}/issues/{numero}/timeline --paginate \
  | python3 -c "
import json, sys
events = json.load(sys.stdin)
for e in events:
    if e.get('event') in ('assigned', 'unassigned'):
        print(e['event'], '->', e.get('assignee', {}).get('login'), e.get('created_at'))
"
```

Não precisa paralelizar com `xargs -P` para um volume pequeno de issues — só considerar
paralelizar se o número de issues a consultar for grande
(dezenas ou mais).

## Labels e Atribuição

Sem separação de escopo por grupo: todas as labels ficam no mesmo repositório. Convenção
recomendada:

- Labels de **domínio/tipo** (ex: `debito-tecnico`) — categoria transversal do item.
- Labels de **módulo/escopo** (ex: `modulo:iam`, `modulo:financial`) — prefixo `modulo:` +
  nome do módulo/área do sistema.
- Labels de **status** (ex: `in-progress`), se o fluxo de trabalho do repositório usar.

```bash
gh label list -R owner/repo
```

## Observações

- `-R owner/repo` é aceito por praticamente todo subcomando de `gh issue`/`gh label`. Fora de um
  diretório com remote GitHub configurado, é obrigatório passar `-R` explicitamente.
- Não existe GraphQL obrigatório para nada documentado aqui — todo fluxo roda via REST
  (`gh api`) ou comandos de alto nível (`gh issue`/`gh label`). GraphQL só entra em cena para
  GitHub Projects v2 (campos customizados), fora do escopo deste provider.
- Issues e Pull Requests compartilham o mesmo namespace de número no GitHub, e `gh issue view <numero>`
  mostra o PR sem avisar. Para conferir: `gh issue view <numero> --json url --jq .url` (`/issues/` ou
  `/pull/`).
