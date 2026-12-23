---
name: registrobr-dns
description: "Gerencia domínios .br de uma conta Registro.br pelo CLI regbr (API interna do painel, login com usuário, senha e TOTP do cofre): listar domínios e expiração, ver detalhes, criar, trocar ou remover registros da zona DNS hospedada no Registro.br (A, AAAA, CNAME, MX, TXT, TLSA), exportar e aplicar a zona como arquivo, trocar servidores DNS. Use quando pedirem para apontar um subdomínio, criar registro DNS, verificar TXT de verificação, ver quando um domínio .br expira, ou mexer em DNS de domínio registrado no Registro.br."
---

# Skill: registrobr-dns

**Tipo:** internal

## Quando executar

- "Aponta `app.<dominio>` para o servidor", "cria um TXT de verificação", "remove o registro X",
  "quando vence o domínio?", "lista meus domínios .br", "troca os servidores DNS".
- Só para domínios registrados no Registro.br. Se o domínio usar DNS de outro provedor
  (`regbr info` mostra `Modo DNS: not-using`), a zona não está lá: editar no provedor.

## Pré-requisitos

| Item | Como descobrir |
|---|---|
| CLI `regbr` | `command -v regbr`. Fonte: `SamuelGFDias/registrobr-cli` (Python 3.8+, só stdlib), repositório privado: sem acesso a ele, a skill serve só de referência |
| Credenciais | item de login do Registro.br no cofre, com `username`, `password` e OTP. O CLI lê com o `op` (ver `vault-factory`). Configurar com `REGBR_OP_ITEM` e `REGBR_OP_VAULT` |
| Sessão | `regbr whoami`. Sem sessão, qualquer comando faz login sozinho |

Nunca pedir senha ou OTP no chat nem passar por argumento: o CLI lê do cofre.

## Fluxo

1. Ler antes de mudar: `regbr domains`, `regbr info <dominio>`, `regbr zone <dominio>`.
2. Mudança grande: fazer backup antes, com `regbr export <dominio> > <arquivo>.json`.
3. Rodar a escrita com `-n` (dry-run), mostrar o diff ao usuário e só então aplicar com `-y`.
4. Conferir a publicação: `dig +short <TIPO> <nome>.<dominio> @<ns do domínio>` (`regbr ns <dominio>`).
   No teste de referência, levou cerca de 1 minuto.

```bash
regbr add <dominio> A <nome> <ip> -n           # depois -y
regbr add <dominio> MX @ <host> --prio 10
regbr add <dominio> TXT <nome> "<texto sem aspas>"
regbr set <dominio> A <nome> <ip>              # substitui todos os A de <nome>
regbr rm  <dominio> TXT <nome> "<texto>"       # --all quando houver vários
regbr apply <dominio> <arquivo>.json --prune -n
regbr ns <dominio> <ns1> <ns2> [--ds KEYTAG:DIGEST] -n   # troca de NS: confirmar com o usuário
```

`@` é a raiz da zona, e os nomes são relativos ao domínio.

## Armadilhas

- A API é a interna do painel, não oficial. Se aparecer erro inesperado, o painel pode ter mudado:
  ver `MAPA-API.md` no repositório do CLI e procurar `/v2/ajax/` no bundle JS do site.
- O painel aceita só os tipos A, AAAA, CNAME, MX, TXT e TLSA, com TTL fixo de 3600 e até 40 registros.
- Trocar os NS tira o domínio do DNS do Registro.br, e a zona hospedada lá para de responder.
  Sem `--ds`, o DNSSEC fica desligado. Sempre com confirmação explícita do usuário.
- `login:invalid-otp` significa código reusado na mesma janela de 30 s. O CLI espera a próxima
  janela, mas logins em sequência rápida podem demorar até 30 s.
- Se o Registro.br passar a exigir captcha (`checklogin` → `captcharequired:true`), o CLI para.
  O usuário precisa entrar uma vez pelo navegador.
- `regbr info --json --full` traz dados pessoais do titular (documento, endereço, telefone):
  não colar em issue, log ou commit.
