# AI Skills

Repositório público de **skills reutilizáveis para agentes de IA** (Claude Code e Kilo), organizadas por
domínio. Cada skill é um diretório com `SKILL.md` (obrigatório) e, quando aplicável, `scripts/` e
`docs/`.

## Instalação

Não precisa de conta no GitHub nem de chave:

```bash
git clone https://github.com/SamuelGFDias/ai_skills.git ~/.config/ai/skills
cd ~/.config/ai/skills
bin/install.sh --dry-run   # mostra o que faria
bin/install.sh             # liga as skills nos CLIs encontrados na máquina
```

No Windows, `pwsh bin/install.ps1 -DryRun` e depois sem o `-DryRun`. O que o instalador muda está em
`AGENTS.md`, seção "Sincronização".

No macOS, o instalador roda no bash que vem no sistema (3.2), mas os comandos de `azuredevops-api`, `keycloak-api`,
`nuget-factory` e `vault-factory` pedem o bash 4 ou mais novo: `brew install bash`.

Skill ou agente seu com o mesmo nome de um daqui não é apagado: vai para `skills-reserva/` ou `agents-reserva/`, ao lado da
pasta de origem, e a versão daqui entra no lugar. O `--dry-run` avisa antes.

Algumas skills dependem de uma ferramenta que está em repositório privado e não funcionam sem ela:
`home-assistant` (`hactl`), `dns-bloqueio` (`agh`), `roteador-mercusys` (`mercusysctl`),
`registrobr-dns` (`regbr`) e `ramguard`.

## Estrutura

