# Sistema: integrações, automações, logs, backup, HTTP e Bluetooth

## Tarefas comuns

| Pedido | Comando |
|---|---|
| Integração com erro | `hactl --json integration list`, depois `integration reload <titulo\|dominio\|entry_id>` |
| Adicionar integração (tudo de uma vez) | `hactl --json integration flow run <dominio> [campo=valor...] [--data '<json>'] [--menu <opção>]` |
| Adicionar passo a passo | `integration flow start <dominio>`, depois `flow step <flow_id> campo=valor` (menu: `next_step_id=<opção>`) |
| Criar automação | Escreva o JSON (alias, triggers, conditions, actions, mode) e rode `hactl --json automation save <id> arquivo.json --yes` |
| Por que algo falhou? | `hactl --json system errors`, `hactl system log -n 100`, `hactl --json history <entidade>` |
| Backup | `hactl --json backup create --name antes-de-<X>`, `backup list` |
| Reiniciar | `hactl system restart --yes` (valida a configuração antes e espera o HA voltar) |

- `integration flow run` percorre o fluxo inteiro; se faltar campo obrigatório, aborta o fluxo e lista os campos.
- `HTTP 400` em `flow step`: campo com tipo errado; confira o `data_schema` do passo (ids numéricos vão sem aspas).
- Para algo sem comando próprio: `hactl --json api ws <tipo> campo=valor` (exige `--yes` se não for leitura) ou `api rest GET <caminho>`. A aba Rede do navegador mostra o tipo da mensagem WebSocket da interface. Se a chamada for útil de novo, vire comando no repositório do CLI.

## Servidor HTTP, HTTPS e PWA

| Pedido | Comando |
|---|---|
| Ver | `hactl --json http show` |
| Proxy reverso ou CORS (na 2026.12+) | `hactl http set use_x_forwarded_for=true 'trusted_proxies=["<IP_PROXY>"]' --yes --promote-if-ok [--check-url <url>]` |
| Promover à mão | `hactl http promote` |

- No HA 2026.12+, a seção `http:` do `configuration.yaml` é **ignorada**: a configuração fica em `.storage/http`.
- O `http set` grava uma versão **pendente** e reinicia; sem promoção, o HA a desfaz sozinho (o prazo aparece em `revert_at` no `http show`).
- Com `--promote-if-ok`, o CLI reinicia, espera o HA voltar, confere (e testa a `--check-url`, se dada) e só então promove. Na dúvida ele não promove, e a mudança é desfeita.
- Se a interface mostrar "No pending HTTP config to promote", a confirmação já foi feita pelo CLI e o aviso pode ser fechado.
- Instalar como aplicativo (PWA) no celular exige HTTPS. Dentro do tailnet, sem expor nada à internet: `sudo tailscale serve --bg --https=443 http://127.0.0.1:8123` publica `https://<host>.<tailnet>.ts.net`. Como o Tailscale vira proxy reverso local, o HA precisa de `use_x_forwarded_for=true` e de `trusted_proxies` com o loopback (`127.0.0.1` e `::1`); sem isso ele responde 400. Use `--check-url https://<host>.<tailnet>.ts.net/manifest.json` para só promover se a URL nova responder.

## Bluetooth

A integração Bluetooth exige adaptador BLE (Bluetooth 4.0+). Antes de mexer, confira a versão HCI: `bluetoothctl show` sem a linha `Roles` e versão HCI 0x05 (3.0) significa sem BLE, e não há conserto por software.

Com adaptador BLE em HA Container, são necessários:

- pacote `bluez` e serviço `bluetooth` no host;
- no compose: `/run/dbus:/run/dbus:ro`, `cap_add: [NET_ADMIN, NET_RAW]` e `security_opt: [apparmor:unconfined]` (o perfil `docker-default` bloqueia o D-Bus).

Alternativa sem mexer no host: proxy Bluetooth ESP32 com ESPHome.
