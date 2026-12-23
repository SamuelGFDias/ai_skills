# 04 — Tailscale Serve para o serviço

1. Exponha o serviço pela tailnet, restrito aos dispositivos da tailnet (não é Funnel):
   ```bash
   tailscale serve --bg --https=443 http://127.0.0.1:<PORTA_SERVICO>
   tailscale serve status
   ```
   A saída deve mostrar `https://<host>.<tailnet>.ts.net (tailnet only)` apontando para `127.0.0.1:<PORTA_SERVICO>`. Descubra `<host>` e `<tailnet>` com `tailscale status --json` (campo `Self.DNSName`); nunca os fixe na documentação ou em scripts.
2. Se o `serve` já apontava para outra porta, troque: o comando acima sobrescreve a configuração de `/`. Desligue com `tailscale serve --https=443 off`.
3. Teste o endpoint: `curl -sS https://<host>.<tailnet>.ts.net/.well-known/t3/environment | grep -o '"environmentId"'` deve mostrar `"environmentId"`. O código 200 sozinho não prova nada: o T3 responde 200 com a página do app para qualquer caminho que não conhece.
4. Alternativa: `<binário-t3> pair --tailscale --label <rótulo> --ttl 15m` publica o serviço pelo Tailscale Serve e já imprime o código com a URL da tailnet. Use essa opção se o passo 1 não for necessário.
