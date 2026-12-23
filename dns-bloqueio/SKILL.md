---
name: dns-bloqueio
description: Opera o DNS da casa com bloqueio de anúncios, rastreadores, pop-ups e golpes (AdGuard Home em Docker, listas HaGeZi) pelo CLI agh — liberar ou bloquear site, ver o que foi bloqueado e de qual aparelho, trocar o nível das listas, pausar o filtro, atualizar a versão, conferir de ponta a ponta e consertar ("site não abre", "anúncio voltou", "internet caiu", "aparelho não passa pelo filtro", exit node do Tailscale). Use quando o pedido envolver AdGuard, DNS da casa, bloqueio de anúncio ou propaganda, filtro de sites, rastreador, pop-up, lista de bloqueio, ou quando algo deixar de abrir na rede de casa.
---

# Skill: dns-bloqueio

**Tipo:** internal — usa o CLI do repositório privado `<dono>/agh` (gerado com o CLI-Anything) e o
diretório de implantação do servidor. Nenhum IP, senha ou referência de cofre fica aqui.

## Quando executar

- Liberar um site ou app que parou de funcionar, ou bloquear um domínio a mais.
- Ver o que foi bloqueado, de qual aparelho, e por qual lista ou regra.
- Conferir se um aparelho (celular, TV, notebook, quem usa o exit node) passa pelo filtro.
- Trocar o nível das listas, pausar o filtro, atualizar o AdGuard Home, diagnosticar falha de DNS.

## Marcadores

| Marcador | Como descobrir |
|---|---|
| `<DIR_DNS>` | Diretório de implantação (compose, `configurar.sh`, `listas.txt`, `regras.txt`, `verificar.sh`, README com os valores da casa). Está no CLAUDE.md da máquina; ou `docker inspect adguardhome -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}'` |
| `<DNS_IP>` | `agh --json status` (campo `dns`) |
| `<RESERVA>` | DNS secundário entregue pelo DHCP do roteador (README de `<DIR_DNS>`) |
| `<dono>` | `SamuelGFDias`. O repositório do CLI é privado: sem acesso a ele, a skill serve só de referência |

## Como está montado (ler o README de `<DIR_DNS>` para os valores)

- **AdGuard Home** em Docker, rede host, DNS em `<DNS_IP>:53`, painel na 3000 (só pelo tailnet).
- **Listas** (`listas.txt`): HaGeZi Multi PRO + Threat Intelligence Feeds + Pop-Up Ads.
- **Regras próprias** (`regras.txt`): fonte de verdade. O `agh regra` edita esse arquivo e aplica.
- **Quem passa pelo filtro:**
  1. Rede de casa: o DHCP do roteador entrega `<DNS_IP>` e `<RESERVA>` (AdGuard DNS público, que também bloqueia anúncio, para a internet não parar se o servidor cair). Roteador pela skill `roteador-mercusys`.
  2. Fora de casa, com o **exit node** do Tailscale ligado no servidor: o Tailscale manda o DNS de quem usa exit node para o exit node, que resolve pelo DNS do próprio servidor. Por isso o netplan do servidor fixa `<DNS_IP>` nas duas placas, ignorando o DHCP.
  3. O próprio servidor e seus contêineres (mesmo caminho do item 2).
- `configurar.sh` reaplica tudo pela API (idempotente). `verificar.sh` confere de ponta a ponta.

## Pré-requisitos

1. `command -v agh`. Senão: clonar `<dono>/agh` em `~/repos` e seguir o README dele.
2. `agh config show`: `password_op_ref` (referência no cofre, skill `vault-factory`) e `rules_file` = `<DIR_DNS>/regras.txt`.

## Regras de uso pelo agente

