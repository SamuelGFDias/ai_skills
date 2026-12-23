# Mapa das ferramentas do servidor `t3-code`

Conferido em 2026-12-23 no T3 Code 0.1.16. Nomes sem prefixo; ver [harnesses.md](harnesses.md) para o prefixo de cada harness. Omitir `threadId` costuma querer dizer "esta thread". Se um nome daqui não existir mais, procure pelo assunto na lista ao vivo antes de dizer que a ferramenta não há.

## Nomes que mudaram

Prompts, papéis e notas antigas ainda citam os nomes da esquerda. Eles não existem mais, menos o `t3_thread_update`, que ficou só para renomear.

| Antes | Agora |
|---|---|
| `t3_thread_fork` | `t3_thread_transfer` com `action: "fork"` |
| `t3_thread_merge_back` | `t3_thread_transfer` com `action: "merge_back"` |
| `t3_thread_transfers` | `t3_thread_transfer` com `action: "status"` |
| `t3_thread_configuration` | `t3_thread_configure` sem `modelSelection` (só lê) |
| `t3_pending_request_list/read/respond` | `t3_pending_request` com `action` |
| `t3_queue_list/read/edit/reorder/cancel/promote_to_steer` | `t3_queue` com `action` |
| `update_scheduled_task` | `schedule_task` com `scheduledTaskId` |
| `t3_thread_update` para linkar PR | `link_pull_request` / `link_pull_requests` |

## Catálogo e ambiente

| Ferramenta | Uso | Armadilha |
|---|---|---|
| `orchestrator_capabilities` | Providers, modelos, opções, runtime modes e o que esta thread herda | Lista curta (`omittedModels` diz quantos faltam): `search` acha os outros. Com `environmentId`, mostra o catálogo daquela máquina |
| `t3_environment_read` | Identidade e versão do servidor, preferências (ex.: `newWorktreesStartFromOrigin`) | Não lista modelos |
| `t3_environment_preferences_update` | Muda preferências do ambiente | Escrita compartilhada: confirmar com o usuário |
| `t3_environment_links` / `t3_environment_link` / `t3_environment_unlink` | Outras máquinas do usuário: listar, pedir vínculo, desfazer | Ver [outras-maquinas.md](outras-maquinas.md) |
| `t3_mcp_servers_read` / `t3_mcp_server_update` | Servidores MCP que o T3 entrega aos agentes | Mude por aqui, não no arquivo de configuração. Segredo vai como `${VARIAVEL}` ou `secretRef`, nunca em texto |

## Delegação (filhos desta thread)

| Ferramenta | Uso | Armadilha |
|---|---|---|
| `delegate_task` | Subagente de qualquer provider ativo, aqui ou em outra máquina | Ver [delegacao.md](delegacao.md). O filho não herda o histórico |
| `task_status` | Estado e resultado de uma tarefa sua | Não chamar antes do aviso de conclusão. Turno encerrado com filho vivo não é tarefa pronta (`workState`) |
| `task_cancel` | Para a tarefa, os netos e o acompanhamento dos PRs dela (os PRs continuam abertos) | Use esta para delegado, não `t3_thread_interrupt` |
| `t3_pending_request` | Pergunta pendente de uma thread (`list`, `read`, `respond`) | Não lista nem concede aprovação de permissão |
| `t3_workflow_stop` | Para só o Workflow do Claude de uma thread, sem parar a thread | `subagentId` sai do `t3_thread_read` com `view: "activity"` |
| `t3_submit_output` | Devolve como dados o resultado que a mensagem pediu com `outputSchema` | Só quando a mensagem pediu |

## Threads

`t3_thread_launch`, `create_threads`, `t3_thread_transfer`, `t3_thread_send`, `t3_thread_send_attachments`, `t3_thread_wait`, `t3_thread_read`, `t3_thread_list`, `t3_thread_search`, `t3_thread_configure`, `t3_thread_update` (só `rename` e `regenerate_title`), `t3_thread_organize`, `t3_thread_group`, `t3_thread_interrupt`, `t3_thread_handoff` (muda esta thread de máquina). Detalhes em [threads.md](threads.md).

Fila de mensagens de uma thread: `t3_queue` com `action` `list`, `read`, `edit`, `cancel`, `reorder` ou `promote_to_steer`. Depois que a mensagem sai da fila, editar falha.

## Worktree

| Ferramenta | Uso | Armadilha |
|---|---|---|
| `t3_worktree_status` | Worktree desta thread, branch, raiz e o padrão de `startFromOrigin` | Rode antes de `t3_worktree_handoff` |
| `t3_worktree_list` | Branches e caminhos de checkout | Worktree detached não aparece |
| `t3_worktree_handoff` | Move **esta** thread para um worktree novo | Última chamada do turno; use `continuationPrompt`. Para outra thread, `t3_thread_launch` |

## Projetos

| Ferramenta | Uso | Armadilha |
|---|---|---|
| `t3_project_list` / `t3_project_read` | Projetos registrados, `workspaceRoot` e `repositoryIdentity.canonicalKey` | |
| `t3_project_clone` | Só clona | Não registra; destino não vazio dá erro |
| `t3_project_create` | Registra pasta (ou cria repo novo só com `title`) | Pasta já registrada é rejeitada. `defaultModelSelection` está no esquema, mas a chamada falha com `invalid_request`: defina depois com `t3_project_update` |
| `t3_project_update` | Título, scripts, modelo padrão, `defaultThreadEnvMode`, `autoPull`, pastas extras, fixar e arquivar | `archived` guarda threads e arquivos: é a alternativa a apagar. `trackedFolders` substitui a lista inteira |
| `t3_project_delete` | Remove projeto (`force` se tiver threads) | Não apaga o diretório; worktrees podem sobrar |

