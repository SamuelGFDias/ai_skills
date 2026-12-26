# AGENTS.md — AI Skills (Claude Code / Kilo)

Este repositório é a fonte de **skills compartilhadas** dos agentes de IA (Claude Code e Kilo). Ao
trabalhar aqui, siga estas regras para manter o ambiente sem ruído e sem débitos de limpeza.

## Contexto de integração

- **Fonte real:** `~/.config/ai/skills` (este repo, git versionado).
- **Claude Code:** lê de `~/.claude/skills/<nome>` — no Linux/macOS/WSL é **symlink** para a skill
  neste repo; no Windows/Git Bash é **cópia** fiel (ver "Armadilhas no Windows" abaixo pra saber
  por quê). Toda skill nova ou alterada exige rodar o sync (ver "Sincronização" abaixo) para
  recriar o destino; sem isso o Claude Code continua vendo a versão antiga — no modo cópia sempre,
  no modo symlink só quando a skill é renomeada/removida (o conteúdo de uma skill existente já
  propaga sozinho via `git pull`, sem precisar de sync). Os subagentes do `arquiteto` são
  instalados por outro script — mesma seção.
- **Kilo:** lê via `skills.paths` em `~/.config/kilo/kilo.jsonc` → `~/.config/ai/skills`
  (pega automaticamente todo diretório com `SKILL.md`, direto da fonte — sem cópia). O sync com
  alvo `kilo` só garante que esse caminho está configurado; é idempotente e normalmente roda uma
  vez só.
- **Remote:** GitHub `SamuelGFDias/ai_skills`, **público**. O que entra aqui fica visível para qualquer pessoa, e
  o histórico guarda o que for apagado depois: vale a regra 8. Para clonar, basta o endereço HTTPS; para
  publicar, `git@github.com:SamuelGFDias/ai_skills.git`.
- **Codex:** lê skills de `$HOME/.agents/skills/<nome>` (symlink/cópia, mecanismo nativo de skills
  do Codex CLI) — populado por `bin/sync-skills.sh codex` / `bin/sync-skills.ps1 -Cli codex`.
- **Gemini CLI / Antigravity (`agy`):** descobre skills via *extension* em
  `~/.gemini/extensions/ai-skills/skills/<nome>` e via config em `~/.gemini/config/skills/`,
  mantidos por `bin/sync-skills.sh gemini` / `bin/sync-skills.ps1 -Cli gemini`. Detectado no
  `install.sh` via comando `gemini` ou `agy`.
- **opencode:** não tem destino próprio de skills — lê `~/.claude/skills` nativamente (compat
  documentada com Claude Code). Basta o alvo `claude` do sync já estar em dia; não precisa do
  binário `claude` instalado.

## Sincronização

Duas coisas independentes precisam ser sincronizadas — alterar uma não sincroniza a outra:

| O quê | Fonte | Destino | Script |
|---|---|---|---|
| **Skills** (`<nome>/SKILL.md`) | este repo | `~/.claude/skills/<nome>` (symlink no Linux/macOS/WSL, cópia no Windows) | `bin/sync-skills.sh` / `bin/sync-skills.ps1` |
| **Subagentes do `arquiteto`** | `arquiteto/roles/` + `arquiteto/cli/<cli>/models.json` | `~/.claude/agents/`, `~/.config/kilo/agent/`, `~/.codex/agents/`, `~/.gemini/agents/`, `~/.gemini/config/agents/` (Antigravity), `~/.config/opencode/agent/` | `arquiteto/bin/build-agents.py` → `arquiteto/bin/sync-agents.sh` |

`bin/install.sh` / `bin/install.ps1` cobrem as duas linhas da tabela de uma vez só, para cada CLI
detectado na máquina — ver "Caminho recomendado" logo abaixo.

### Caminho recomendado: install.sh / install.ps1

`bin/install.sh` (bash/WSL/Git Bash) e `bin/install.ps1` (PowerShell) detectam quais CLIs de IA
suportados (`claude`, `kilo`, `codex`, `gemini`/`agy`, `opencode`) estão instalados nesta máquina (via
`command -v`/`Get-Command`) e rodam automaticamente, para cada um, o `sync-skills` + `sync-agents`
correspondentes — inclusive para `codex` e `gemini` (e Antigravity `agy`), que antes exigiam passos manuais, e para
`opencode`, que só lê skills (via compat nativa com `~/.claude/skills`) e ganha DeepSeek como
modelo default se ainda não tiver nenhum configurado. Idempotente, pode rodar quantas vezes quiser.
Aceita `--dry-run`/`-DryRun` para só mostrar o que faria.

