# Referência dos comandos do mercusysctl

Visão geral para achar o comando certo. A verdade sobre opções é sempre `mercusysctl <grupo> --help`.
O repositório do CLI não carrega cópia desta skill: esta é a única fonte.

O CLI fala com o roteador pela mesma API HTTP cifrada da interface web e traz um **catálogo extraído do
JavaScript da interface**: os blocos de dados com seus campos, as operações declaradas e as telas que usam cada
um. Com ele, `get`, `set` e `op` cobrem o que a interface faz, mesmo sem comando dedicado.

## Catálogo (sem login)

| Comando | O que faz |
|---|---|
| `map blocks [-s texto]` | Blocos de dados: id, nome, campos, tabelas |
| `map block <REF>` | Esquema de um bloco e as telas/models que o usam. REF = id, nome ou chave |
| `map ops [-s texto]` | Operações (instruções `code=0`) e parâmetros |
| `map op <dono.op>` | Parâmetros, filtros e arquivo de origem de uma operação |
| `map screens [-s texto]` | Tela → blocos e operações |
| `map pending` | O que a interface faz e ainda não tem comando próprio |
| `map refresh` | Regera o catálogo a partir do firmware atual (depois de atualizar o firmware) |

## Leitura e escrita genéricas

| Comando | O que faz |
|---|---|
| `get <REF...>` | Lê blocos com nomes de campo (vários de uma vez) |
| `backup -o arq.json` | Lê todos os blocos (arquivo 600; contém senhas de Wi-Fi) |
| `set <REF> campo=valor... [--dry-run] [--full] --yes` | Grava campos. Arrays: `campo.N=valor` |
| `op <dono.op> campo=valor... [--dry-run] --yes` | Executa uma operação. `*.get` é leitura e dispensa `--yes` |

## Domínio

| Comando | O que faz |
|---|---|
| `device info` | Modelo, firmware, hardware |
| `dhcp leases` | IP, MAC, hostname e expiração |
| `dhcp reservations list\|add\|remove\|sync` | IP fixo por MAC; `add` é idempotente; `sync` aplica um JSON (`--prune`, `--dry-run`) |
| `system syslog [-o arq]` | Log do sistema |
| `system config-backup -o arq.bin` | Backup binário da configuração (600) |
| `system reboot --yes` | Reinicia (a rede cai cerca de 1 min) |
| `api read <N\|N\|camadas> [--table]`, `api instr '<texto>' --yes` | Chamadas cruas |

## Exemplos

```bash
# Descobrir onde está uma configuração e lê-la
mercusysctl map blocks -s wlan
mercusysctl --json get WLAN_BASIC

# Mudar um campo com conferência antes
mercusysctl set LED_CTR enable=0 --dry-run
mercusysctl set LED_CTR enable=0 --yes

# Redirecionar uma porta (parâmetros vêm de: map op portForwardingProxy.add)
mercusysctl op portForwardingProxy.add vsServerName=web vsLclIp=<ip> vsOpenPortS=80 \
  vsOpenPortE=80 vsLclPort=80 vsPtc=0 vsEntryEnable=1 --dry-run

# Fixar o IP de um aparelho
mercusysctl dhcp reservations add <nome-sem-espaco> <ip> <MAC>
```

## Sessão, saída e senha

- Não há projeto local: o estado é o próprio roteador. Cada comando avulso faz login e logout. O roteador aceita
  **um administrador por vez** (a interface aberta no navegador derruba ou é derrubada).
- Saída humana por padrão (tabelas); `--json` antes do subcomando dá JSON. Erros vão para stderr com código 1.
- Ordem da senha: `--password-file`, `MERCUSYS_PASSWORD_FILE`, `MERCUSYS_PASSWORD`, depois `--op-ref` /
  `MERCUSYS_OP_REF` / `op_ref` da config (1Password CLI). Nunca passe a senha como argumento.
- Antes de gravar, rode `--dry-run` e confira `diff`/`instruction`. `set` e `op` só gravam com `--yes`.
- Login errado incrementa um contador de falhas e pode bloquear o acesso: não repita login em sequência.

## Quando o CLI ganhar ou mudar um comando

Atualize as tabelas acima no mesmo trabalho. O repositório do CLI aponta para esta skill no README e no banner do
REPL; não crie `SKILL.md` lá.
