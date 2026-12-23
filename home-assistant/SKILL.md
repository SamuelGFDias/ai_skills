---
name: home-assistant
description: Gerencia o Home Assistant pelo CLI hactl (API REST + WebSocket), sem abrir a interface — luzes (inclusive efeitos de lâmpada Tuya: esmaecer, piscar, oscilação de cores), ar-condicionado, serviços, estados e histórico, painéis (dashboards), cartões de terceiros (recursos custom:), ajudantes, painel de Energia, integrações, automações, backups, logs, reinício, servidor HTTP/HTTPS/PWA e Bluetooth. Use quando o pedido envolver a casa inteligente, Home Assistant, lâmpadas, ar-condicionado, painel, cartão, ajudante, automação ou backup.
---

# Skill: home-assistant

**Tipo:** internal — usa o CLI do repositório privado `<dono>/hactl`. Nenhum IP, hostname, entidade, senha ou referência de cofre fica aqui. Esta skill é um roteador: carregue **só** o módulo da tarefa. É a única fonte de skill do `hactl`: o repositório do CLI aponta para cá e não carrega cópia.

## Quando executar

- Ligar, apagar ou consultar luzes, ar-condicionado e qualquer entidade do Home Assistant (HA).
- Criar ou editar painéis, instalar cartões de terceiros, criar ajudantes, mexer no painel de Energia.
- Gerenciar integrações, automações, backups, logs, reinício, HTTPS/PWA e Bluetooth.

## Marcadores

| Marcador | Como descobrir |
|---|---|
| `<entidade>` | `hactl --json states <trecho>`; os comandos aceitam entity_id, nome ou trecho único |
| `<OP_REF_USUARIO>` / `<OP_REF_SENHA>` | Itens do cofre com usuário e senha do HA (skill `vault-factory`); ficam só em `~/.config/hactl/config.json` |
| `<host>.<tailnet>.ts.net` | `tailscale status --json` (campo `Self.DNSName`) |
| `<dono>` | `SamuelGFDias`. O repositório do CLI é privado: sem acesso a ele, a skill serve só de referência |

## Pré-requisitos

1. CLI instalado: `command -v hactl`. Senão, clonar `<dono>/hactl` em `~/repos` e seguir o README dele.
2. Token: `hactl auth login` (usa as referências `user_op_ref` e `password_op_ref` do config local).
3. Config local `~/.config/hactl/config.json` (600). Token nunca em argumento, chat ou arquivo versionado.

## Regras de uso pelo agente

- **Um comando por chamada, com `--json` antes do subcomando**: `hactl --json states -d light`. Não use o REPL (`hactl` sem subcomando).
- Antes de acionar algo físico (luz, ar, tomada), confirme que o usuário pediu. Ler estado não precisa de confirmação.
- Comando com `--yes` (apagar, reiniciar, revogar, salvar automação ou painel) só roda com pedido explícito. `hactl api ws` exige `--yes` para tudo que não for claramente leitura.
- Na dúvida sobre a entidade, liste antes com `states`. Trecho ambíguo faz o comando falhar e listar as candidatas.
- Antes de mudança grande: `hactl --json backup create --name antes-de-<X>`.
- Referência dos comandos: [comandos.md](docs/comandos.md) para a visão geral; `hactl <grupo> --help` para as opções.

## Roteamento

| Pedido | Ler |
|---|---|
| Luz, ar-condicionado, serviço, estado, histórico, teste em aparelho físico | [controle.md](docs/controle.md) |
| Painel, cartão de terceiros (`custom:`), ajudante, painel de Energia | [paineis.md](docs/paineis.md) |
| Integração, automação, log, backup, reinício, HTTP/HTTPS/PWA, Bluetooth | [sistema.md](docs/sistema.md) |
| Qual comando existe, chamada sem comando próprio (`api ws`, `api rest`) | [comandos.md](docs/comandos.md) |
| Custo em R$, tarifa de energia, medidores por período | [energia-custo.md](docs/energia-custo.md) |
| Efeitos de lâmpada Tuya: esmaecer, piscar, oscilação de cores entre lâmpadas, cena do firmware, modo música | [efeitos-tuya.md](docs/efeitos-tuya.md) |
| Fechadura Tuya, Tuya OpenAPI, Xtend Tuya | [fechadura-tuya.md](docs/fechadura-tuya.md) |
| Escolher integração, cartão ou ferramenta da comunidade; backup, notificação | [comunidade.md](docs/comunidade.md) |

## Erros comuns

| Mensagem | O que fazer |
|---|---|
| `sem token` | `hactl auth login` |
| `token recusado` | Revogado ou expirado: `hactl auth login` cria outro |
| `auth login` diz que o 1Password não leu a referência | O item ou o campo mudou de nome: corrigir `user_op_ref`/`password_op_ref` em `~/.config/hactl/config.json` |
| `não identifica uma entidade só` | Usar o entity_id de uma das candidatas listadas |
| `Home Assistant inacessível` | Contêiner parado: `docker compose ps` no diretório do compose do HA |
| Cartão `custom:` com "Erro de configuração" | Ver [paineis.md](docs/paineis.md), seção de cache |
