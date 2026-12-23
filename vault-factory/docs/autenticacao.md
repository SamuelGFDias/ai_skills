# Configuração de autenticação — passbolt-cli

Guia focado em como o `passbolt` (go-passbolt-cli) autentica no cofre Passbolt
(`https://passbolt.example.com`). Para instalação do binário, ver
`../../providers/passbolt/runbook-linux.md`, seção 2.1.

## O que o CLI precisa

Três informações, todas guardadas em `~/.config/go-passbolt-cli/go-passbolt-cli.toml`:

- `serveraddress` — URL do servidor Passbolt.
- `userprivatekey` — chave privada GPG do usuário (embutida no TOML ou referenciada por arquivo).
- `userpassword` — passphrase que destrava essa chave privada.

A chave privada em si normalmente fica exportada em `~/.config/passbolt/passbolt_private.asc`.

## Pré-requisito: exportar a chave privada

Antes de configurar, exporte a chave privada pela interface web do Passbolt:
**Configurações → Chave privada → Exportar**. Salve o arquivo `.asc` (ex: em
`~/.config/passbolt/passbolt_private.asc`, `chmod 600`).

## Opção A — comando `configure`

Fluxo no runbook, seção 4.2 (`../../providers/passbolt/runbook-linux.md`): `configure` **sem** `--userPassword`. Ele grava no TOML o endereço e a chave e não pede a passphrase. Depois, preencher `userpassword` com o editor (Opção B), que é o que o `pb` e os agentes precisam, ou deixar vazio e digitá-la a cada comando.

⚠️ Não passar passphrase nem seed TOTP como argumento: aparece no `ps` e no histórico do shell.

## Opção B — editar o TOML diretamente

Arquivo: `~/.config/go-passbolt-cli/go-passbolt-cli.toml`.

```toml
serveraddress = 'https://passbolt.example.com'
userpassword = '<SENHA>'
userprivatekey = "-----BEGIN PGP PRIVATE KEY BLOCK-----\n...\n-----END PGP PRIVATE KEY BLOCK-----\n"
```

- `userprivatekey` fica **embutida** (com `\n` no lugar das quebras de linha). É o estado ideal: os
  scripts `pb` chamam o CLI sem `--userPrivateKeyFile`, então a chave precisa estar no TOML (ver
  `../../providers/passbolt/runbook-linux.md`, seção 4.1).
- `chmod 600 ~/.config/go-passbolt-cli/go-passbolt-cli.toml` — o arquivo guarda segredos em texto
  puro.

## Verificar que a autenticação funcionou

```bash
passbolt --version
passbolt list users     # só leitura, não expõe secrets
```

Se `list users` retornar a lista, autenticação OK. O primeiro acesso pode pedir MFA TOTP
(interativo, modo padrão `interactive-totp`).

## MFA em scripts/automação

O modo não-interativo precisa da seed TOTP. Gravar os dois valores no TOML, com o editor (Opção B):

```toml
mfamode = 'noninteractive-totp'
mfatotptoken = '<seed-totp>'
```

⚠️ Não passar a seed na flag `--mfaTotpToken`, nem a passphrase em `--userPassword`: argumento aparece no `ps` e no histórico do shell.

⚠️ Com a seed ao lado da passphrase, quem lê o arquivo passa pelos dois fatores. Só fazer isso se a automação precisar.

Para uso manual, deixar o modo padrão (`interactive-totp`) já resolve.

## Trocar/rotacionar credenciais

Repetir a Opção A ou B com a nova passphrase/chave sobrescreve a configuração anterior — não é
necessário desinstalar o CLI. Rotacionar é obrigatório sempre que a passphrase ou a chave privada
tiver sido exposta (ex: colada em texto puro num chat, log ou terminal compartilhado).

## Troubleshooting

- **`passbolt: command not found`** — binário fora do `PATH`; ver instalação em
  `../../providers/passbolt/runbook-linux.md`, seção 2.1.
- **Erro de autenticação/certificado** — conferir `serveraddress` no TOML e conectividade:
  `curl -sS -o /dev/null -w "%{http_code}" https://passbolt.example.com/` (esperado `302`).
- **MFA travando em script** — o modo padrão é interativo; ver "MFA em scripts/automação", acima.
- **Máquina nova, nenhuma credencial ainda** — exportar a chave privada pelo navegador Passbolt
  antes de rodar `configure`.

## Segurança

- Nunca imprimir `userprivatekey`, `userpassword` ou `mfatotptoken` em terminal compartilhado, chat ou log.
- Ao inspecionar o TOML para debug, mostrar só os campos que não são segredo, em vez de tentar
  esconder os que são:
  ```bash
  grep -iE '^(serveraddress|mfamode|timeout|debug) *=' ~/.config/go-passbolt-cli/go-passbolt-cli.toml
  ```
