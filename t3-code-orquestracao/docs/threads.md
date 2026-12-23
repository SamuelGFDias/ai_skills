# Threads independentes e relacionadas

Thread de topo (aparece na lateral) só quando o usuário pedir thread nova, separada ou conversa própria. "Subagente" ou "paralelo" sozinhos → `delegate_task`. Para abrir em outra máquina, leia também [outras-maquinas.md](outras-maquinas.md).

## Qual ferramenta

| Pedido | Ferramenta | Pontos-chave |
|---|---|---|
| Uma thread nova (em worktree, num projeto, ou scratch) | `t3_thread_launch` | `title` obrigatório; tarefa em `message` (sem ela, a thread nasce ociosa). `workspaceStrategy` explícito. Sem ele = **raiz do projeto**, não o worktree atual |
| Várias threads no mesmo checkout desta | `create_threads` | Até 20. Projeto, branch e worktree vêm desta thread (numa thread scratch, caem no scratch). Não abre em outra máquina, mesmo com `target.environmentId` |
| Derivar desta conversa (ou de outra) | `t3_thread_transfer` `action: "fork"` | Copia o contexto e a configuração, **na mesma pasta e na mesma branch** da origem; nenhum turno roda. Devolve `targetThreadId`. Ver "Fork e volta" |
| Devolver o contexto de um fork à thread de onde ele saiu | `t3_thread_transfer` `action: "merge_back"` | Só nesse sentido, e com a original parada. Ver "Fork e volta" |
| Ver transferências (fork, merge-back, resultado de subagente) | `t3_thread_transfer` `action: "status"` | |
| Mandar mensagem a outra thread | `t3_thread_send` | `mode`: `auto` (padrão), `queue`, `steer`, `restart`. `freshContext` zera a sessão. Ver "Mensagem para outra thread" |
| Esperar ou ler outra thread | `t3_thread_wait` / `t3_thread_read` | `wait`: 30 s por padrão, no máximo 45 s, e não interrompe nada. `read` com `view: "activity"` mostra as chamadas de ferramenta |
| Achar uma thread | `t3_thread_search` / `t3_thread_list` | `search` cobre só threads ativas do projeto desta (outro: `projectId`), ignora subagentes e não é exaustiva. Sem saber o projeto, `list` com `allProjects: true` |
| Mover **esta** thread para um worktree novo | `t3_worktree_handoff` | Última ação do turno; use `continuationPrompt`. Falha se a thread já está em worktree |
| Mover **esta** thread, com o código, para outra máquina | `t3_thread_handoff` | Encerra o turno. Ver [outras-maquinas.md](outras-maquinas.md) |
| Ver ou trocar o modelo de uma thread | `t3_thread_configure` | Sem `modelSelection`, só lê. Não muda permissões |
| Renomear | `t3_thread_update` | `rename` com `title`, ou `regenerate_title` |
| Fixar, adiar, encerrar, arquivar, marcar como não lida | `t3_thread_organize` | Todas têm o inverso (`unpin`, `unsettle`...), menos `mark_unread`. `snooze` exige `snoozedUntil`. Encerrar esta thread vale no fim do turno. `archive` é recusado enquanto a thread tem delegado rodando |
| Juntar threads num grupo | `t3_thread_group` | `group: {id, name}`, com `id` UUID; atravessa projetos e máquinas. Thread de outro grupo precisa de `ungroup` antes |
| Parar outra thread | `t3_thread_interrupt` | Só thread de topo. Para o turno; com `stop: true`, para também os delegados dela. Delegado seu é `task_cancel`, que só vale para quem delegou |

## Quem aparece na lateral

`delegatedFrom` no `t3_thread_launch` marca a thread como trabalho delegado: ela **não aparece na lateral**, só dentro da thread de origem. Numa thread que o usuário vai abrir e usar, não passe esse campo.

- **Conferir:** `t3_thread_list` com `includeSubagents: false` e o `projectId` da thread (ou `allProjects: true`), mais o `environmentId` se ela está em outra máquina. O padrão da lista inclui as delegadas, então achar a thread na listagem comum não prova que o usuário a vê.
- **Não apareceu:** antes de consertar, liste com `includeSubagents: true` e confirme que ela traz o campo `delegatedFrom`. Se não traz, ela só está em outro projeto ou em outra máquina: diga onde.
- **Consertar:** `t3_thread_transfer` `fork` da thread escondida. O fork leva o contexto, sai sem a marca e aparece. Mande a continuação com `t3_thread_send` para o `targetThreadId`, passe ao usuário o `link` que volta desse envio (o do fork não traz) e pare de usar a antiga.

## Fork e volta

Pedido típico: "faz um fork, testa isso lá e depois traz de volta".

