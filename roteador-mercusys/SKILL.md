---
name: roteador-mercusys
description: Configura e consulta roteadores Mercusys (testado no MR30G) sem abrir a interface web, pelo CLI mercusysctl — IP fixo (reserva DHCP), clientes conectados, Wi-Fi, redirecionamento de porta, LED, backup, log e reinício, ou qualquer campo da interface via catálogo extraído do JS do roteador. Use quando o pedido for "configura o roteador", "fixa o IP de X", "quem está na rede", "abre a porta", "faz backup do roteador", "confere se os aparelhos estão com IP fixo", "o aparelho sumiu da rede", ou quando precisar mapear uma tela nova da interface Mercusys/TP-Link para chamadas diretas.
---

# Skill: roteador-mercusys

**Tipo:** internal — usa o CLI do repositório privado `<dono>/mercusysctl`. Nenhum IP, MAC, senha ou referência de cofre fica aqui.

## Quando executar

- Mudar ou ler qualquer configuração de um roteador Mercusys (DHCP, reservas, Wi-Fi, NAT, LED, sistema).
- Fixar IP de aparelho novo (lâmpada, ar-condicionado, servidor) antes de integrar no Home Assistant.
- Conferir se os aparelhos estão com IP fixo ou descobrir por que um sumiu da rede.
- Mapear uma operação da interface que o CLI ainda não cobre.

## Marcadores

| Marcador | Como descobrir |
|---|---|
| `<IP_ROTEADOR>` | `ip route \| awk '/default/{print $3; exit}'` ou `host` em `~/.config/mercusysctl/config.json` |
| `<OP_REF>` | Item da senha de admin no cofre (skill `vault-factory`); fica só na config local, modo 600 |
| `<dono>` | `SamuelGFDias`. O repositório do CLI é privado: sem acesso a ele, a skill serve só de referência |
| `<ARQUIVO_RESERVAS>` | Arquivo versionado de reservas do projeto, se houver (`grep -rl '"reservations"' <repo>`); formato `{"reservations": [{"name","ip","mac"}]}` |

## Pré-requisitos

1. CLI instalado: `command -v mercusysctl`. Senão: clonar `<dono>/mercusysctl`
   em `~/repos` e seguir o README do pacote (`pip install -e '<repo>[refresh]'`).
2. Config local `~/.config/mercusysctl/config.json` (600): `{"host": "<IP_ROTEADOR>", "op_ref": "<OP_REF>"}`.
   Senha **nunca** em argumento, chat ou arquivo versionado.

## Regras de uso pelo agente

- **Um comando por chamada, sempre com `--json` antes do subcomando**: `mercusysctl --json get LAN`
  (depois do subcomando dá erro). Cada comando faz login e logout sozinho.
- **Não usar o REPL** (`mercusysctl` sem argumentos): ele exige terminal interativo. É só para uso humano.
- Referência dos comandos: [comandos.md](docs/comandos.md) para a visão geral; `mercusysctl <grupo> --help` para as opções.
  Esta skill é a única fonte: o repositório do CLI aponta para cá e não carrega cópia.

## Fluxo de mudança

1. **Achar o alvo sem login:** `map screens -s <tela>`, `map blocks -s <palavra>`, `map ops -s <palavra>`.
2. **Ler:** `--json get <BLOCO...>` (ou comando de domínio: `dhcp leases`, `dhcp reservations list`).
3. **Backup antes de gravar** algo além de uma reserva: `system config-backup -o <arquivo fora de repo>` (600).
4. **Planejar:** `set <BLOCO> campo=valor --dry-run` ou `op <dono.op> campo=valor --dry-run`; mostrar o diff ao usuário quando a mudança afetar a rede.
5. **Aplicar:** repetir com `--yes`; o `set` relê e devolve `after`.
6. **Conferir** com nova leitura.

**Operações (`op`):** antes, `map op <dono.op>` mostra os parâmetros. O valor vai com o nome do
campo da interface (`source`), não com o rótulo da instrução: `dhcpsEnable=1` vira `enable:1`. Operações
`*.get` são só leitura e dispensam `--yes`.

**Reservas:** com `<ARQUIVO_RESERVAS>` no projeto, edite o arquivo e rode
`dhcp reservations sync <ARQUIVO_RESERVAS> --dry-run`, depois sem `--dry-run` (`--prune` remove o que
não está no arquivo). Sem arquivo: `dhcp reservations add <nome> <ip> <MAC>` (idempotente).

## Conferir IP fixo e aparelho sumido

Cruze três fontes por MAC:

| Fonte | Comando | Diz |
|---|---|---|
| Reserva | `--json dhcp reservations list` | qual IP o aparelho **deve** ter |
| Lease | `--json dhcp leases` | qual IP ele **pegou** (fica listado até expirar) |
| ARP | `--json op ARPGridStore.get` (colunas nome, mac, ip, bind) + `ping -c1 -W2 <ip>` | se ele está **ligado agora** |

- Reserva = lease = ARP e ping responde: IP fixo funcionando.
- Lease diferente da reserva: o aparelho pegou IP antes da reserva; desligar e religar (renova o DHCP).
- Lease presente mas sem ARP e sem ping: **aparelho desligado** (lâmpada no interruptor da parede), não é
  problema de rede. Peça para religar e confira de novo; integrações como LocalTuya reconectam sozinhas.
- Sem reserva: criar (fluxo acima) com o MAC do lease.

## Erros e o que fazer

| Mensagem | Causa | Ação |
|---|---|---|
| `HTTP 401/403 ... sessão expirada ou outro admin logado?` | interface aberta no navegador (um admin por vez) | pedir para fechar a interface; tentar **uma** vez |
| `login recusado ... Falhas registradas: N` | senha errada | conferir o item no cofre; **não** repetir em sequência (o roteador bloqueia) |
| `roteador ... inacessível` | host errado ou fora da LAN | conferir `<IP_ROTEADOR>` e a rota |
| `bloco desconhecido` / `operação desconhecida` | nome errado ou firmware novo | `map blocks -s` / `map ops -s`; se o firmware mudou, `map refresh` |

## Cuidados

- `system reboot`, reset, firmware, troca de senha e de modo derrubam a rede (e o SSH via Tailscale, se passar pelo roteador): só com pedido explícito.
- Nome de reserva sem espaço (a instrução separa campos por espaço).
- `backup`/`config-backup` contêm senhas de Wi-Fi: arquivo 600, nunca em repo.

## Mapear o que falta

1. Ver se já é pendência conhecida: `gh issue list -R <dono>/mercusysctl` e `map pending`.
2. Procedimento (interceptar o texto puro antes da cifra, achar o model em `config/models.json`, testar
   com `api read`/`api instr`, promover com teste E2E reversível) em `MERCUSYS.md` do repositório.
3. Ao terminar: rodar a suíte (`MERCUSYSCTL_FORCE_INSTALLED=1 python -m pytest mercusysctl/tests/`),
   atualizar `TEST.md`, commitar e fechar a issue com o hash do commit.
4. Depois de atualizar firmware: `map refresh`.