```bash
cd ~/.config/ai/skills
bin/install.sh              # ou --dry-run para só ver o que faria
```

```powershell
cd $HOME\.config\ai\skills
pwsh bin/install.ps1        # ou -DryRun para só ver o que faria
```

`install.sh`/`install.ps1` NÃO regeneram `arquiteto/dist/` (isso continua manual, passo de
manutenção do repo — ver "Quando rodar o quê" abaixo) e não instalam dependências de skills
individuais (jq, glab, oc etc.).

### Rotina diária (cron): `git pull` + re-sync

`bin/update-daily.sh` faz `git pull --ff-only` em todos os remotes do repo e, **só quando algum
remote trouxe commits novos**, roda `bin/install.sh` para propagar skills/subagentes/instruções
globais. Cada execução deixa um log.

```bash
cd ~/.config/ai/skills
bin/install.sh                                        # instala tudo, sem mexer no cron (a rotina é opt-in)
bin/install.sh --schedule --time 07:30 --days 1-5     # registra a rotina (cron), em outra hora/dias
bin/install.sh --schedule                            # registra a rotina (cron 09:00, todos os dias)
bin/install.sh --status                               # log + entrada de cron atual + estado do repo
bin/install.sh --uninstall                            # remove a entrada do cron
```

Configuração (variáveis de ambiente, lidas por `install.sh` e `update-daily.sh`; as flags valem nos dois, menos `--no-sync`,
que é só do `update-daily.sh`):

| Variável | Flags | Efeito | Default |
|---|---|---|---|
| `AI_SKILLS_UPDATE_TIME` | `--time HH:MM` | hora do cron (`0:00`–`23:59`) | `09:00` |
| `AI_SKILLS_UPDATE_DAYS` | `--days` | dias do cron: `*` ou `0`–`6` (0=dom), `1-5`, `1,3,5` | `*` |
| `AI_SKILLS_UPDATE_SYNC` | `--no-sync` / `-NoSync` | `0` = não roda `install.sh` após o pull | `1` |
| `AI_SKILLS_UPDATE_NICEIONICE` | — | `0` = não prefixa `nice -n 10 ionice -c3` | `1` |
| `AI_SKILLS_LOG_DIR` | — | pasta do log | `~/.local/state/ai-skills` |
| `AI_SKILLS_LOG_MAX_BYTES` | — | tamanho que dispara rotação (1 geração `.1`) | `1048576` |

Como a entrada do cron é gerada (Linux/WSL):

```cron
0 9 * * * cd /caminho/absoluto/do/repo && nice -n 10 ionice -c3 bash /caminho/absoluto/do/repo/bin/update-daily.sh # ai-skills update-daily
```

A entrada criada antes de 2026-12-23 começa com `nice -n 10 ionice -c3 cd` e nunca rodou. Para corrigir, rode
`bin/install.sh --schedule` de novo.

- A entrada é **única** e marcada com `# ai-skills update-daily`: reinstalar substitui, nunca
  duplica, e o resto do crontab do usuário fica intacto.
- O `cd` + caminho absoluto existem porque o cron roda sem login shell; o script fixa `LANG` para o
  log não misturar idiomas.
- Nunca commita nem faz merge/rebase: se o histórico divergir ou houver alteração local em conflito,
  o `pull --ff-only` aborta, o log registra e a execução sai com código 1 sem tocar no working tree.
- Sem terminal, nada é interativo: o `sync-global-config.sh` não pergunta e não altera arquivo
  enquanto algum snippet estiver sem escolha (o log mostra o aviso).
- Log: `bin/update-daily.sh --status` mostra o fim do arquivo; o caminho aparece no topo da saída.

