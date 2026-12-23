# Missão com threads especialistas (arquiteto consolidador)

Padrão para uma frente longa de implementação (dias, dezenas de issues, back + front + design) em que o arquiteto **não implementa**: ele planeja, distribui, decide com o dono e **consolida**. Cada especialista vive numa thread própria, com contexto que se acumula ao longo da missão. A fonte de verdade do estado de cada item é a **issue**, não o chat.

Nasceu numa missão real de alinhamento de specs (vários dias, dezenas de PRs). Os valores concretos daquele projeto (ids, rótulos, horários) aparecem aqui como `<marcadores>`. Quando um projeto adotar o padrão, os valores dele vão para o `AGENTS.md`/`CLAUDE.md` do projeto e para a memória, nunca para esta skill.

## Quando usar

- O trabalho tem **3+ frentes de longa duração** (back, front, design, specs, testes) e dura mais que uma sessão.
- O dono quer acompanhar por issue e PR e decidir as regras de negócio, sem ver o trabalho de cada agente.
- Há gate local caro (suíte pesada, host pequeno), e cada execução cara precisa de **um** dono.

Fora disso (uma área, uma tarde), vale o fluxo padrão do arquiteto (`SKILL.md`), sem threads.

## Papéis

| Thread | Faz | Não faz |
|---|---|---|
| **Arquiteto** (a sessão do dono) | Plano por ondas e lotes; briefing de cada lote; decisões com o dono (`AskUserQuestion`, recomendação primeiro); consolidação (gate, PR, merge, apagar branch, CHANGELOG, deploy); log da missão | Implementar item a item; rodar teste estreito no lugar do especialista |
| **Implementador back** / **front** | Divide a fila da frente entre até 3 subagentes em worktree, um por área de arquivo; TDD; revisão de contexto limpo; marca a issue como pronta | PR, merge, CHANGELOG, `--tudo`/suíte inteira, decisão de regra de negócio |
| **Designer** | Proposta no Figma; registro do "aprovo" num arquivo único de telas aprovadas | Código |
| **Speckit master** | Plan e tasks das specs que faltam (roteiro `speckit`) | Código |
| **Testes** (opcional, sessão própria) | Ferramentas de teste (seletor do diff, divisão da suíte, noturna); avisa o arquiteto a cada melhoria, com "como usar" | Lote de produto |

Cada thread trabalha só no **próprio worktree**, em HEAD destacado, e publica com `git push <remote> HEAD:refs/heads/<branch>`. Nunca force push. A ref da branch é compartilhada entre worktrees.

## Artefatos da missão (fora do repo, numa pasta da missão)

- `plano.md`:
  - equipe (thread → papel);
  - regras que valem para todos;
  - o que falta, por spec;
  - **ondas e lotes** (um lote = 2 a 6 issues da mesma área, sem misturar back e front);
  - o que fica fora da missão (só listar ao dono);
  - critério de pronto;
  - decisões do dono, com data.
- `equipe.md`: os ids das threads.
- `protocolo-consolidacao.md`: o que o especialista entrega (seção abaixo), enviado uma vez a cada thread.
- `status.md`: log **datado e só acrescentado** (uma linha por evento: merge, decisão, bloqueio) e a tabela lote | estado | PR | bloqueio. É o que se relê depois de um resumo de contexto.
- Registro de telas aprovadas: tela, rota, arquivo/nó do Figma, estado (Aprovada, Implementada, Em produção).

## A issue como fonte de verdade

Estados por rótulo, para o arquiteto filtrar sem ler threads:

| Estado | Sinais na issue |
|---|---|
| Em curso | assignee do dono + `em-andamento` + `agente:<id curto da sessão do arquiteto>` + comentário com a branch (`pegar-issue` ou equivalente) |
| Pronta para consolidar | sai `em-andamento`, entra `consolidacao-pendente`, comentário **"Consolidação pendente"** |
| Mergeada, mas pede suíte inteira | `Refs` em vez de `Closes` + `aguarda-noturna` (seção Gate) |
| Parada por regra de negócio | `precisa-decisao` + comentário com 2 ou 3 alternativas; o resto do lote segue |
| Parada por decisão do dono | sai `em-andamento`, comentário com o motivo e a data |

**Pacote de consolidação** (comentário do especialista ao marcar pronto):

```
### Consolidação pendente
- Branch: <branch> @ <SHA completo>
- Base: <remote>/main @ <sha curto>
- Filtros (vermelho antes → verde depois): <comando> → N/N (um por linha)
- Migration: nenhuma | <nome>: aditiva? corta ou recusa dado existente?
- Passo humano antes da tag: nenhum | <runbook e o que fazer>
- Revisão: r1 <veredito> (alto/médio corrigidos em <sha>); r2 ...; limites
- Depende de: nada | #N (mergear antes)
- CHANGELOG sugerido (para quem usa): ...
- Fecha: Closes #N | Refs #N (motivo)
```

Depois de comentar, o especialista manda **uma linha** à thread do arquiteto (`consolidação pendente: #N branch@sha`) e segue para o próximo item, sem esperar resposta.

## Ciclo do arquiteto

1. **Briefing do lote** à thread especialista (`t3_thread_send`, `clientRequestId` estável), com:
   - issue(s) e branch;
   - decisões já tomadas;
   - ponteiros `arquivo:linha` (contrato, spec, desenho aprovado);
   - o que fica **fora**;
   - TDD;
   - gate permitido;
   - formato da entrega;
   - "se desenho e contrato divergirem em algo visível, pare e me diga".
