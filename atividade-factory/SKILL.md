---
name: atividade-factory
description: Coleta a atividade de commits (GitLab, via glab) de um projeto ou de todos os repositórios autenticados num período, agrupa por funcionalidade (ou outro critério pedido), cruza com TODO o histórico de issues do usuário (qualquer estado — abertas e fechadas) para não duplicar, e abre issues no padrão da issue-factory — usando hierarquia nativa (issue core + Tasks filhas por commit) para servir como comprovação de serviço auditável. Use quando o usuário pedir para registrar/documentar o que já foi trabalhado, levantar atividade de commits para virar issue, ou comparar commits feitos com issues já existentes (mesmo fechadas).
---

# Skill: atividade-factory

**Tipo:** internal

## Quando executar

Quando o usuário pedir para:
- Levantar/registrar a atividade de commits de um período (própria ou de um projeto) para virar issue.
- Saber "o que já fiz" antes de abrir issues, comparando com TODAS as issues do usuário (abertas e fechadas) para não duplicar.
- Gerar comprovação de serviço a partir do histórico de commits (auditoria de trabalho executado).

Roda em dois modos:
- **Projeto único**: dentro de um repositório específico (ou apontando `--project`).
- **Global**: todos os repositórios do GitLab autenticado via `glab`.

## Aviso de custo — leia antes de rodar

A etapa de agrupamento por funcionalidade é **delegada por projeto** a subagentes (ver
"Delegação via arquiteto" abaixo), porque exige julgamento (não é parsing determinístico).
**Aumentar o período aumenta e muito o número de commits e, portanto, o número de chamadas e
tokens gastos.** Para um levantamento diário/semanal de rotina, o custo é baixo; pedir "todo o
histórico da conta" (meses) multiplica o número de subagentes e o tamanho de cada prompt.
Sempre que o período pedido for maior que ~30 dias, avisar o usuário do custo estimado antes
de disparar a coleta.

## Visão geral do fluxo

```
1. Resolver identidade do autor (e-mails)         → scripts/scan_author_identities.py
2. Coletar commits brutos + marcar elegibilidade por branch (determinístico) → scripts/collect_commits.py
3. Coletar TODAS as issues do usuário, qualquer estado (determinístico) → scripts/collect_user_issues.py
4. Agrupar por critério (padrão: funcionalidade), excluir fora de escopo/config,
   cruzar com todas as issues (qualquer estado) — DELEGADO por projeto, ver "Delegação via arquiteto"
5. Decidir granularidade por tema (core+tasks vs. issue única) — ver regra abaixo
6. Criar as issues — ENCADEIA a skill issue-factory (anti-duplicata, título, labels)
```

### Passo 1 — Identidade do autor

Nunca assumir que a atividade do usuário está toda sob um único `author_email`. Rodar
`scripts/scan_author_identities.py --since <data>` e **confirmar com o usuário** quais e-mails
retornados são realmente dele antes de seguir — um e-mail esquecido gera falso-negativo
silencioso (projeto aparece com zero commits do autor, sem erro nenhum).

A saída tem duas listas: `identities`, com os autores de mesmo nome da conta, e `outros_autores`,
com todos os demais do período. Mostrar as duas: quem tem outro `user.name` em algum clone só
aparece na segunda.

### Passo 2 e 3 — Coleta bruta

**Antes de coletar/delegar, perguntar ao usuário a regra de elegibilidade por branch:** só
commits que já estão na **branch padrão** do projeto, ou também commits de **branches ainda
abertas** (sem merge). Sem essa resposta o agrupamento mistura trabalho integrado com trabalho
em andamento e o usuário só nota quando a issue "comprova" algo que nem foi mergeado.

`collect_commits.py` marca cada commit com `na_default_branch` (bool) e `branches` (onde ele
está, via `/projects/:id/repository/commits/:sha/refs?type=branch`); `null` nos dois = a
consulta falhou, tratar como não verificado, nunca como elegível. O critério é aplicado **aqui,
na coleta determinística, antes do agrupamento** — não é julgamento do subagente.

Rodar `collect_commits.py` e `collect_user_issues.py` apontando para uma pasta de trabalho
temporária **fora do clone das skills**, que é público, e fora do repo do usuário:

```
~/.local/state/ai-skills/atividade-factory/<YYYY-MM-DD>-<slug-do-pedido>/
    commits/<project_id>.json
    commits/_index.json
    issues/<project_id>.json
```

A pasta guarda commits e issues de projetos reais. Ao final do fluxo (issues criadas e
conferidas), apagar a pasta da rodada.

### Passo 4 — Agrupamento e cruzamento com issues (critério do usuário)

**Só os commits elegíveis (regra do Passo 2) vão para os subagentes** — filtrar os JSONs de
`commits/` pelos campos `na_default_branch`/`branches` antes de delegar, para o subagente nem
ver os demais. Os excluídos pela regra
de branch ficam fora do agrupamento e são listados **à parte** para o usuário, cada um com a
branch onde está e o estado do MR dessa branch (`glab api "projects/<id>/merge_requests?source_branch=<branch>&state=all"`:
sem MR, aberto, mergeado, fechado) — assim ele decide se amplia a regra, em vez de o trabalho
sumir em silêncio.

**Padrão: agrupar por funcionalidade/tema de trabalho** (não por data, não por projeto isolado
sem tema). Se o usuário pedir outro critério no momento da execução (ex.: por sprint, por
tipo de mudança, por módulo do sistema), usar o critério pedido em vez do padrão.

Regras de agrupamento (não negociáveis, independente do critério escolhido):
- **Excluir do agrupamento** commits que sejam só bump de versão, lint/formatação, merge
  trivial, config mínima (`.gitignore`, CI sem lógica nova) — sem entrega de funcionalidade.
  Listar esses à parte como "fora de escopo/config", nunca simplesmente descartar sem
  registrar (o usuário pode discordar da classificação).
- **Não abstrair a granularidade do commit para dentro do nome do grupo.** O objetivo é
  comprovação de serviço: cada commit (sha curto + link + data) precisa continuar
  identificável dentro do grupo, não virar só uma frase-resumo que apaga a autoria pontual.
- Cruzar cada grupo com TODAS as issues do usuário nesse projeto, qualquer estado (arquivo
  `issues/<project_id>.json`) — **issue fechada que já documentou o mesmo trabalho é
  duplicata do mesmo jeito que uma aberta.** Esta skill audita trabalho já feito; as issues
  que ela cria nascem fechadas (Passo 6), então filtrar só por abertas no cruzamento
  reintroduz exatamente a duplicata que a skill existe para evitar.
  correspondência clara → apontar `#iid` + URL; correspondência parcial → registrar como
  observação, não como cobertura; nenhuma correspondência → candidato a nova issue.

### Delegação via arquiteto

Esta etapa **segue as regras da skill `arquiteto`** para a delegação (ler `arquiteto/SKILL.md`
se ainda não estiver carregada nesta sessão): um subagente `investigador-padrao` por projeto
grande, e projetos pequenos (poucos commits) **consolidados num único subagente** por regra
de orçamento (regra 12 do arquiteto — evitar overhead de muitas chamadas pequenas). Cada
prompt de subagente:
- É read-only (o subagente só lê os JSONs de `commits/` e `issues/`, nunca edita nada).
- Traz o contrato de retorno padrão do arquiteto (`Resultado / Arquivos tocados / Comandos
  rodados / Evidência / Riscos e pendências`).
- Pede evidência granular por commit dentro de cada grupo — não só o nome do grupo.

### Passo 5 — Granularidade: core+Tasks vs. issue única

Depois de agrupado, decidir por tema:

| Tamanho do grupo | Estrutura a criar |
|---|---|
| ≥ ~5 commits | **Issue core** (o tema/objetivo) + **1 Task filha nativa por commit ou por pequeno cluster**, cada uma com sha curto + link + data no corpo (`scripts/create_child_tasks.py` — hierarquia nativa via GraphQL, disponível mesmo em GitLab CE sem licença). |
| < ~5 commits | **1 issue única**, com checklist de commits (sha curto + link) no corpo — sem Task filha separada. |

**Template de corpo — fixo, os dois tipos, sem variação entre execuções/subagentes.** Regra
descrita só em prosa gera divergência quando múltiplos subagentes rodam em paralelo sem ver o
trabalho um do outro (caso real: numa rodada de 6 subagentes, cada um formatou o checklist de
um jeito). Por isso o template abaixo é
literal, não uma sugestão — copiar a sintaxe exata.

