# Delegar a um subagente (`delegate_task`)

Delegar devolve o resultado para **esta** thread. Se o usuário vai abrir a conversa e continuar nela, lance uma thread ([threads.md](threads.md)).

## 1. Catálogo ao vivo

`orchestrator_capabilities` devolve, por provider: `providerInstanceId`, `displayName`, `models[].id`, `models[].options` (IDs e valores aceitos), `runtimeModes` (só em alguns), `canRunChildTask`, `canRunCrossProviderChildTask` e `constraints` (ex.: `"Provider instance is disabled."`). Também traz o provider, o modelo e as opções herdados desta thread.

A lista de modelos vem encurtada (`omittedModels` diz quantos faltam). Modelo que não aparecer: procure com `search` antes de dizer que não existe.

## 2. Apelido → `providerInstanceId`

Case o que o usuário disse com o `displayName` do catálogo. A tabela resolve os casos comuns:

| O usuário diz | `providerInstanceId` | Observação |
|---|---|---|
| codex, gpt, openai | `codex` | **Nunca** um GPT do `opencode` |
| claude, opus, sonnet, haiku, anthropic | `claudeAgent` | **Nunca** `anthropic/*` via OpenCode |
| gemini, antigravity, google | `antigravity` | |
| opencode, glm, "modelo grátis" | `opencode` | |
| kilo | `acpRegistry_kilo` | Agente instalado pelo registro ACP: o ID é `acpRegistry_<nome>`. Os modelos aparecem como `opencode/*` ou `kilo/*`; nos dois casos o provider é o Kilo |
| grok, cursor | `cursor` | Aparece como "Grok Build" |
| pi, muse, fx, kiro | igual ao apelido | |

Apelido de modelo ("haiku", "argon", "glm") → procure o `id` dentro do provider resolvido. Se o nome do modelo só existir em outro provider, ou em mais de um ("deepseek"), **pergunte** em vez de escolher.

O usuário não disse o modelo ("passa para o codex revisar"):

- **Provider diferente do desta thread:** omita `target.model`. Vale o primeiro `favorite` da lista dele ou, sem favorito, o primeiro da lista. Se for passar uma opção ("no máximo"), passe também o modelo, porque os valores aceitos mudam de um para outro.
- **Mesmo provider desta thread:** o filho sai com o modelo daqui. Passe outro se não for isso que você quer.
- **Outra máquina:** escolha no catálogo de lá e passe sempre. Sem ele, com outro provider a chamada falha com `target_required`; com o mesmo, vai o modelo desta thread, que pode não existir lá.

Confira no retorno qual foi e relate.

## 3. Pré-checagens (parar e perguntar se falharem)

- Provider com `canRunChildTask: false` ou `constraints` "disabled" → avise e pergunte: habilitar o provider no T3 ou escolher outro dos ativos (liste-os). Chamar mesmo assim devolve `provider_unavailable`.
- Modelo pedido fora do catálogo, já com `search` → mostre os modelos do provider e pergunte.
- Opção pedida ("max", "rápido") → use só IDs e valores anunciados para aquele modelo. Elas mudam de modelo para modelo. Claude: em geral `effort` (nem todos aceitam `ultrathink`) e, em alguns, `ultracode`, `fastMode`, `thinking` ou `contextWindow`. Codex: `reasoningEffort`, `serviceTier`. OpenCode: `variant`. Kilo: `mode` e, em muitos, `effort`. Opção não anunciada → reporte o descompasso, não traduza ("max" não vira "high").
- `isolation: worktree` exige que o checkout pai seja git com commit: confira antes com `git rev-parse HEAD`. Repositório sem commit falha na hora (`Unable to resolve the parent checkout commit`); em pasta scratch ou sem git, a chamada pode ser aceita e o filho falhar depois. Nos dois casos, avise e ofereça checkout compartilhado ou `t3_thread_launch` num projeto.

## 4. Chamada

```json
{
  "task": "<prompt autocontido: objetivo, arquivos, critério de pronto, formato de resposta>",
  "title": "<curto>",
  "target": { "providerInstanceId": "claudeAgent", "model": "claude-haiku-5-5", "options": { "effort": "high" } },
  "mode": "async",
  "isolation": "shared",
  "role": "implementation",
  "clientRequestId": "<estável por rodada, ex.: slug-da-tarefa-r1>"
}
```

- O filho **não** recebe o histórico desta conversa: o `task` tem que ser autocontido. Sem segredo no `task`.
- `target.options` mistura com o que é herdado: o valor informado vence, e `{}` limpa. Para o filho não herdar um esforço caro, passe o esforço que você quer.
- `mode: wait` só quando o turno precisa do resultado agora. `timeoutMs` vai até 45 s; estourar **não** cancela o filho, e uma pergunta ou aprovação encerra a espera. Tarefa mais longa que isso é `async`.
- `isolation: worktree` cria um checkout a partir do commit local do pai (edições não commitadas **não** vão junto) e roda o setup do projeto. Worktree fica em `~/.t3/worktrees/<pasta-do-projeto>/`, numa pasta com o nome inicial da branch (`/` vira `-`), que não muda se a branch for renomeada: ache pelo `t3_worktree_list`.
- `role`: `implementation`, `research`, `review`, `design`, `test` ou `general`.
- `runtimeMode`: deixe herdar. `approval-required`/`auto-accept-edits` travam o filho esperando aprovação humana e não são "somente leitura"; modo acima do seu é recusado. Para limitar o filho, diga isso no `task`.
- Filho em outra máquina: `target.environmentId` e `target.projectId`, sem `isolation: worktree`, que lá é recusado. O retorno muda de forma ([outras-maquinas.md](outras-maquinas.md)).

**Nativo ou `delegate_task`?** As instruções que o T3 põe na sessão mandam usar o subagente nativo quando o filho é do mesmo provider e sem opções. A regra do usuário (`global.md` desta skill) vence: dentro do T3, delegar é sempre `delegate_task`; o nativo fica para busca interna da própria sessão.

## 5. Depois de delegar

1. Confira no retorno `providerInstanceId`, `model` e `options`. Se não bater com o pedido, reporte.
2. Async: encerre o turno; a conclusão acorda esta thread. Não crie watcher nem polling. Se o retorno trouxer `next`, siga o que ele diz.
3. `task_status(taskId)` depois do aviso, para ler o resultado. Turno do filho encerrado com `workState: "waiting_for_children"` ainda não é tarefa pronta.
4. `task_cancel(taskId)` para parar (para também os netos). Cancele o que você substituiu ou não precisa mais. O retorno imediato é `cancel_requested`: a parada vem em seguida.
5. Ao relatar ao usuário, diga provider, modelo e opções efetivos, não a autodeclaração do modelo.

`hasPendingQuestion` ou `pendingApproval` no retorno: ver [harnesses.md](harnesses.md) › "Pergunta pendente de um filho".

## Revisão em rodadas

Cada rodada é um **novo** `delegate_task` com: brief original, achados anteriores, respostas e objeções em aberto, e um `clientRequestId` novo (`...-r2`). Não use `t3_thread_send` no `childThreadId` para abrir nova rodada de revisão. Correção pequena apontada pela revisão, faça você mesmo.

Follow-up que precisa da conversa do **mesmo** filho (não é rodada de revisão) → `t3_thread_send` no `childThreadId`. Se ele já terminou, isso abre uma tarefa nova: guarde o `taskId` que volta.
