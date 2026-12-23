# Instalação e atualização do `specify` CLI

Referência da skill `speckit`. O `specify` é o CLI Python que instala os comandos do Spec Kit no agente
e o esqueleto `.specify/` dentro de um repo. Ele é instalado **uma vez por máquina**; o
`specify init` roda **uma vez por repo**.

As opções mudam entre versões. Antes de usar uma que não está aqui, confira na máquina: `specify --version`,
`specify init --help`, `specify integration list`.

## Pré-requisitos

- Python 3.11+
- `uv` (recomendado) ou `pipx`
- Git, só para instalar de `git+https://` ou usar a extensão `git` do Spec Kit
- Linux, macOS ou Windows (no Windows, PowerShell 7 para os scripts `.ps1`; o 5.1 do sistema não basta)

## Instalar o CLI (uma vez por máquina)

```bash
# via PyPI (mais simples)
uv tool install specify-cli

# ou fixando uma release do repo
uv tool install specify-cli --from git+https://github.com/github/spec-kit.git@vX.Y.Z
```

Substitua `vX.Y.Z` por uma tag real (mantendo o `v`).

### Windows (PowerShell)

`uv` ainda não instalado:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
uv tool install specify-cli
```

Depois de instalar, `specify` fica em `%USERPROFILE%\.local\bin`. Se o comando não for encontrado,
o diretório não está no PATH:

```powershell
uv tool update-shell     # adiciona ao PATH do usuário
# feche e reabra o terminal
```

Verificação:

```powershell
specify version
```

Sem PowerShell 7 (`pwsh --version`), instale com `winget install --id Microsoft.PowerShell --source winget` ou
use os scripts em Python: `--script py` no `specify init`.

## Inicializar um repo (uma vez por repo)

```bash
# repo existente, integração Claude Code (com o working tree limpo, para revisar o diff)
specify init --here --force --integration claude

# criar projeto novo
specify init meu-projeto --integration claude
cd meu-projeto
```

Flags relevantes:

| Flag | Efeito |
|---|---|
| `--here` | inicializa no diretório atual em vez de criar um novo |
| `--integration <chave>` | `claude`, `codex`, `gemini`, ...: define onde os comandos são instalados e como são chamados |
| `--force` | aceita diretório não vazio sem perguntar; sobrescreve só arquivos do próprio Spec Kit |
| `--non-interactive` | nunca pergunta; sem `--integration`, usa o Copilot |
| `--ignore-agent-tools` | pula a checagem do CLI do agente (o init para se `claude` não estiver no PATH) |
| `--script sh\|ps\|py` | tipo dos scripts em `.specify/scripts/` |
| `--extension <nome>` | já instala uma extensão, como `git` (branch por feature) ou `github` (issues); pode repetir |

O que aparece depois do init: `.specify/` e a pasta do agente (tabela "Como chamar em cada agente" do
`SKILL.md`). Os arquivos vêm embutidos no CLI, sem baixar nada. O init não mexe em `README.md`, `AGENTS.md`,
`CLAUDE.md`, `.gitignore` nem `specs/`, e não cria repositório git nem branch. As pastas `specs/NNN-*/` surgem
conforme as features forem criadas.

**Os comandos podem não aparecer na sessão que já estava aberta.** Depois do `init`, reiniciar a sessão do
agente antes do primeiro (`/speckit-constitution` no Claude Code).

## Atualizar

Primeiro o CLI, uma vez por máquina:

```bash
specify version                      # versão instalada
specify self check                   # compara com a última release, sem mudar nada
specify self upgrade --dry-run       # mostra o que faria; sem --dry-run, atualiza na hora
```

O `self upgrade` atende instalação por `uv tool` ou `pipx` e reinstala a partir da release do GitHub
(`--tag vX.Y.Z` fixa uma). No Windows com `uv`, ele só mostra o comando para você rodar. Para continuar no PyPI,
ou se o CLI for antigo e não tiver `self`, use `uv tool install --force specify-cli`: sem `--force`, o `uv`
mantém a versão que já está instalada.

Depois os arquivos de cada repo, com o working tree limpo:

```bash
specify integration status           # integrações instaladas e arquivos do Spec Kit editados à mão
specify integration upgrade claude   # uma vez por integração instalada
specify extension update             # se houver extensão
```

O `integration upgrade` preserva `constitution.md`, `specs/` e template editado, e para quando acha comando
editado à mão. Com `--force` ele segue e sobrescreve comando e template.

Se o repo foi iniciado com um CLI antigo e não tem `.specify/integration.json`, o upgrade responde que a
integração não está instalada. Rode de novo `specify init --here --force --integration claude`: preserva a
`constitution.md` e `specs/`, sobrescreve os templates e deixa os comandos antigos no lugar. No Claude Code,
apague `.claude/commands/speckit.*.md` depois, senão o `/speckit.plan` antigo continua ao lado do
`/speckit-plan` novo.

Customizações do projeto devem morar em `.specify/templates/overrides/`, que tem prioridade sobre os templates
core e sobrevive aos dois caminhos.

Ordem de resolução dos templates, da maior para a menor prioridade:

1. `.specify/templates/overrides/` (projeto)
2. `.specify/presets/<preset>/templates/`
3. `.specify/extensions/<extensão>/templates/`
4. `.specify/templates/` (core do Spec Kit)

## Troubleshooting

| Sintoma | Causa provável | Ação |
|---|---|---|
| `specify: command not found` após instalar | `~/.local/bin` (ou `%USERPROFILE%\.local\bin`) fora do PATH | `uv tool update-shell` e reabrir o terminal |
| `/speckit.plan` não existe no Claude Code | os comandos viraram skills, com hífen | chamar `/speckit-plan` |
| nenhum comando do Spec Kit aparece | sessão anterior ao `init` | reiniciar a sessão do agente |
| `init` recusa o diretório | diretório não vazio | `--force` |
| `init` trava esperando input | picker interativo de agente | passar `--integration claude --non-interactive` |
| `init` diz que o CLI do agente não foi encontrado | `claude` (ou outro) fora do PATH | instalar o agente ou passar `--ignore-agent-tools` |
| `No such option: --ai`, `--no-git` ou `--branch-numbering` | opções de versões antigas | `--integration <chave>` no lugar de `--ai`; as outras saíram, porque o init não mexe mais no git |
| `No such option: --integration`, `--non-interactive` ou `self` não existe | CLI antigo | atualizar o CLI (seção "Atualizar") |
| `Feature directory not found` ao rodar um comando | worktree ou clone sem `.specify/feature.json` | definir `SPECIFY_FEATURE_DIRECTORY=specs/NNN-nome` |
| customização de template sumiu após `init --force` | editou `.specify/templates/` direto | mover para `.specify/templates/overrides/` |
