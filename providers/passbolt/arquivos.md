# Provider: Passbolt (go-passbolt-cli)

Instalação e configuração (Linux/Fedora): ver [runbook-linux.md](runbook-linux.md), fonte canônica.

Detalhes específicos do cofre Passbolt (`https://passbolt.example.com`) usados pela skill
`vault-factory`. Este arquivo é **referência** — a skill aponta para cá.

## Pré-requisitos

- Binário `passbolt` (go-passbolt-cli) no `PATH` — `command -v passbolt`.
- Config em `~/.config/go-passbolt-cli/go-passbolt-cli.toml` com `serveraddress`,
  `userpassword` (passphrase da chave) e `userprivatekey` (chave privada GPG embutida).
- Chave privada exportada em `~/.config/passbolt/passbolt_private.asc`.
- `jq` instalado.
- Servidor acessível: `curl -sS -o /dev/null -w "%{http_code}" https://passbolt.example.com/`
  (esperado `302`).

## Segurança (obrigatório)

- **NUNCA** imprimir no output/chats o conteúdo de `userprivatekey`, `userpassword`, `mfatotptoken` ou
  secrets/notas lidas do cofre.
- Ao inspecionar o config, mostrar só os campos que não são segredo, em vez de tentar esconder os que
  são:
  `grep -iE '^(serveraddress|mfamode|timeout|debug) *=' ~/.config/go-passbolt-cli/go-passbolt-cli.toml`
- Não versionar o TOML nem os `.env` gerados.
- Se o projeto tiver script próprio para gerar o `.env` a partir do cofre, preferi-lo a comandos avulsos.

## Verificação rápida de acesso

```bash
passbolt --version
passbolt list users          # só leitura, não expõe secrets
```

Se `list users` retornar a lista, autenticação OK. O primeiro acesso pode pedir MFA TOTP (interativo).

## Instalação

Passo a passo no runbook, seção 2.1 ([runbook-linux.md](runbook-linux.md)): baixa a versão mais nova, confere o
`checksums.txt` e instala. Cada versão em `https://github.com/passbolt/go-passbolt-cli/releases` traz `.rpm`, `.deb` e
`.tar.gz`, para `amd64` e `arm64`.

## Desinstalação

```bash
sudo rpm -e go-passbolt-cli      # Fedora/RHEL
sudo apt remove go-passbolt-cli  # Debian/Ubuntu
```

⚠️ A desinstalação NÃO remove `~/.config/go-passbolt-cli/` nem `~/.config/passbolt/` — apagar
manualmente apenas se o objetivo for zerar credenciais.

## Configuração de credenciais

- Guia dedicado (fluxo completo, MFA, rotação, troubleshooting): `vault-factory/docs/autenticacao.md`.
- Importar a chave no keyring do GnuPG (para `gopass`/`pass`) sem prompt
  interativo e sem pinentry: `vault-factory/docs/importar-chave-gpg-sem-prompt.md`.

### Opção A — comando `configure`

Fluxo no runbook, seção 4.2 ([runbook-linux.md](runbook-linux.md)): `configure` **sem** `--userPassword`. Ele grava no TOML o endereço e a chave e não pede a passphrase. Depois, preencher `userpassword` com o editor (Opção B), que é o que o `pb` e os agentes precisam, ou deixar vazio e digitá-la a cada comando.

⚠️ Não passar passphrase nem seed TOTP como argumento: aparece no `ps` e no histórico do shell.

### Opção B — editar `~/.config/go-passbolt-cli/go-passbolt-cli.toml`

```toml
serveraddress = 'https://passbolt.example.com'
userpassword = '<senha-da-chave>'
userprivatekey = "-----BEGIN PGP PRIVATE KEY BLOCK-----\n...\n-----END PGP PRIVATE KEY BLOCK-----\n"
```

Manter permissão `chmod 600` no arquivo.

## Comandos úteis

