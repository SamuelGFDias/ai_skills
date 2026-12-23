# Achar as ferramentas do T3 em cada harness

O servidor MCP se chama `t3-code`. O nome que o agente enxerga depende do harness:

| Harness | Forma do nome | Como carregar |
|---|---|---|
| Claude Code | `mcp__t3-code__<ferramenta>` | Ferramentas deferidas: `ToolSearch` com `select:mcp__t3-code__orchestrator_capabilities,mcp__t3-code__delegate_task,...` (várias numa chamada só) |
| OpenCode | prefixo normalizado pelo harness (ex.: `t3-code_<ferramenta>`) | Já vêm no catálogo de ferramentas. Testado em 2026-10-21 (T3 0.1.1): achou e chamou `orchestrator_capabilities` e `delegate_task` sozinho |
| Codex (code mode) | `tools.mcp__t3_code__<ferramenta>(...)` | Se a varredura inicial não mostrar, tente **uma** chamada direta: `tools.mcp__t3_code__orchestrator_capabilities({})` antes de declarar ausência |
| Qualquer agente ACP sem as ferramentas expostas | terminal | Fallback abaixo |

Servidores MCP opcionais podem conectar tarde. Não declare "T3 indisponível" sem uma tentativa direta. Uma ferramenta citada em texto antigo pode ter mudado de nome: [ferramentas.md](ferramentas.md) › "Nomes que mudaram".

## Saber se a sessão é do T3

| Variável | Onde aparece |
|---|---|
| `T3CODE_THREAD_ID` | Claude Code, agentes ACP, Pi e Muse: é o id desta thread |
| `T3_ACP_MCP_NODE` | Agentes ACP. No Claude Code não existe, e a falta dela não quer dizer "fora do T3" |

Nos outros harnesses, confie na presença das ferramentas.

## Fallback ACP (terminal)

Quando as ferramentas não aparecem e `T3_ACP_MCP_NODE` existe no ambiente:

```bash
ELECTRON_RUN_AS_NODE=1 "$T3_ACP_MCP_NODE" ${T3_ACP_MCP_ENTRYPOINT:+"$T3_ACP_MCP_ENTRYPOINT"} \
  acp-mcp-call orchestrator_capabilities '{}'

ELECTRON_RUN_AS_NODE=1 "$T3_ACP_MCP_NODE" ${T3_ACP_MCP_ENTRYPOINT:+"$T3_ACP_MCP_ENTRYPOINT"} \
  acp-mcp-call delegate_task '{"task":"...","target":{"providerInstanceId":"...","model":"..."},"mode":"async","clientRequestId":"..."}'
```

No Windows a forma é outra: `T3_ACP_MCP_CALL`, com o JSON pela entrada padrão e os caracteres não ASCII como `\uXXXX`:

```powershell
'{}' | & $env:T3_ACP_MCP_CALL orchestrator_capabilities -
```

`T3_ACP_MCP_ENTRYPOINT` fica vazio quando o T3 roda como executável standalone. Esse é o transporte suportado, não um substituto de delegação via shell. O comando e as variáveis continuam no executável 0.1.16; o fallback não foi reexecutado nessa versão.

## Ferramenta de pergunta ao usuário

| Harness | Ferramenta |
|---|---|
| Claude Code | `AskUserQuestion` (se vier deferida: `ToolSearch` `select:AskUserQuestion`) |
| Outros | a ferramenta de pergunta estruturada que o harness expõe; sem ela, perguntas numeradas com a recomendação como opção 1 e **parar** |

O cartão de pergunta pode ser a única coisa na tela. Se a pergunta depende de um texto (rascunho, tabela, plano), mostre-o antes com `send_to_user`. Detalhe completo na skill `decisoes-com-usuario`.

## Pergunta pendente de um filho

Se `delegate_task` voltar `hasPendingQuestion: true`, use `t3_pending_request` com `threadId = childThreadId`: `action: "list"`, depois `"read"` com o `requestId` e `"respond"` com `answers`. Ou leve a pergunta ao usuário. `pendingApproval` não dá autoridade de aprovar, e a aprovação nem aparece nessa lista: leia o pedido completo no filho e deixe a decisão com quem a detém.