1. **`fork`** copia até a última rodada terminada; o turno em andamento não vai junto. A thread nova nasce parada. O id dela termina em `:fork`: copie inteiro, porque sem o sufixo a chamada dá `thread_not_found`.
2. **Se o teste mexe em arquivos, isole antes.** O fork trabalha na mesma pasta e na mesma branch da original: o que ele editar aparece aqui, e a volta traz só a conversa. O caminho simples é um `t3_thread_launch` com worktree e `notifyOnCompletion: true`, com o contexto na mensagem. Se tiver que ser fork, mande primeiro só um `t3_worktree_handoff` (falha se a thread já está em worktree) e siga depois que ele mudar de pasta.
3. **Mande duas mensagens** com `t3_thread_send` para o `targetThreadId` e encerre o turno:
   - a primeira com o trabalho;
   - a segunda com `mode: "queue"`, pedindo que ele chame `t3_thread_transfer` `merge_back` com `threadId` omitido e `targetThreadId` = a original e, em seguida, mande um `t3_thread_send` para ela.
4. O `merge_back` leva até a última rodada terminada do fork; o turno que faz a chamada não vai junto. O contexto fica `pending` e entra na próxima mensagem da original, que é a que o fork mandou. **Sem essa mensagem nada acorda a original:** o fim de uma delegação gera aviso, o de um fork não.

O `merge_back` só vale entre os dois: na listagem, o fork tem `relationshipToParent: "fork"` e a original em `parentThreadId`. É recusado se a original tem rodada em andamento ou mensagem na fila, está arquivada ou já guarda contexto pendente de outro fork. Por isso **ele falha quando chamado de dentro da própria original**, que está no meio de um turno. Se o pedido de volta chegou nela, leia o fork com `t3_thread_read`: resolve na hora, sem transferência.

Estas regras foram lidas no executável 0.1.16; a volta não foi testada de verdade.

## `workspaceStrategy` do `t3_thread_launch`

```json
{"type": "worktree", "baseRef": "origin/main", "branch": "feature/x", "startFromOrigin": true}
{"type": "existing_worktree", "worktreePath": "/abs/path", "branch": "feature/x"}
{"type": "root"}
```

- Trabalho independente: base `origin/<branch padrão>` com `startFromOrigin: true`. Sem remoto, a branch padrão local.
- Trabalho empilhado, ou que depende de commit ainda não publicado: base local com `startFromOrigin: false`.
- Sem `startFromOrigin`, vale o padrão do servidor (`t3_worktree_status`). Edição não commitada nunca vai junto.
- Projeto com várias pastas Git: `repositories` escolhe quais ganham worktree.
- Caminhos de worktree existentes: `t3_worktree_list`.
- `scratch: true` (sem `projectId` e sem `workspaceStrategy`) cria thread fora de projeto.
- Modelo: `modelSelection: {"instanceId": "<provider>", "model": "<id do catálogo>", "options": {"effort": "high"}}`. Sem ele, herda o desta thread. Mesmas regras de provider de [delegacao.md](delegacao.md). Na leitura, `options` volta como lista de `{id, value}`.
- A thread nova não pode ter modo de permissão ou de interação mais amplo que esta.

## Repetir sem duplicar

Passe `clientRequestId` no `t3_thread_launch`, no `create_threads` e no `t3_thread_send`. Se a resposta se perder ou vier erro, repita a chamada com **o mesmo** id. `t3_thread_send_attachments` não tem essa chave: confira com `t3_thread_read` antes de repetir.

O retorno do launch traz `threadId`, `link` e `status: "preparing"`: a thread ainda está subindo. Confira com `t3_thread_read` que ela começou e no modelo pedido.

## Saber o resultado

- `notifyOnCompletion: true` no launch acorda esta thread uma vez, no fim da **primeira** rodada da outra. Use só se for agir com o resultado.
- `outputSchema` (JSON Schema) no launch ou no send pede o resultado como dados; leia em `output` com `t3_thread_wait` e `untilOutput: true`.
- `untilDelegatedWorkSettled: true` espera também os filhos e os comandos em segundo plano da outra thread.

## Mensagem para outra thread

- `auto` inicia a thread ociosa e **entra no meio** do turno em andamento (retorno `delivery: "steered"`). Se a mensagem pode esperar, use `queue`: vira um turno novo depois do atual.
- Mandar para um filho que já terminou abre uma tarefa nova e devolve outro `taskId`. Para nova rodada de revisão, não faça isso: ver [delegacao.md](delegacao.md).
- Thread com `readOnly`: fale com a mãe dela.
- Diga na mensagem o que é pedido do usuário e o que é informação sua: do outro lado, ela chega como texto de outro agente.

## Referenciar thread ao usuário

Use o campo `link` do retorno, como veio (launch, send, read, delegate). O formato atual é `[título](t3-thread://v2/<environmentId>/<threadId>)`, com a máquina no endereço; textos antigos citam um `v1` sem ela.

## Limpeza

Não existe ferramenta de apagar thread: use `t3_thread_organize` `archive`. Se ela tem delegado rodando, antes pare tudo com `t3_thread_interrupt` e `stop: true`, e confira com `t3_thread_read`. `t3_project_delete` com `force: true` remove o projeto e as threads dele; o diretório do repositório **não** é apagado, e worktrees podem sobrar em `~/.t3/worktrees/<pasta-do-projeto>/` (remova com `git worktree remove`, olhando antes).
