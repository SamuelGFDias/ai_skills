---
name: tailscale-exit-node-subrede
description: Configura uma máquina Linux como exit node do Tailscale com acesso à LAN dela (subrota + ACL) e diagnostica o caso "exit node funciona mas a LAN ou um site interno não responde". Use ao configurar exit node ou subnet router, ao depurar ping/timeout para faixa privada (10.x, 192.168.x) via exit node, quando um nome resolve para IP interno só com o exit node ligado, ou quando o objetivo for dar acesso à LAN só a quem usa o exit node.
---

# Skill: tailscale-exit-node-subrede

**Tipo:** open-source — método genérico. Nenhum nome de máquina, faixa de rede ou domínio da implementação fica aqui; use os marcadores abaixo e descubra os valores em tempo de execução.

| Marcador | Significado |
|---|---|
| `<servidor>` | Máquina Linux que será exit node e subnet router |
| `<cliente>` | Dispositivo que usa o exit node |
| `<LAN_CIDR>` | Faixa privada que o servidor enxerga (ex.: `10.0.0.0/24`) |
| `<IP_INTERNO>` | IP privado que um nome interno resolve quando consultado pelo servidor |

## Objetivo

Alcançar a LAN do `<servidor>` **só** quando o cliente usa o exit node dele.

## Constatação central

**Exit node sozinho não dá acesso à LAN do próprio exit node.** Ele cobre a internet pública. O filtro de pacotes que o Tailscale entrega à máquina libera os IPs `100.x` da tailnet e a internet pública **menos as faixas privadas** (RFC1918).

Para alcançar uma faixa privada são necessárias **três** coisas além do exit node:

1. Anunciar a subrota daquela faixa no servidor.
2. **Aprovar** a subrota no painel.
3. Uma regra de **ACL/grant** liberando esse destino. Sem ela, o pacote é descartado ao chegar, antes da interface `tailscale0`.

O Tailscale **não** condiciona a subrota ao uso do exit node: não existe esse recurso. O efeito "só com exit node" vem de deixar `accept-routes` desligado no cliente.

## Configuração no servidor (Linux)

```bash
sudo tailscale set --advertise-exit-node --advertise-routes=<LAN_CIDR>
```

- `tailscale set` sem `sudo` falha com `checkprefs access denied`, a menos que se rode uma vez `sudo tailscale set --operator=$USER`.
- IP forwarding persistente, em `/etc/sysctl.d/99-tailscale.conf`:
  ```
  net.ipv4.ip_forward = 1
  net.ipv6.conf.all.forwarding = 1
  ```
- Fedora com firewalld: normalmente não precisa mexer; o Tailscale cuida do NAT (`ts-postrouting`/`ts-forward`).
- Aprovar no painel: Machines → menu da máquina → *Edit route settings* → marcar o exit node e cada subrota.
- Conferir no servidor: `tailscale status --json` → `Self.PrimaryRoutes` lista as subrotas aprovadas.

## ACL (editada pelo dono da tailnet)

No arquivo de política, acrescentar o destino. Para restringir quem alcança, trocar `autogroup:member` por usuários ou dispositivos específicos:

```json
// grants
{ "src": ["autogroup:member"], "dst": ["<LAN_CIDR>"], "ip": ["*"] }
// acls (formato antigo)
{ "action": "accept", "src": ["autogroup:member"], "dst": ["<LAN_CIDR>:*"] }
```

## Configuração no cliente

```bash
tailscale set --accept-routes=false                       # a LAN só vale com o exit node
tailscale set --exit-node=<servidor> --exit-node-allow-lan-access
```

Cliente Linux vem com `accept-routes` desligado; Windows, macOS e iOS vêm ligados.

## Verificar a ACL sem depender de teste de rede

```bash
sudo tailscale debug netmap | python3 -c "
import sys,json,ipaddress
d=json.load(sys.stdin); pf=d.get('PacketFilter') or d.get('PacketFilterRules') or []
t=ipaddress.ip_address('<IP_DE_TESTE>'); hit=False
for i,r in enumerate(pf):
    for x in r.get('Dsts',[]):
        n=ipaddress.ip_network(x['Net'],strict=False)
        if n.version==4 and t in n: hit=True; print('regra',i,x['Net'])
print('cobre:',hit)"
```

`cobre: False` com a subrota aprovada = falta a regra de ACL.

## Caso: site interno some só com o exit node ligado

Sintoma: o nome abre sem exit node e dá timeout com ele.

Causa: com exit node, o cliente passa a usar o DNS do servidor, que pode ser um DNS interno e devolver um **IP privado**. Esse IP precisa estar numa subrota anunciada, aprovada e liberada na ACL. Sem exit node, o DNS do provedor devolve o IP público, que funciona por outro caminho.

Diagnóstico:

```bash
getent hosts <nome>                         # com exit node: IP privado?
ssh <servidor> 'getent hosts <nome>'        # o que o servidor resolve
ssh <servidor> 'curl -sS -m 10 -o /dev/null -w "%{http_code}\n" https://<nome>/'
ip route get <IP_INTERNO>                   # no cliente: deve sair por tailscale0
```

Correção: anunciar a faixa de `<IP_INTERNO>` (o `/32` basta para um serviço só), aprovar, acrescentar ao grant. Se o IP público do serviço não aceitar a saída do servidor, o caminho interno é o único possível.

## Armadilhas de diagnóstico

- Mudar o que o servidor anuncia **derruba o exit node no cliente** por alguns segundos, às vezes de vez. Confira `tailscale debug prefs | grep ExitNodeID` antes de interpretar um teste; um "com exit node" feito sem ele ativo engana.
- `tcpdump` em `tailscale0` não vê pacote descartado pelo filtro do Tailscale (o descarte é antes da interface): "0 pacotes" aponta para ACL/filtro, não para firewall do Linux. Use filtro estreito e coordene o timing com quem pinga.
- `curl ifconfig.me` mostrando o IP do servidor é só prova de que o exit node funciona, não de que a LAN é alcançável.
- Ping continuando a responder sem exit node = `accept-routes` ligado (`"RouteAll": true`).
- Cliente Windows com exit node instala só `0.0.0.0/0`; não aparece rota da faixa privada em `route print`, e isso é normal. Ícone de rede cabeada na bandeja é só aparência.
- Aviso "chave de nó duplicada" no painel indica máquina clonada com a mesma identidade: o SSH e o hostname alternam entre as duas. Re-registre o clone (`sudo tailscale logout && sudo tailscale up --ssh`) e apague o nó antigo.
- Taildrop para trazer arquivo: no cliente `tailscale file cp <arquivo> <servidor>:`; no servidor `sudo tailscale file get --conflict=rename .`.

## Teste que vale

Teste de um dispositivo **fora** da rede do servidor (4G/5G ou Wi-Fi de casa); dentro dela o cliente já tem rota própria para a faixa privada.

1. Com exit node: o IP público muda para o do servidor e o ping/serviço na faixa privada responde.
2. Sem exit node, com `accept-routes` desligado: falha.