2. **Bloqueio do especialista** (desenho × contrato, regra não coberta):
   - O arquiteto confere o fato no código.
   - Leva ao dono numa rodada de `AskUserQuestion`: até 4 perguntas autocontidas, recomendação primeiro.
   - Devolve as respostas ao especialista.
   - Manda o especialista seguir **já** com a parte que não depende da decisão.
   - Grava a decisão na memória e pede que ela entre na spec, numa linha datada.
3. **Pedido de outra frente** (ex.: o front precisa de parâmetro novo no back): o arquiteto abre o lote na outra thread e passa o endereço do par, para que um avise o outro da forma final.
4. **Consolidação**:
   1. Worktree descartável na branch.
   2. Mesclar a `main` atual.
   3. Seletor de testes do diff, e o gate (seção abaixo) **uma vez**, pelo log, nunca pelo exit code.
   4. Revisar o diff principal.
   5. Escrever a linha do CHANGELOG a partir da sugerida.
   6. PR no formato do repo.
   7. Merge com `--match-head-commit`.
   8. Apagar a branch, se o dono autorizou para branch já mergeada.
   9. Ligar o PR à thread.
   10. Tirar `consolidacao-pendente` e comentar o resultado na issue.
   11. Linha no `status.md`.
5. **Entrega parcial** é bem-vinda: mergeie a parte pronta com `Refs` e mande a próxima parte numa **branch nova** a partir da `main`. A branch antiga foi apagada; o que já existe nela vai por cherry-pick, nunca por push sobre ela.
6. **Achado fora do escopo** trazido pelo especialista:
   - Confirme no código.
   - Abra a issue (`precisa-decisao` se for regra) sem assignee.
   - Diga ao especialista para **não** mexer naquilo no lote atual.
7. **Pedido novo do dono no meio da missão** (bug, ajuste):
   - Investigue read-only, com investigador e evidência; vídeo vira quadros (`ffmpeg ... fps=5,tile`) para confirmar o sintoma.
   - Leve a correção como pergunta estruturada.
   - Abra a issue com a análise e a decisão.
   - Despache à thread certa.

## Gate (sessão líder)

- **Só o arquiteto roda o gate**, um teste pesado por vez, pelos wrappers do repo. Os especialistas rodam só filtros estreitos das classes que tocaram, uma vez no vermelho e uma no verde.
- **Gate do diff, não suíte inteira:** a camada estática (rápida, sem banco) mais os filtros do que foi tocado. Quando o seletor pede `TUDO`:
  - mergeie com `Refs`;
  - ponha `aguarda-noturna` na issue;
  - agende uma conferência (`schedule_task`) para depois da suíte noturna. Ela confere o commit testado, fecha as issues e lança a versão, ou reporta a falha.
- **Janela da noturna:** nada pesado enquanto ela roda (`<janela>`). Um merge depois do início dela só é coberto na noite seguinte: confira sempre o commit testado.
- **Merge antes da noturna** quando a entrega deve ir na próxima versão.
- PR que cria ou altera regra de domínio leva o **relato de mutação** (mutantes válidos, mortos e sobreviventes), se o repo pede.

## Versões e deploy

- **Deploy incremental por entrega:** correção sobe o PATCH, melhoria sobe o MINOR, e o CHANGELOG é escrito antes da tag. Isso só vale com autorização permanente do dono; sem ela, só a pedido.
- O que pede suíte inteira só vira tag depois da noturna verde. A conferência agendada é quem lança.
- Passo humano do deploy (republicar projeções, conferência de banco) é avisado na hora, na resposta ao dono.

## Comunicação com o dono

- **Decisões** só pela ferramenta estruturada, com o contexto dentro da própria pergunta (o diálogo pode ser tudo o que ele vê).
- **"Modo silencioso"** (se o dono der): consolidar, mergear, apagar branch, rodar consultas **só leitura** de conferência e lançar, sem pedir. Relata no fim.
- **Encerramento:** quando o dono manda parar de pegar tarefas, cada lote não iniciado fica **registrado** (issue comentada, INDEX/status com o motivo), e nada recomeça sem pedido novo. Um "continue" vago depois do encerramento vira uma pergunta sobre **qual** frente reabrir.
- **Resposta ao dono:** o que entrou (PR, gate com números), o que falta, as decisões tomadas sozinho e os links das threads. Nada de ids internos de agente.

## Armadilhas vistas

- `pkill -f <script>` matou o próprio shell do arquiteto. Pare tarefas em background pela ferramenta de tarefas, nunca por padrão de nome.
- Gate em background **enfileirado** atrás da suíte de outra sessão estourou o limite de tempo da tarefa. Dê um timeout folgado ao background.
- Filtro esquecido: o wrapper de testes sem `--filter` "passou" sem rodar nada (0 s). Desconfie de tempo zero.
- Data ou versão citada de memória saiu errada no INDEX. Confira com `git tag --contains <sha>` antes de escrever.
- A resposta do especialista chega com o pedido anterior ainda em voo: o pacote "parcial, aguarda o dono" pode ter sido escrito antes da sua resposta. Leia a thread (`t3_thread_read`) antes de concluir que ele parou.
- Rótulo recém-posto às vezes não aparece no `gh issue view` seguinte. Releia antes de corrigir.

Ver também: regra 1 (executar ou delegar), regra 10 (gate no arquiteto), regra 13 (revisão de contexto limpo), regra 14 (contrato entre pares) em `regras.md`; e a skill `t3-code-orquestracao` (`docs/threads.md`) para as ferramentas de thread.
