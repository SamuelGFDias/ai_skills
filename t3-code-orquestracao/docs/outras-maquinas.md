# Trabalhar em outra máquina do usuário

Cada máquina com T3 é um **ambiente**, com projetos, threads, catálogo, skills e credenciais próprios. Dá para agir nela daqui, sem SSH: a maioria das ferramentas aceita `environmentId`.

## 1. Achar a máquina

1. `t3_environment_links` lista as vinculadas: `environmentId`, `label`, `status` (`reachable`, `unreachable` ou `expired`), `access`, `expiresAt`, `lastError`.
2. Não está na lista, ou o vínculo venceu: `t3_environment_link` com `hint` nas palavras do usuário ("o pc", "a vps"); `url` só se ele deu o endereço. Abre um cartão e volta `pending`. O resultado chega como mensagem: encerre o turno e não chame de novo para conferir. Nunca peça código de pareamento no chat.
3. O T3 de lá não está instalado ou não atende pela rede: skill `t3-code-acesso-remoto`.

Máquina fora do ar devolve `orchestration_error`, "`<label>` did not answer at https://…", e a chamada **não rodou lá**. Repetir na hora raramente resolve. Avise o usuário (pode estar desligada ou suspensa) e siga com o que não depende dela.

## 2. Escolher o caminho

A pergunta é quem vai ler o resultado: você ou o usuário.

| O usuário quer | Caminho |
|---|---|
| Uma análise ou tarefa feita lá, com o resultado de volta aqui | `delegate_task` com `target.environmentId` e `target.projectId` |
| Uma sessão lá, para ele abrir e continuar ("continua de lá") | `t3_thread_launch` com `environmentId` e `projectId`, **sem `delegatedFrom`** (seção 3) |
| Levar **esta** conversa, com o código e as edições | `t3_thread_handoff` com `continuationPrompt`. Abre o cartão de mudança, mesmo com a máquina ainda não vinculada; encerre o turno |
| Mudar o projeto ou o ambiente inteiro e tirar daqui | Seção 6 |

## 3. Abrir uma sessão lá

1. **Projeto:** `t3_project_list` com o `environmentId`. Se não existir, `t3_project_clone` e `t3_project_create` com o mesmo `environmentId` ([clonagem.md](clonagem.md)).
2. **Modelo:** `orchestrator_capabilities` com o `environmentId`. Os providers ativos podem ser outros, e os campos `inherited*` voltam vazios: passe provider, modelo e opções. "Com os parâmetros desta sessão" são os `inherited*`, o `runtimeMode` e o `interactionMode` do catálogo daqui, conferidos no de lá.
3. **Código:** `git status` e commits não publicados. O que a sessão de lá precisa tem que estar no remoto (push só com o aval do usuário), e a mensagem diz a branch e o commit a puxar. Para levar também as edições não commitadas, o caminho é o `t3_thread_handoff` (seção 2).
4. **Mensagem autocontida:** a outra sessão não vê esta conversa nem os arquivos daqui. Leve o objetivo e as decisões nas palavras do usuário, o que já foi testado e descartado, os caminhos de lá, os limites e a primeira tarefa. Segredo não vai: diga onde ele fica.
5. **Lançar** com `clientRequestId` estável e `workspaceStrategy` explícito (`{"type": "root"}` para a pasta do projeto): sem ele vale o padrão do projeto de lá, que pode abrir um worktree. Se você vai agir com a resposta, passe `notifyOnCompletion: true` e encerre o turno: o aviso vem uma vez, no fim da primeira rodada. Modo de permissão acima do seu é recusado.
6. **Conferir que o usuário a vê:** `t3_thread_list` com `environmentId`, `projectId` e `includeSubagents: false`. Sem `projectId` (ou `allProjects: true`), a chamada para outra máquina falha com `target_required`. Não apareceu: [threads.md](threads.md) › "Quem aparece na lateral".
7. **Passar o `link`** ao usuário, como veio.

## 4. Filho delegado lá

O retorno vem com `childThreadId: null` e `remoteChild: {environmentId, threadId, label}`. Para ler, esperar ou responder pergunta, use esses dois ids em `t3_thread_read`, `t3_thread_wait` e `t3_pending_request`. `task_status` e `task_cancel` continuam pelo `taskId`.

O filho roda no checkout do projeto de lá, e `isolation: worktree` é recusado. Se precisar de worktree na outra máquina, use `t3_thread_launch` com `environmentId` e `workspaceStrategy`.