No **Windows** não há cron de usuário: `pwsh bin\install.ps1 -Time 07:30 -Days 1-5` mantém uma
tarefa única `ai-skills update-daily` no Agendador de Tarefas (`-Status`, `-Uninstall`,
`-NoSchedule`, `-NoSync` são os equivalentes), com o mesmo log em `%LOCALAPPDATA%\ai-skills\`.
No Git Bash sem cron, agende `bash bin/update-daily.sh` como achar melhor ou simplesmente não use `--schedule`.

A sequência abaixo é o que o `install.sh`/`.ps1` roda por baixo dos panos, útil para rodar um
passo isolado ou entender exatamente o que aconteceu:

### Sequência completa (manual)

bash / WSL / **Git Bash (MINGW64)**:

```bash
cd ~/.config/ai/skills
python3 arquiteto/bin/build-agents.py --check   # exit 0 = dist/ em dia; exit 2 = rode com 'all' e commite dist/
bin/sync-skills.sh claude                       # sem argumento: claude, kilo, codex e gemini
arquiteto/bin/sync-agents.sh claude             # sem argumento: os seis. O caminho é arquiteto/bin/, NÃO bin/
```

PowerShell:

```powershell
cd $HOME\.config\ai\skills
python3 arquiteto\bin\build-agents.py --check
bin\sync-skills.ps1 -Cli claude
bash arquiteto/bin/sync-agents.sh              # barras normais aqui: o argumento é lido pelo bash
```

### Instruções globais do agente (`global.md`)

Uma skill pode ter um `global.md` na sua pasta (e há snippets avulsos em `bin/global/*.md`) com a
instrução curta que o agente deve ter **em toda sessão** para saber quando chamar a skill. A
primeira linha pode ser `<!-- desc: texto -->`, usada na pergunta de seleção.

`bin/sync-global-config.sh` (chamado pelo `install.sh`) mantém isso no diretório global de cada
agente. Você escolhe quais snippets ligar: a pergunta é interativa na primeira vez e a escolha fica
em `~/.config/ai/skills-global.conf` (por máquina, fora do repo). Use `--list` para ver o estado e
`--choose` para refazer a escolha.

- **claude e gemini** importam arquivo: o conteúdo vai para `<dir-global>/ai-skills.md` e o
  `CLAUDE.md`/`GEMINI.md` ganha só um bloco com `@ai-skills.md`.
- **codex e opencode** não importam arquivo (conferido na documentação de cada um): o conteúdo vai
  inline, num bloco `ai-skills:global` no `AGENTS.md`.
- O resto do arquivo do usuário nunca é tocado. Se um bloco perdeu a linha `END`, o script avisa e não altera o
  arquivo, porque não dá para saber onde o bloco acaba. Enquanto algum snippet estiver sem escolha, o script
  não altera nada. Sem terminal ele não pergunta. Com `--yes` (também repassado pelo `install.sh --yes`)
  ele não pergunta e o snippet sem escolha entra ligado (padrão S); escolhas já salvas não mudam.

### Quando rodar o quê

- Mexeu só num `SKILL.md` (ou criou skill nova): basta `sync-skills`.
- Mexeu em `arquiteto/roles/` ou em `arquiteto/cli/<cli>/models.json`: rode `build-agents.py all`,
  **commite o `dist/` gerado**, e então `sync-agents.sh`.
- Tipo de subagente novo ou alterado **só aparece numa sessão nova do CLI** — o mesmo vale para
  skill nova.

### Armadilhas no Windows

- **Git Bash não é PowerShell nem WSL.** Use barras normais: `\` é escape no bash e cola os
  caminhos em silêncio (`~/.config\ai\skills` vira `.configaiskills`, e o `cd` falha).
- **`sync-skills.ps1` é só PowerShell; `sync-agents.sh` é só bash.** Não há par no outro shell —
  no Git Bash use os dois `.sh`; no PowerShell chame o segundo via `bash`.
- **`ln -s` no Git Bash não cria symlink por padrão.** Sem Developer Mode do Windows o MSYS copia o
  arquivo: o agente funciona, mas perde-se a propriedade de "`git pull` propaga sozinho" — é preciso
  rodar `sync-agents.sh` a cada mudança em `dist/`. Para symlink de verdade:
  `export MSYS=winsymlinks:nativestrict` com Developer Mode ligado.
- **Por isso `sync-skills.sh` copia em vez de linkar no Windows.** O script detecta a plataforma via
  `uname -s` (`MINGW*`/`MSYS*`/`CYGWIN*` → cópia; qualquer outra, incluindo Linux/macOS/WSL →
  symlink) e escolhe o modo sozinho — não precisa configurar nada. Pra forçar um modo específico
  (ex.: testar o caminho "Windows" a partir do Linux), defina `FORCE_LINK_MODE=copy` ou
  `FORCE_LINK_MODE=symlink` antes de chamar o script.
- **O sync só apaga o que ele criou** (vale também no Linux): o link para a pasta de mesmo nome deste repo ou a cópia
  cujo arquivo `.ai-skills-sync` traz o nome da pasta. O resto fica, com aviso. Se tiver o nome de uma skill daqui, vai
  para `skills-reserva/`, ao lado de `skills/`. Cópia feita antes de esse arquivo existir cai na mesma regra: na
  primeira execução ela vai para a reserva, e a que já saiu do repo fica em `skills/`. Confira e apague à mão.
- **O `sync-agents.sh` segue a mesma regra com os agentes:** apaga só o link para `arquiteto/dist/` e a cópia de uma versão
  que está no git deste repo. Outro arquivo com o nome de um papel vai para uma pasta `-reserva`, ao lado da pasta de
  agentes, com aviso.

## Estrutura de diretórios

- Cada skill é um diretório com `SKILL.md` obrigatório + opcionalmente `scripts/`, `docs/`, `agents/`.
- `providers/` — **referência** de plataformas (autenticação, comandos, armadilhas), com marcador no lugar de
  host, usuário e credencial. **Não** é skill (não tem `SKILL.md`); as factories apontam para cá.
- `backend-wiki-skills/` — **modelo** de skills de backend .NET (roteador `AGENTS.md` +
  `.agents/skills/`) para copiar para dentro de um repositório de backend. **Não** é skill deste
  repo e não é carregado daqui; o `validate-skills.sh` só procura segredo e valor de máquina nele.
- `bin/sync-skills.sh` / `bin/sync-skills.ps1` — recria o destino em `~/.claude/skills` (symlink no
  Linux/macOS/WSL via `.sh`; cópia no Windows, seja via `.sh` no Git Bash ou via `.ps1`), idem para Codex e
  Gemini, e garante a config do Kilo. Um alvo só: `claude`, `kilo`, `codex` ou `gemini`; sem argumento, os quatro.
- `bin/install.sh` / `bin/install.ps1` — detecta quais CLIs (`claude`, `kilo`, `codex`, `gemini`,
  `opencode`) estão instalados na máquina e roda `sync-skills` + `sync-agents` para cada um
  automaticamente (ver "Caminho recomendado" em "Sincronização").
- `arquiteto/bin/build-agents.py` — gera `arquiteto/dist/<cli>/` a partir de `roles/` + `models.json`
  (`<cli>` ou `all`; `--check` valida drift). `arquiteto/bin/sync-agents.sh` — instala o `dist/` no diretório de cada CLI.
- Diretório sem `SKILL.md` na raiz é **ruído** — não é carregado por nenhum agente e deve ser
  evitado (ou é provider, ou está no lugar errado).

## Regras ao criar/editar skills

1. Frontmatter obrigatório: `name` (kebab-case) + `description` (com gatilhos de ativação).
2. Primeira linha do corpo: `**Tipo:** internal` (segue as convenções de trabalho do dono, sem depender de nada privado) ou
   `**Tipo:** open-source` (procedimento genérico). Os dois ficam públicos: o tipo não libera dado.
3. Seção "Quando executar" — quando o agente deve carregar esta skill.
4. `SKILL.md` enxuto (legível em uma passada). Código/detalhe longo → `docs/` referenciado por caminho.
5. Detalhes de plataforma → `providers/<plataforma>/arquivos.md`, nunca no `SKILL.md` da factory.
6. Nunca versionar segredo (senha, token, chave). Segredos vivem em vaults — ver `vault-factory`. Segredo que
   chegou ao GitHub está exposto: troque a credencial primeiro, porque apagar do arquivo não resolve
   (`vault-factory/docs/segredo-exposto.md`).
7. Nunca adicionar rodapé de atribuição de IA em commits/PRs (`Co-Authored-By`, "Generated with ...") nem link
   de sessão (`Claude-Session:`). A mensagem termina no conteúdo escrito.
8. **O repo é público: a skill traz o procedimento e como descobrir cada valor; o valor fica fora.** Não entram:
   - dado de uma máquina: hostname, tailnet, IP, nome de dispositivo, porta, versão fixa, pasta pessoal, arquivo
     de configuração do shell do usuário, referência `op://` real, log de validação com dados da máquina;
   - nome de pessoa, empresa, cliente ou projeto interno, nem detalhes que, juntos, identifiquem um deles;
   - prompt, resposta, id ou caminho de sessão.

   Use marcadores `<...>` com uma tabela "como descobrir". O valor de cada máquina fica nela, em configuração
   local fora do repo (ex.: `~/.config/ai/refs.env`), e não em `providers/`, que é igualmente público. O
   `validate-skills.sh` recusa pasta pessoal, `op://` real e nome de tailnet em qualquer arquivo de texto; hostname, IP e
   nome de pessoa, empresa ou projeto só a leitura pega.
9. **Aqui só entra conhecimento geral ou ferramenta pública usada de forma genérica.** Skill de ferramenta criada pelo dono,
   ou do ambiente dele, fica num repositório privado de skills, com instalador próprio. Skill que só serve a um cliente ou a
   um projeto fica no repositório do
   projeto, com um link em `~/.claude/skills/<nome>`, ou numa pasta de verdade nesse diretório. Use um nome que não
   exista neste repo: com nome repetido, o sync instala a daqui e guarda a sua em `~/.claude/skills-reserva/`.
10. **O que veio de fora entra com a origem.** Vale para skill, trecho de texto, script, dado, ícone e foto. No topo do
    `SKILL.md`, a linha `> Origem:` com autor, endereço, commit, licença e o que mudou. No `THIRD_PARTY_NOTICES.md`,
    uma seção com a linha de copyright e o texto que a licença exige. Leia a licença na fonte antes de copiar. Conteúdo
    sem licença, de colega ou de empresa só entra com autorização.

## Arquitetura factory + provider

Skills com workflow genérico + plataforma específica são divididas em:

- **Factory** (`*-factory/`): fluxo reutilizável (ex.: `issue-factory`, `nuget-factory`,
  `vault-factory`, `commiter`).
- **Provider** (`providers/<plataforma>/arquivos.md`): comandos concretos.

Relação atual: `issue-factory`→github (em `issue-factory/providers/`), `nuget-factory`→nexus,
`vault-factory`→1password+passbolt+pass-gopass+vault.

- Skills consumidoras leem segredo por referência com esquema via `vault-read`; não nomeiam um cofre
  específico (comandos de cofre ficam em `providers/` e `vault-factory/`). O `validate-skills.sh` avisa
  quando encontra comando de cofre pessoal fora desses lugares.
- Todo provider de infraestrutura que exige instalação de CLI deve ter `providers/<nome>/runbook-linux.md`
  com as mesmas seções do runbook do 1Password.

## Validação antes de commit

```bash
bin/validate-skills.sh --full       # o repo inteiro e o sync em --dry-run
git status --short; git diff HEAD   # arquivo novo não aparece no diff: leia-o inteiro
```

O validador cobre a forma da skill (frontmatter, `**Tipo:**`, caminho `~/.claude/skills`, sintaxe de `.py` e
`.sh`), segredo em texto claro e valor de uma máquina, e mostra só `arquivo:linha`, nunca o valor. Segredo ele só
reconhece pela forma: campo de senha, token ou chave com valor, `Bearer`, senha em URL e chave privada. Em código
(`.sh`, `.py`, `.js`...) isso é só aviso, que você tem de ler. Senha solta numa frase passa, e imagem ele não lê.

O diff é leitura mesmo: procure, como quem é de fora, nome de pessoa, empresa, cliente, projeto ou host, que nenhum
script daqui reconhece. O GitHub recusa push com segredo de formato conhecido, mas não reconhece senha comum.

Para commitar uma skill, use `bin/commit-skill.sh <skill> -m "<descrição>"`: é dry-run por padrão, `--yes`
commita e `--push` publica. `bin/install-hooks.sh` é opcional por máquina e ativa `.githooks/` (valida o que está
staged e bloqueia atribuição de IA e link de sessão na mensagem). Essas ferramentas são só bash, sem par `.ps1`.

Mudou algo em `bin/`, em `.githooks/` ou o `sync-agents.sh`: rode os testes de `bin/tests/` (`bash bin/tests/<arquivo>`).
Eles usam um HOME temporário. O `test-sync-skills.sh` testa o `sync-skills.ps1` também, quando há `pwsh`.

Skill com pasta `tests/`: rode os testes dela (`bash <skill>/tests/<arquivo>`; na `wikijs`,
`node --test wikijs/tests/lib.test.js`). O `init.sh` de `azuredevops-api`, `keycloak-api` e `nuget-factory` é o mesmo
arquivo, e o da `vault-factory` só tem um trecho a mais (o do `vault-read`): mudou um, mude os outros e rode
`bash keycloak-api/tests/test-init.sh`.

## Padrão de commit

- Mensagem curta e descritiva, sem trailer de coautoria (ver regra 7 acima).
- A mensagem do commit, o nome da branch e o texto do PR também são públicos: vale a regra 8. Abrir o PR já
  publica: o GitHub guarda os commits dele mesmo com o PR fechado e a branch apagada.
- Ao alterar um skill, atualizar o `README.md` se a lista de skills mudar.

## Skills-chave para consulta

- `arquiteto` — orquestração híbrida: executa direto o que é pequeno e delega a subagentes graduados (modelo/esforço) quando paga.
- `task-observer` — observação de oportunidades de melhoria das skills. Só sob demanda, com
  `/task-observer` (invocação automática desligada para economizar contexto).
- `vault-factory` — leitura de secrets sem expor no chat/histórico.
- `speckit` — Spec-Driven Development (GitHub Spec Kit): qual comando `/speckit.*` rodar a partir do
  estado dos artefatos. Consumida pelo subagente `speckit-master` do `arquiteto`.
