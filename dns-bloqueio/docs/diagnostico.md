# Diagnóstico do DNS da casa

Comece sempre por `<DIR_DNS>/verificar.sh`: ele aponta a camada que falhou (contêiner, porta, bloqueio,
listas, roteador, DNS do servidor).

## Internet "caiu" para todo mundo (nada abre por nome)

1. `docker ps --filter name=adguardhome`. Parado: `cd <DIR_DNS> && docker compose up -d`, depois `docker compose logs --tail 50`.
2. Log diz que não consegue escutar em `<DNS_IP>:53`: o servidor perdeu esse IP (cabo solto, DHCP lento depois de boot). `ip -4 -br addr`; a reserva DHCP do servidor está na skill `roteador-mercusys`. Com o IP de volta, `docker compose restart`.
3. Enquanto isso, a casa usa o `<RESERVA>` (secundário do DHCP) e não deveria parar. Se parou mesmo assim, confira o DHCP do roteador: `mercusysctl --json get DHCPS` (campo `dns`).
4. Desfazer tudo às pressas (volta o DNS do roteador): `mercusysctl --json set DHCPS dns.0=0.0.0.0 dns.1=0.0.0.0 --yes`. Os aparelhos voltam ao renovar o DHCP.

## Site ou app quebrado

1. Descobrir o domínio: `agh --json log -c <ip ou nome do aparelho> -b -n 30` logo depois de tentar abrir. Sem saber o aparelho: `agh --json log -s <trecho do site> -n 30`.
2. `agh --json checar <dominio>`: mostra a lista ou a regra própria.
3. Confirmar que é o filtro: `agh --json pausar 5`, tentar de novo, `agh --json retomar`.
4. `agh --json regra liberar <dominio> -m "<o que quebrou>"`. Às vezes são vários domínios (CDN, API): repita do passo 1.
5. Lista agressiva demais com quebras frequentes: descer um nível Multi em `listas.txt` e rodar `configurar.sh`.

## Anúncio aparece

1. O aparelho passa pelo filtro? `agh --json log -c <ip> -n 10`. Sem consultas: próxima seção.
2. Passa, mas o anúncio vem: `agh --json log -c <ip> -n 50` enquanto o anúncio carrega; achar o domínio dele e `agh --json regra bloquear <dominio>`.
3. Anúncio do mesmo domínio do conteúdo (YouTube, Instagram, Facebook): DNS não resolve, só bloqueador no navegador.

## Aparelho não passa pelo filtro

| Sintoma | Causa | O que fazer |
|---|---|---|
| Nenhuma consulta do IP dele | Ainda com a concessão DHCP antiga | Desligar e ligar o Wi-Fi do aparelho (no iPhone, em Ajustes → Wi-Fi); conferir com `mercusysctl --json dhcp leases` que o `expires` renovou |
| iPhone/Mac com poucas consultas no Safari | Retransmissão Privada do iCloud ou "Limitar Rastreamento de Endereço IP" | Desligar os dois |
| Android sem consultas | "DNS privado" ligado (Ajustes → Rede → DNS privado) | Pôr em "Automático" ou "Desativado" |
| Navegador escapa | DNS seguro (DoH) próprio do Chrome/Firefox/Edge configurado num provedor | Voltar para "usar o DNS do sistema" |
| TV/Chromecast escapa | DNS fixo no aparelho (8.8.8.8) | O roteador não barra porta 53/853 de saída; aceitar ou configurar DNS manual no aparelho se ele permitir |
| Fora de casa, nada filtra | Exit node não ligado no Tailscale | No app Tailscale: Exit Node → o servidor. As consultas aparecem como vindas do próprio servidor |
| Exit node ligado e ainda não filtra | O DNS do servidor não é o AdGuard | `resolvectl dns` nas placas do servidor deve mostrar `<DNS_IP> <RESERVA>`; senão, conferir o netplan descrito no README de `<DIR_DNS>` |

## Contêiner ou listas

- Lista com 0 regras ou `last_updated` antigo: `agh --json lista atualizar`; se falhar, a URL mudou (README da HaGeZi: <https://github.com/hagezi/dns-blocklists>), corrigir `listas.txt` e `configurar.sh`.
- Login recusado no `agh`: a senha no cofre mudou ou o config aponta outro item (`agh config show`). Trocar a senha do painel: rodar `configurar.sh` não troca; editar pela interface ou recriar (`docker compose down`, apagar `conf/`, `docker compose up -d`, `configurar.sh` refaz o assistente com a senha do cofre).
- Memória: `docker stats --no-stream adguardhome` (~250 MB com ~1,2 milhão de regras é normal).