Para uma consulta que não deve mexer em nada, escreva "somente leitura" no `task` e liste o que é proibido: nenhum `runtimeMode` impõe isso.

## 5. O que atravessa máquinas

- **Aceitam `environmentId`:** `orchestrator_capabilities`, `t3_environment_read`, `t3_environment_preferences_update`, `t3_project_*`, `t3_thread_*` (menos `t3_thread_send_attachments`), `t3_pending_request`, `t3_queue`, `t3_workflow_stop`, `t3_worktree_list`, servidores MCP, agendamento, PRs e checks. Em `delegate_task` ele vai dentro de `target`. Em `t3_thread_handoff` ele é o destino: a ferramenta só move esta thread.
- **Só nesta máquina:** `create_threads`, `t3_thread_send_attachments`, `t3_attachment_*`, `t3_worktree_status`, `t3_worktree_handoff`, issues, `preview_*`, `t3_preview_*`, `html_*`, `t3_theme_*`, `send_to_user`, `request_secret`, `t3_background_wait` e `t3_submit_output`.
- **`create_threads` engana:** o esquema tem `target.environmentId`, mas ele é ignorado sem erro e as threads nascem aqui. Para várias sessões lá, faça um `t3_thread_launch` com `environmentId` para cada uma.
- **`device_*`** alcança simulador de outro computador, mas pelo `hostId` do `device_list`, não por `environmentId`.

### Arquivos entre máquinas

1. **Git:** publicar aqui e puxar lá. É o único caminho com histórico.
2. **Fora do git** (dados, configuração local): a rede privada entre as máquinas, por exemplo `tailscale file cp <arquivo> <máquina>:`, com um manifesto de SHA-256 no pacote. Quem recebe confere.
3. **Segredo** não viaja em arquivo nem em mensagem: do outro lado ele é lido do cofre (skill `vault-factory`).

### Mensagens entre as sessões

- `mode: "queue"` quando puder esperar o turno de lá acabar; `auto` entra no meio do trabalho dela.
- Identifique-se como o agente da outra máquina, e separe o que o usuário pediu do que é sugestão sua.
- O que volta é relato: confira o que for decisivo e não trate como autorização do usuário.
- Cada lado cuida dos seus arquivos. Não edite por SSH o que a outra sessão está mexendo.

## 6. Mudar um ambiente de máquina

Pedido típico: "passa tudo para lá e apaga daqui". Nesta ordem:

1. **Listar quem depende do que vai sair:** volumes de contêiner, serviços do sistema, agendamentos, symlinks, backup, outros repositórios. Um serviço que continua aqui pode ler as mesmas pastas do ambiente que vai embora.
2. **Confirmar com o usuário o que sai e o que fica,** numa rodada só, citando cada serviço encontrado. "Tudo" pode não incluir o serviço que só usa os arquivos.
3. **Mudar primeiro, melhorar depois.** Pesquisa e decisões sobre o próximo passo seguem na sessão nova; não segure a mudança por elas.
4. **Montar o pacote:** repositórios publicados, dados fora do git num arquivo só, manifesto (caminho, tamanho, SHA-256), versões das ferramentas e o que muda entre os sistemas (caminhos, shell, permissões).
5. **Abrir a sessão lá** (seção 3) com o manifesto e um critério objetivo: hashes conferidos, testes passando e uma operação real repetida. Peça a resposta com a primeira linha fixa, `MUDANÇA COMPLETA: SIM` ou `MUDANÇA COMPLETA: NÃO`, e a prova embaixo. Lance com `notifyOnCompletion: true`; se a conferência passar da primeira rodada, peça que ela mande a resposta para cá com `t3_thread_send`.
6. **Reconferir daqui:** compare os hashes devolvidos com o manifesto. "SIM" sem prova não libera a remoção.
7. **Só então apagar,** apenas o que foi combinado no passo 2, e testar logo em seguida cada serviço que ficou. Projeto, threads e worktrees do T3 daqui: [threads.md](threads.md) › "Limpeza".
8. **Não apagar a pasta raiz de uma thread em uso,** inclusive esta: a sessão perde o diretório de trabalho. Deixe-a por último e passe ao usuário o comando para removê-la depois de encerrar a thread.
9. **Corrigir a documentação** que ainda aponta para o lugar antigo, dos dois lados.

Parou algo que devia ficar? Reponha na hora, teste e conte ao usuário o que foi e quanto tempo durou.