```text
ai_skills/
├── AGENTS.md                  # arquitetura do ambiente (leia ao trabalhar neste repo)
├── bin/install.sh             # instala tudo que as skills precisam nos CLIs instalados na
│                               # máquina — claude/kilo/codex/gemini/opencode (Linux/macOS/WSL)
├── bin/install.ps1            # idem, para Windows
├── bin/update-daily.sh        # rotina diária: git pull + install.sh se mudou, com log (--install em cron)
├── bin/update-daily.ps1       # idem, para Windows (Agendador de Tarefas)
├── bin/sync-skills.sh         # (re)cria as skills em claude/kilo/codex/gemini (Linux/macOS/WSL)
├── bin/sync-skills.ps1        # idem, para Windows
├── bin/validate-skills.sh     # valida skills (SKILL.md, frontmatter, Tipo, py/sh, README) e procura segredo e valor de
│                               # máquina no repo; --staged/--full (só bash)
├── bin/commit-skill.sh        # commit de uma skill com validação; dry-run por padrão, --yes e --push (só bash)
├── bin/install-hooks.sh       # ativa .githooks/ neste clone, opcional por máquina (só bash)
├── bin/tests/                 # testes do validador, do sync e do instalador: bash bin/tests/<arquivo>
├── .githooks/                 # pre-commit (valida o que está staged) e commit-msg (bloqueia atribuição de IA)
├── providers/                 # referência de plataformas (NÃO é skill carregável)
│   ├── nexus/arquivos.md      # Nexus: autenticação, TFM bug, armadilhas
│   ├── 1password/arquivos.md  # 1Password: op, service account (+ runbook-linux.md)
│   ├── passbolt/arquivos.md   # Passbolt: CLI, pb find/import/export (+ runbook-linux.md)
│   ├── pass-gopass/arquivos.md# pass/gopass: cofre local GPG (+ runbook-linux.md)
│   └── vault/arquivos.md      # HashiCorp Vault (KV v2): nomes de chaves, ExternalSecret/ArgoCD (+ runbook-linux.md)
├── THIRD_PARTY_NOTICES.md     # origem e licença de cada skill que veio de terceiros
├── adequar-repo-opensource/   # deixar repo pronto para open source: docs, CI, release por tag, instaladores de uma linha
├── angular-developer/         # Angular: signals, forms, DI, rotas, SSR, testes (referências em references/) [ECC]
├── api-design/                # design de API REST: recursos, status, paginação, erros, versionamento [ECC]
├── architecture-decision-records/ # ADRs numerados em docs/adr/ [ECC]
├── arquiteto/                 # orquestração híbrida: executa direto o pequeno, delega a subagentes quando paga
│                              # (claude/kilo/codex/gemini/antigravity/opencode)
├── atividade-factory/         # commits → issues por funcionalidade (GitLab)
├── audit-log/                 # biblioteca AuditLog (NuGet)
├── azuredevops-api/            # work items + export de wiki Azure DevOps (CLI ado)
├── backend-wiki-skills/       # roteador das skills de backend .NET
├── bash-scripting-pitfalls/   # armadilhas de bash (source, set -e)
├── claude-guard-hooks/        # hooks PreToolUse: bloqueia atribuição de IA, --no-verify, vazamento de segredo; confirma comando destrutivo
├── claude-md/                 # criar, auditar e enxugar CLAUDE.md pelas recomendações da Anthropic
├── claude-mem-project-exclusion/ # excluir pasta e apagar memórias do plugin claude-mem
├── codebase-onboarding/       # guia de onboarding e CLAUDE.md/AGENTS.md inicial de um repo [ECC]
├── commiter/                  # workflow genérico de commit + push
├── configurar-video-jogos/    # GPU NVIDIA/PRIME e jogos da Steam (Flatpak)
├── context-budget/            # auditoria do consumo de contexto (skills, agentes, MCP, regras) [ECC]
├── csharp-testing/            # testes C#/.NET genéricos: xUnit, FluentAssertions, mocks [ECC]
├── database-migrations/       # migrations seguras e reversíveis, expand-contract, backfill em lotes [ECC]
├── decisoes-com-usuario/      # decisões do usuário via grilling + AskUserQuestion (ou equivalente do agente)
├── dependency-upgrade-spike/  # decidir upgrade de dependência sem confiar no changelog
├── design-taste-frontend/     # tasteskill: kit anti-slop para sites de empresa (assets, dealers, verificador e gate em Chrome) [taste-skill]
├── dns-bloqueio/              # DNS da casa com bloqueio de anúncios (AdGuard Home + HaGeZi) pelo CLI agh: liberar, bloquear, log, diagnóstico
├── dotnet-backend-architecture/  # padrão arquitetural .NET backend
├── dotnet-patterns/           # idioma C#/.NET: DI, async, nulabilidade, convenções [ECC]
├── dotnet-project-rename/     # renomear projeto .NET sem quebrar o build
├── frontend-design/           # direção de design visual distinto: tipografia, layout, texto, sem cara de template [Anthropic]
├── grilling/                  # grill do usuário sobre plano/decisão/ideia [Matt Pocock]
├── hangfire-setup/            # Hangfire: abstrações + implementação (código em docs/)
├── headroom/                  # headroom (proxy de contexto)
├── healthcare-phi-compliance/ # padrões técnicos de proteção de dado de saúde [ECC]
├── home-assistant/            # Home Assistant pelo CLI hactl: luzes, ar, painéis, cartões de terceiros, ajudantes, Energia, HTTP/PWA, backup
├── instalacao-appimage-linux/ # instalar AppImage (ícone, atalho, dock GNOME) + scripts/install.sh
├── issue-factory/             # workflow genérico de issues (+ providers/github)
├── kde-plasma-widgets/        # widgets e itens de painel do Plasma 6 (QML): modelo, scripts e armadilhas
├── keycloak-api/              # Admin REST API Keycloak (CLI kc)
├── lgpd/                      # LGPD na prática de desenvolvimento: dado de saúde, logs, retenção, incidente
├── nuget-factory/             # workflow genérico de pacotes NuGet (+ providers/nexus)
├── portfolio-conteudo/       # conteúdo de site de portfolio por API: projetos, textos, imagens, com backup (CLI portfolio.sh)
├── ramguard/                  # operação do ramguard (encerra processo pesado com RAM alta)
├── registrobr-dns/            # domínios .br do Registro.br: zona DNS, NS, expiração (CLI regbr)
├── roteador-mercusys/         # roteador Mercusys pelo CLI mercusysctl: reservas DHCP, get/set/op de qualquer campo, backup, mapeamento
├── replatforms/               # migração Delphi 7 → .NET + Angular (prompt em docs/)
├── search-first/              # pesquisar fora antes de construir: relatório com fontes [shimo4228]
├── security-audit/            # auditoria de segurança white-box com verificação independente e relatório [Cloudflare]
├── security-review/           # checklist de segurança (OWASP), regra de evidência e varredura de dependências [ECC]
├── speckit/                   # Spec-Driven Development com GitHub Spec Kit (comandos + instalação em docs/)
├── sql-data-cleanup/          # scripts SQL de dedupe/limpeza decididos por evidência
├── t3-code-acesso-remoto/     # T3 Code: serviço em background, desktop em outro home, acesso mobile via Tailscale (docs/)
├── t3-code-orquestracao/      # T3 Code por dentro da thread: delegar a outro provider, papéis do arquiteto, threads/worktree, outra máquina, clonar pelo nome
├── tailscale-exit-node-subrede/ # Tailscale: exit node + subrota + ACL para alcançar a LAN do servidor; diagnóstico de DNS interno e timeouts
├── ui-ux-pro-max/             # base pesquisável de UI/UX: estilos, paletas, tipografia, padrões por stack (scripts Python) [UI UX Pro Max]
├── task-observer/             # observação de skills, sob demanda (/task-observer) [rebelytics]
├── tdd-first/                 # TDD: primeiro movimento por tipo de operação, runner, evidência RED/GREEN
├── vault-factory/             # abstração de cofres de secrets (vault-read como interface; providers 1password, passbolt, pass-gopass, vault)
├── verification-loop/         # verificação em seis fases antes de PR [ECC]
├── webpush-vapid-factory/     # Web Push VAPID (Angular + .NET)
├── wikijs/                    # Wiki.js (GraphQL): ler, buscar, mover, atualizar e substituir páginas
└── windows-audio-mic/         # diagnosticar/corrigir microfone no Windows (mudo/padrão)
```