Fluxo de clone: [clonagem.md](clonagem.md).

## Pull requests, checks e issues

- `pull_request_create` empurra a branch, abre o PR e já faz o link. PR aberto por outro meio: `link_pull_request` com a URL completa, ou `link_pull_requests` para a pilha inteira. Desfazer: `unlink_pull_request` (um) ou `unlink_pull_requests` com `states`.
- Ler e responder: `pull_request_list`, `pull_request_read`, `pull_request_review`, `pull_request_respond`, `pull_request_update`. Merge: `pull_request_merge` exige `expectedHeadSha`.
- Checks: `ci_logs` (200 linhas por padrão, até 2000) e `ci_rerun`.
- Esperar por check ou revisão: `watch_pull_request` (`until: "checks"` para entregar ao usuário, `"merged"` quando você mesmo vai agir depois) e encerrar o turno; o T3 acorda a thread. Ao devolver ao usuário, `unwatch_pull_request`. Sem polling.
- `list_thread_pull_requests` mostra os PRs da thread com o último estado conhecido. Não serve como conferência de fim de trabalho.
- Issues: `create_issue`, `list_issues`, `read_issue`, `comment_on_issue`, `set_issue_state`, `link_issue`, `unlink_issue`, `list_thread_issues`.
- Guia de revisão de um PR (o roteiro da aba PR Guide): `write_pull_request_guides` gera, para até 20 PRs, em minutos; `read_pull_request_guide` só lê, e `guide: null` quer dizer que não existe.

## Agendamento

`schedule_task`, `list_scheduled_tasks`, `run_scheduled_task_now` (campo `taskId`) e `delete_scheduled_task` (campo `scheduledTaskId`). `schedule` é objeto:

```json
{"type": "interval", "everyMs": 3600000}
{"type": "fixed_time", "timeOfDay": "09:00", "weekdays": [1, 2, 3, 4, 5]}
{"type": "once", "runAt": "2027-01-04T09:00:00-03:00"}
{"type": "webhook"}
```

- `everyMs` mínimo 60000; `weekdays` 0 = domingo; sem ele, todo dia.
- `runAt` precisa do fuso no fim (`-03:00` ou `Z`): sem ele a chamada é recusada.
- `timeOfDay` é a hora local do **servidor** do T3, que muitas vezes está em UTC. Veja o fuso (`date +%Z`), converta o horário do usuário (o dia em `weekdays` pode mudar) e, no relato, diga a próxima execução no fuso dele.
- Com `scheduledTaskId`, muda só os campos enviados; `enabled: false` pausa.
- `bindToCurrentThread` decide se cada execução cai nesta thread ou numa nova. Sem ele: nesta, se a tarefa é do projeto dela; numa nova, se é de outro. `freshSession` mantém a thread e zera a sessão.
- Se cada execução abre thread nova, ou zera a sessão, o `prompt` precisa ser autocontido.
- No webhook, a `webhookUrl` só vem na criação.
- Pedido foi só agendar: não rode o prompt agora.

## Conversa com o usuário

| Ferramenta | Uso | Armadilha |
|---|---|---|
| `send_to_user` | Mostrar um texto inteiro antes do fim do turno (rascunho, bloco de código, o que uma pergunta cita) | Até 4000 caracteres; não repetir na resposta final |
| `request_secret` | Segredo digitado em cartão privado | `delivery: "secretRef"` (padrão, vale para um uso só) para ferramenta do T3, `"file"` para comando. Vários valores num cartão só (`fields`, até 8) saem sempre como arquivo; com `secretRef` a chamada é recusada. Nunca pedir segredo no chat |
| `t3_background_wait` | Manter a thread "trabalhando" enquanto um comando em segundo plano roda | Não serve para subagente nem Workflow (eles já seguram a thread), PR, nem servidor que vai continuar no ar |

## Visual e preview

- `html_preview` → `html_render`: página HTML autocontida mostrada acima da resposta.
- `preview_*`: navegador compartilhado com o usuário. `preview_status`, `preview_open`, `preview_navigate`, `preview_snapshot`, `preview_act` (clicar, digitar, passar o mouse, escolher, arrastar, enviar arquivo, tecla, rolar), `preview_wait_for`, `preview_evaluate`, `preview_dialog`, `preview_resize`, `preview_set_appearance`, gravação, e `t3_preview_list`/`t3_preview_close`.
- `device_*` (`list`, `open`, `screenshot`, `close`): simulador iOS ou emulador Android. Toque e texto vão pelo CLI `agent-device`; o `device_open` devolve o comando.
- `t3_theme_read` / `t3_theme_set`: tema da interface.

## Anexos

`t3_attachment_prepare_upload` devolve a URL; envie os bytes exatos com POST e use o `attachmentId` no `t3_thread_launch` ou no `t3_thread_send_attachments`. Até 8 por mensagem; imagem até 10 MiB, arquivo até 50 MiB. `t3_attachment_discard` descarta um envio ainda não usado. Só funciona nesta máquina ([outras-maquinas.md](outras-maquinas.md) › "Arquivos entre máquinas").