- **Um comando por chamada, `--json` antes do subcomando**: `agh --json checar exemplo.com`. Não usar o REPL.
- Ler (`status`, `checar`, `log`, `top`, `clientes`, `lista list`) não precisa de confirmação.
- Mudança que afeta a casa toda (bloquear domínio, trocar ou desligar lista, `pausar`) só com pedido do usuário. Liberar um domínio que o usuário disse estar quebrado é o próprio pedido.
- Mudança permanente sempre pelo arquivo: `agh regra ...` (grava em `regras.txt`) ou editar `listas.txt` e rodar `<DIR_DNS>/configurar.sh`. Mudança feita só pelo painel some no próximo `configurar.sh`.
- Senha só pelo cofre; nunca em argumento, chat ou arquivo versionado.
- Referência completa: `agh --help` e `agh <grupo> --help`.

## Tarefas comuns

| Pedido | Comandos |
|---|---|
| "O site/app X não abre" | `agh --json log -s <trecho> -b -n 20` (ou `-c <ip do aparelho>`) para achar o domínio bloqueado → `agh --json checar <dominio>` (qual lista) → `agh --json regra liberar <dominio> -m "<motivo>"` |
| Bloquear um site a mais | `agh --json regra bloquear <dominio> -m "<motivo>"` |
| Desfazer uma regra | `agh --json regra remover <dominio>` |
| "Está bloqueando demais" / "de menos" | Trocar o nível Multi em `listas.txt` (LIGHT < NORMAL < PRO < PRO++ < ULTIMATE; só um por vez) e rodar `configurar.sh` |
| Testar se o problema é o filtro | `agh --json pausar 5`, pedir para tentar de novo, `agh --json retomar` |
| Ver o que foi bloqueado | `agh --json top`, `agh --json log -b -n 30`, `agh --json clientes` |
| Aparelho passa pelo filtro? | `agh --json clientes` e `agh --json log -c <ip>`. Sem consultas: ver [diagnóstico](docs/diagnostico.md#aparelho-não-passa-pelo-filtro) |
| Conferir tudo | `<DIR_DNS>/verificar.sh` |
| Atualizar o AdGuard | Tag nova em <https://github.com/AdguardTeam/AdGuardHome/releases>; `AGH_VERSION` no compose; `docker compose pull && docker compose up -d`; `verificar.sh` |

## Fatos que custaram descobrir

- **HaGeZi PRO libera de propósito** domínios de clique em anúncio (`googleadservices.com`, `doubleclick.net`: FAQ "referral" da HaGeZi), porque bloquear quebra o clique em resultado patrocinado e alguns links de descadastrar. Aqui estão bloqueados por regra própria, a pedido do dono.
- **Regra nova leva 1 a 3 s** para valer (o AdGuard recarrega em segundo plano). O `agh regra` espera e limpa o cache; pela API crua, limpe o cache (`agh --json api POST cache_clear --yes`).
- **Aparelho só pega DNS novo ao renovar o DHCP** (até o fim da concessão). No iPhone: desligar e ligar o Wi-Fi em Ajustes. Retransmissão Privada do iCloud e "Limitar Rastreamento de Endereço IP" fazem o Safari escapar do filtro.
- **Consultas de quem usa o exit node** aparecem como vindas do próprio servidor (`<DNS_IP>`). O servidor está fora do limite de consultas por segundo por isso (`ratelimit_whitelist`).
- `systemd-resolved` consulta **todas** as placas com DNS em paralelo: se uma delas ficar com o DNS do roteador, parte das consultas escapa. Por isso o DNS do servidor é fixo no netplan nas duas placas (`use-dns: false` em dhcp4 **e** dhcp6, que o networkd exige iguais).
- O `resolved` do servidor escuta só no loopback (127.0.0.53/54), então o AdGuard pode escutar em `<DNS_IP>:53` sem conflito. Escutar em `0.0.0.0:53` conflitaria.
- **DNS não bloqueia** anúncio do mesmo domínio do conteúdo (YouTube, Instagram). Para isso, bloqueador no navegador (uBlock Origin).

Diagnóstico de falhas (internet caiu, site quebrado, anúncio voltou, contêiner não sobe): [docs/diagnostico.md](docs/diagnostico.md).
