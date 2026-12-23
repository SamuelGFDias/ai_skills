# Referência dos comandos do hactl

Visão geral para achar o comando certo. A verdade sobre opções e argumentos é sempre `hactl <grupo> --help`.
O repositório do CLI não carrega cópia desta skill: esta é a única fonte.

| Grupo | Comandos |
|---|---|
| Estado | `states [trecho] -d dominio -a area -s estado`, `state`, `history`, `logbook` |
| Acionar | `on`, `off`, `toggle <entidades>`; `light on\|off\|toggle\|status -b % -k K --rgb r,g,b`; `efeito esmaecer\|piscar\|parar <luzes> -c cor1,cor2 --ms 1000 [--aleatoria]` (lâmpadas Tuya, ver [efeitos-tuya.md](efeitos-tuya.md)); `service list\|describe\|call <dominio.servico> -e <entidade> campo=valor` |
| Ar | `climate [entidade] -m modo -t temp -f vent --swing --preset`; `--save <arquivo>` e `--restore <arquivo>` (só envia o que difere); `ignored` lista o que o aparelho recusou |
| Registros | `area`, `device`, `entity set <id> --name --new-id --area`, `fav list\|add\|remove` |
| Integrações | `integration list\|reload\|enable\|disable\|delete`; `flow start\|step\|abort\|list`; `flow run <dominio> [campo=valor] [--data '<json>'] [--menu <opção>]` (percorre tudo; falta de campo aborta e lista) |
| Ajudantes | `helper list\|create\|delete`; `create <dominio> [campo=valor] [--data] [--menu]` (simples direto, `group` e `history_stats` pelo fluxo); `delete <entity_id\|entry_id> --yes` só apaga ajudantes |
| Automação | `automation`, `script`, `scene`: listar, ver, `save <id> arquivo.json --yes`, apagar, executar |
| Painéis | `dashboard list\|create\|show\|save\|delete` (JSON entra e sai) |
| Recursos | `resource list\|add\|refresh\|remove`; `add <url> [--type module\|css] [--no-version]` grava `?v=<hash>` no endereço; `refresh [id\|url ...]` recalcula após trocar o arquivo (sem argumento: todos); `remove <id\|url> --yes` |
| Energia | `energy show\|add-device\|remove-device\|validate` (`add-device <sensor_kwh> --power <sensor_w>`; `remove-device <sensor_kwh>` não pede `--yes`) |
| HTTP | `http show\|set\|promote`; `set ... --yes --promote-if-ok [--check-url <url>]` reinicia, confere e só então promove |
| Sistema | `system info\|health\|check\|log\|errors\|repairs\|updates\|restart`, `backup list\|create\|delete` |
| Outros | `template "{{ }}"`, `event`, `set-state`, `auth login\|whoami\|tokens\|revoke\|logout` |

- Comandos destrutivos ou de configuração (apagar, reiniciar, revogar, salvar, `api` com escrita) exigem `--yes`.
- O token fica em `~/.config/hactl/`; nunca vai em argumento.

## Sem comando próprio

Use `hactl --json api ws <tipo> campo=valor` (WebSocket) ou `hactl --json api rest GET <caminho>`. O `api ws` exige
`--yes` para o que não for leitura. A aba Rede do navegador mostra o tipo da mensagem WebSocket que a interface
manda. Se a chamada for útil de novo, vire comando no repositório do CLI.

## Quando o CLI ganhar ou mudar um comando

Atualize a tabela acima no mesmo trabalho. O repositório do CLI aponta para esta skill no README e no banner do
REPL; não crie `SKILL.md` lá.