**Issue core (core+tasks) — NUNCA repete a lista de commits no corpo.** Os commits já aparecem
granularmente como Tasks filhas (widget "Child items" do GitLab); repetir a lista no corpo da
issue-mãe é redundância pura, não redundância de segurança. Template:

```
<parágrafo de objetivo/escopo — o que o tema entrega e quais subitens/US cobre>

Detalhamento por commit nas Tasks abaixo.
```

**Issue única (sem Tasks) — SEMPRE descrição + checklist, nunca só um dos dois.** O checklist
sozinho não diz o que foi feito nem por quê; a descrição sozinha perde a evidência granular
auditável. Template:

```
<parágrafo de objetivo/escopo — igual em espírito ao da issue core>

**Commits:**
- [x] [`<sha curto>`](<web_url>) <título do commit> — <DD/MM/YYYY>
- [x] [`<sha curto>`](<web_url>) <título do commit> — <DD/MM/YYYY>
```

O `- [x]` (checkbox já marcado, não `- [ ]` nem bullet simples `-`) é proposital: GitLab
renderiza como checklist nativo com barra de progresso "N de N concluídos", reforçando
visualmente que é trabalho já feito, não backlog. Nunca variar essa sintaxe entre issues da
mesma rodada.

**Task filha (dentro de core+tasks) — descrição também segue template fixo, não é chumbado
pelo script.** `create_child_tasks.py` só transporta o `description` que a chamada fornece —
quem chama decide o texto. Template de descrição de cada Task:

```
Commit <sha curto> (<DD/MM/YYYY>)
<web_url>

<trecho relevante da mensagem do commit, se agregar contexto além do título>
```

E o título da Task, sempre: `<sha curto> <título do commit>` (mesma convenção em toda a skill).

**Formato único de corpo — não deixar cada execução (ou subagente) inventar o próprio
formato.** Achado real: em uma rodada com 6 subagentes criando issues em paralelo, cada um
formatou o checklist de commits de um jeito (uns sem sintaxe de checklist, um com `- [x]`
gerando a barra de progresso nativa do GitLab) — o usuário notou a inconsistência ao comparar
issues lado a lado. Formato fixo, sempre:

```
<parágrafo de objetivo/escopo>

**Commits:**
- [x] [`<sha curto>`](<web_url>) <título do commit> — <DD/MM/YYYY>
- [x] [`<sha curto>`](<web_url>) <título do commit> — <DD/MM/YYYY>
```

O `- [x]` (checkbox já marcado) é proposital: GitLab renderiza como checklist nativo com barra
de progresso "N de N concluídos" — reforça visualmente que é trabalho já feito, não backlog.
Nunca usar bullet simples (`-`) nem checkbox vazio (`- [ ]`) para os commits de uma issue desta
skill. Para a issue **core** (core+tasks), o corpo não tem o bloco "**Commits:**" — só o
parágrafo de objetivo/escopo seguido de "Detalhamento por commit nas Tasks abaixo."

**Tasks filhas nascem abertas — fechar explicitamente é passo obrigatório, não implícito.**
`stateEvent: CLOSE` na issue core não fecha os work items filhos (achado real: numa execução
com 7 issues core+tasks, 3 delas deixaram 28 Tasks filhas abertas por a instrução de fechamento
ter sido lida como aplicável só à issue core). Depois de fechar a issue core, iterar sobre cada
Task filha e fechar individualmente — nunca assumir que o fechamento é recursivo. O `<id>` é o
campo `id` da Task na saída do `create_child_tasks.py`. Se os scripts rodaram com `--host`,
acrescentar `--hostname <host>`. A Task só fechou se `errors` voltar vazio:

```
glab api graphql -f query='mutation { workItemUpdate(input: { id: "<id>", stateEvent: CLOSE }) { errors } }'
```

Quando o grupo já tem cobertura parcial por uma issue **já existente (aberta OU
fechada)**, **não criar issue nova**: linkar como "relates_to"
(`scripts/link_related_issue.py`) e registrar a sobreposição para o usuário decidir se
reaproveita a existente. Quando o grupo tem cobertura
**total** por uma issue já existente — **fechada é o caso mais comum**, já que esta skill
audita trabalho já feito e outras issues do mesmo trabalho tendem a já estar fechadas também
—, também não criar issue nova: em vez disso, adicionar um comentário de solução na issue
existente (fluxo "Adicionar Comentário com Solução" da `issue-factory`) com a evidência dos
commits, e usar `set_issue_dates.py` para preencher `start_date`/`due_date` nela se ainda não
tiver (reabre/fecha automaticamente se necessário).