## Arquitetura: factory + provider

Skills que misturam **workflow genérico** e **detalhes de plataforma** são divididas:

- **Factory** (`*-factory`): o fluxo reutilizável, independente da tecnologia (ex.: `issue-factory`).
- **Provider** (`providers/<plataforma>/arquivos.md`): os comandos da plataforma, com marcador no lugar
  de host, usuário e credencial (ex.: `providers/nexus/arquivos.md`). Arquivos de provider **não têm
  `SKILL.md`** — são referência que as factories apontam.

Relação atual:

| Factory | Provider(s) |
|---|---|
| `issue-factory` | `issue-factory/providers/github/arquivos.md` (GitLab: comandos na skill `atividade-factory`) |
| `nuget-factory` | `providers/nexus/arquivos.md` |
| `vault-factory` | `providers/1password/arquivos.md`, `providers/passbolt/arquivos.md`, `providers/pass-gopass/arquivos.md`, `providers/vault/arquivos.md` (cada um com `runbook-linux.md`; interface: `vault-read`) |

Regra: se uma skill depende de um sistema específico, os comandos dele vão para `providers/`; a skill mantém
o fluxo genérico e aponta para o provider. O host e a credencial de verdade ficam em configuração local,
fora do repo.

## O que pode entrar aqui

O repo é público. O que é commitado fica visível para qualquer pessoa, e o histórico guarda o que for apagado
depois.

- **Entra:** o procedimento, com marcadores (`<host>`, `<dono>/<repo>`, `example.com`) e como descobrir cada
  valor.
- **Não entra:** segredo; dado de uma máquina (host, IP, usuário, caminho pessoal); nome de pessoa, empresa,
  cliente ou projeto interno; prompt, resposta ou id de sessão. A regra completa é a 8 do `AGENTS.md`.
- **Fica só na máquina:** a configuração local (`~/.config/ai/`) e o que está no `.gitignore`, como os
  relatórios de `arquiteto/reports/falhas/`, os apelidos do `azuredevops-api` e os realms do `keycloak-api`.

O `**Tipo:**` do `SKILL.md` diz para quem a skill foi escrita, e não quem pode ver: `internal` supõe as
ferramentas e convenções do dono; `open-source` é procedimento genérico.

O repo não tem licença própria. Qualquer pessoa pode ver o conteúdo, fazer fork no GitHub e instalar as skills para uso
próprio. Copiar, adaptar ou redistribuir em outro lugar o que é original daqui depende de autorização do dono. O que veio
de terceiros segue a licença de origem: `THIRD_PARTY_NOTICES.md`.

## Convenções ao criar/editar skills

1. Diretório em `kebab-case`; obrigatório `SKILL.md` com frontmatter (`name`, `description`).
2. Primeira linha do corpo: `**Tipo:** internal` ou `**Tipo:** open-source`.
3. Seção "Quando executar" com gatilhos claros de ativação.
4. `SKILL.md` enxuto (legível em uma passada); código/detalhe longo vai para `docs/` referenciado
   por caminho (ver `hangfire-setup`).
5. Detalhes de plataforma vão para `providers/` (nunca no `SKILL.md` da factory).
6. Prefira `kebab-case`, sem duplicar instruções de outras skills.
7. Após criar, rode o sync — sequência completa e armadilhas de Windows/Git Bash em
   `AGENTS.md`, seção "Sincronização". Em resumo: `bin/sync-skills.sh` (bash/WSL/Git Bash) ou
   `bin/sync-skills.ps1` (PowerShell) para
   expor a skill aos CLIs. Sem argumento, sincroniza claude, kilo, codex e gemini; passe um deles para um
   alvo só. Para o Claude Code, a skill vira **symlink** em `~/.claude/skills/<nome>` no
   Linux/macOS/WSL, ou é **copiada** no Windows/Git Bash — o que o sync criou é recriado a cada run em
   ambos os casos. Para o Kilo, o script só garante que o caminho do repo esteja em
   `skills.paths` de `~/.config/kilo/kilo.jsonc` — ele lê os `SKILL.md` direto da fonte, sem
   cópia nem symlink (ver `AGENTS.md`). Atalho: `bin/install.sh` / `bin/install.ps1` (sem
   argumento) já cobre isso para todos os CLIs detectados na máquina, sem precisar escolher o
   alvo manualmente.

## Publicação

Push na `main` publica na hora para qualquer pessoa, e abrir um pull request também: o GitHub guarda os commits
dele mesmo depois de fechado. Antes, leia o diff inteiro: o validador não reconhece nome de projeto, empresa ou
pessoa.

```bash
bin/commit-skill.sh <skill> -m "descrição"                # dry-run: mostra o que faria
bin/commit-skill.sh <skill> -m "descrição" --push --yes   # valida, commita e publica
```

Arquivo fora de uma skill (`AGENTS.md`, `bin/`): `git add <caminho>`, nunca `git add .`, que leva junto o
trabalho de outra sessão.

Sem permissão de escrita: faça um fork, rode `bin/validate-skills.sh <skill>` e abra o pull request.