```bash
passbolt list resources                          # listar recursos
passbolt get resource --id "<id>" --json | jq '{name, username, uri}'   # ver um recurso; sem o jq, imprime a senha e a nota
passbolt create resource ...                     # criar recurso
passbolt update resource --id "<id>" --description "<texto>"   # atualizar nota
passbolt list users                              # listar usuários
passbolt exec -- <comando>                       # rodar comando com secrets injetados no env
passbolt verify                                  # validar certificado/setup do servidor
```

⚠️ `create` e `update` só recebem senha e nota por argumento (`--password`, `--description`), que aparece
no `ps` enquanto o comando roda e no histórico do shell. Para valor secreto, preferir a interface web.

## CLI `pb` (find / import / export)

Os scripts da skill são acessados pelo comando `pb` (exposto no PATH via `vault-factory/scripts/init.sh`),
que delega para `scripts/pb.sh` → `pb-find.sh`/`pb-import.sh`/`pb-export.sh`. Só `pb` fica symlinkado
em `~/.local/bin`.

Em `import`/`export`, o identificador aceita **UUID ou um trecho do nome** (case-insensitive, via
`scripts/lib.sh:resolve_resource_id`). Se casar mais de um recurso, lista candidatos no erro e pede
para refinar ou usar UUID.

### `pb find <termo>`

Lista `id + nome` dos recursos cujo nome contenha o termo. Só leitura, nunca expõe secret.

```bash
pb find meu-app
# <resource-id>  MeuApp Dev Env
```

### `pb import <id-ou-nome> <output-path>`

Baixa a nota/descrição de um recurso e grava direto num arquivo, sem nunca imprimir o conteúdo no
terminal. Cria o diretório de destino se preciso, pede confirmação antes de sobrescrever, grava com
`chmod 600`.

```bash
pb import <resource-id> ./src/Projeto.Infra.CrossCutting/.env
pb import "meu-app dev" ./src/Projeto.Infra.CrossCutting/.env
```

### `pb export <id-ou-nome> <input-file>`

Caminho inverso: sobrescreve a nota/descrição de um recurso com o conteúdo de um arquivo local. Pede
confirmação antes de sobrescrever e nunca imprime conteúdo no terminal.

⚠️ O `passbolt` só recebe a nota por argumento (`--description`; não lê de stdin nem de arquivo). Enquanto
ele roda, o conteúdo do arquivo aparece em `ps` para os outros usuários da máquina. O `pb export` avisa
disso antes da confirmação. Em máquina com outros usuários, editar a nota pela interface web.

### Expor o `pb` fora da skill

```bash
~/.config/ai/skills/vault-factory/scripts/init.sh
source ~/.zshrc   # ou abrir novo terminal
```


## Troubleshooting

- `passbolt: command not found` — binário fora do `PATH`; reinstalar ou usar `/usr/local/bin/passbolt`.
- Erro de autenticação/certificado — conferir `serveraddress` no TOML e conectividade
  (`curl -I https://passbolt.example.com`).
- MFA travando em scripts — o modo padrão é interativo; para o não interativo, ver "MFA em
  scripts/automação" em `vault-factory/docs/autenticacao.md`. ⚠️ Não passar passphrase nem seed TOTP como
  argumento: aparece no `ps` e no histórico do shell.
- Primeira configuração em máquina nova — exportar a chave privada no navegador Passbolt
  (Configurações → Chave privada) antes de rodar `configure`.

## Referência no contrato (`vault-read`)

Um segredo do Passbolt é referenciado como `passbolt:<id-ou-nome>`, em que `<id-ou-nome>` é o UUID do recurso ou um trecho do nome (case-insensitive, a mesma regra de `pb import` e `pb export`). Exemplo: `passbolt:<id-do-recurso>`.

O valor do segredo nunca é impresso no chat: a referência aponta para o recurso, e a leitura acontece por `vault-read`, sem exibição do conteúdo.