**Datas obrigatórias — sempre a partir dos commits, nunca da data de criação da issue.** Toda
issue criada por esta skill (core ou única) leva `start_date` = data do commit mais antigo do
grupo e `due_date` = data do commit mais recente do grupo (mesmo dia, em grupos de 1 commit).
Isso é o que torna a issue uma comprovação de serviço real — a data tem que refletir quando o
trabalho foi feito, não quando a issue foi registrada no tracker. Usar
`scripts/set_issue_dates.py` (GraphQL `workItemUpdate`, único método que funciona no GitLab
18.x — REST não suporta `start_date`). Cada Task filha, se o grupo virar core+tasks, leva sua
própria data (a do commit que ela representa) via o mesmo script.

### Passo 6 — Criação das issues

Encadear a skill **`issue-factory`** (ler `issue-factory/SKILL.md`) para: verificar duplicata,
formato de título (`Módulo - Ação`, nunca mensagem de commit crua), labels de status + projeto,
coleta de assignee/milestone junto ao usuário.

Ela não tem provider do GitLab: onde o fluxo dela manda ver o provider, usar os scripts desta skill
e os comandos `glab` abaixo. Fora da pasta do projeto, acrescentar `-R <grupo/projeto>`; as demais
opções estão em `glab issue <subcomando> --help`. A busca de duplicata é
`glab issue list --all --search "<termos-chave>"`, e o `--all` inclui as fechadas.

**Ordem de execução por issue (core ou única) — o trabalho já foi feito, isso é registro
retroativo, não backlog futuro:**

1. Criar a issue (`glab issue create`, aberta), com o corpo em arquivo UTF-8:
   `-d "$(cat <arquivo>)"`.
2. Criar as Tasks filhas, se o grupo for core+tasks (`create_child_tasks.py`).
3. Definir `start_date`/`due_date` **enquanto a issue ainda está aberta**
   (`set_issue_dates.py`) — fazer isso antes de fechar evita o ciclo REOPEN→CLOSE do GitLab
   para alterar data em issue fechada. O mesmo vale para cada Task filha, com a data do commit
   que ela representa.
4. Adicionar comentário de solução (fluxo `issue-factory`, `glab issue note <iid> -m "<texto>"`)
   resumindo o que foi entregue.
5. Fechar a issue (fluxo `issue-factory`): tirar o label de status com
   `glab issue update <iid> --unlabel "<label>"` e rodar `glab issue close <iid>`. O trabalho já
   está pronto, não fica em `Backlog`.
6. **Se o grupo for core+tasks: fechar CADA Task filha individualmente.** Fechar a issue core
   não fecha os work items filhos — usar o comando do Passo 5. Sem este passo,
   as Tasks ficam abertas sob uma issue core já fechada, quebrando a leitura de "tudo concluído".

Para a hierarquia de Tasks e os links "relates_to", usar os scripts desta skill.

## Scripts de apoio

Ficam em `scripts/` (ver docstring de cada um para uso completo):

- `scan_author_identities.py` — lista os e-mails de autor do período: os de mesmo nome da conta e, à
  parte, os de todos os demais autores.
- `collect_commits.py` — coleta bruta de commits por projeto/período/autor (determinístico).
- `collect_user_issues.py` — coleta bruta de TODAS as issues do usuário (assigned + created,
  qualquer estado), por projeto.
- `create_child_tasks.py` — cria Tasks filhas nativas sob uma issue core via GraphQL.
- `link_related_issue.py` — cria link "relates_to" entre issues via REST.
- `set_issue_dates.py` — define `start_date`/`due_date` a partir do range de datas dos
  commits do grupo (GraphQL, único método que funciona em GitLab 18.x).

Nenhum desses scripts decide "o que é funcionalidade" — isso é sempre julgamento delegado
(Passo 4). Eles existem só para tirar do modelo o trabalho mecânico de chamar API e parsear
JSON, que não precisa de raciocínio e custaria tokens à toa.
