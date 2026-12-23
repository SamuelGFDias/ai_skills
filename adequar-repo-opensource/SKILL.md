---
name: adequar-repo-opensource
description: Use quando o usuário quiser deixar um repositório pronto para ser open source / "profissional" - README para quem chega de fora, licença, CHANGELOG, SECURITY, CONTRIBUTING, templates do GitHub, CI, pipeline de release por tag, instaladores de uma linha (curl | sh, irm | iex) com hashes, e a primeira release publicada. Também quando pedir para revisar se o repo "está bem explicado" ou para "montar a release".
---

# Adequação de repositório open source

**Tipo:** internal

Fluxo já usado numa release real (dez/2026). Responda em PT-BR. Siga as convenções do
repo (AGENTS.md/CLAUDE.md), por exemplo se os commits levam rodapé de IA ou não.

## 0. Diagnóstico antes de mexer

- Leia o README como um estranho: o que é, para quem, plataformas, como instalar em 1 comando,
  como configurar, como desinstalar, onde ficam logs/arquivos, segurança.
- Liste o que falta: `LICENSE`, `CHANGELOG.md`, `SECURITY.md`, `CONTRIBUTING.md`,
  `.github/` (CI, release, dependabot, issue/PR templates), versão única no código.
- **Vazamento de dados pessoais** (obrigatório antes de qualquer push público):
  `git log --all -p` / `git grep <termo> $(git rev-list --all)` por hosts internos, IPs
  privados reais, usuários, e-mails, nomes de perfis, tokens. Troque em testes/exemplos por
  valores genéricos (ex.: `10.0.0.7`, `vpn.example.com`). Confirme que arquivos de
  configuração pessoais estão fora do repo ou ignorados.
- **Se algo já foi commitado**, avise o usuário antes de publicar: a decisão é dele. Reescrever o
  histórico não basta quando o repo já está no GitHub, porque os commits antigos continuam abrindo
  pelo SHA e em `refs/pull/*` (`git ls-remote <url> 'refs/pull/*'` mostra se há). O caminho seguro é
  publicar só o histórico limpo num repositório novo e deixar o antigo privado.
- Apresente o plano curto e siga; pergunte só o que for decisão do usuário (licença, nome,
  se publica).

## 1. Base do projeto

- `LICENSE` (pergunte se não houver preferência; MIT é o padrão comum) com ano e titular.
- Versão em um só lugar (ex.: `core/version.py`) + `--version` na CLI, com teste.
- `CHANGELOG.md` no formato Keep a Changelog (`[Não lançado]`, `[X.Y.Z] - data`, links de
  compare no rodapé) e semver.
- `SECURITY.md`: modelo de ameaça honesto (o que roda elevado, o que guarda segredo, o que
  equivale a root), como reportar (GitHub private advisory).
- `CONTRIBUTING.md`: setup de dev, como rodar testes, convenções, **processo de release**.
- `.gitattributes`: `* text=auto`, `eol=lf` para scripts/sh/py, `export-ignore` para o que
  não deve ir no pacote (`.github/`, `.claude/`, `.specify/`, specs internas).
- `.gitignore`: `dist/`, artefatos de build, notas de release geradas.
- Testes portáveis entre SOs (pule asserts POSIX no Windows; não dependa de GUI ausente —
  `collect_ignore` no conftest).

## 2. README

Estrutura que funcionou: badges (CI, release, licença) → uma frase do que é → tabela de
plataformas → sumário → **instalação em uma linha por SO** (com variante de opções) →
dependências por distro → passos manuais pós-instalação (ex.: sudoers) → configuração com
exemplo → uso/CLI → arquivos e logs → atualizar/desinstalar → segurança → licenças de
terceiros. Comandos copiáveis, sem `$` de prompt.

## 3. Instaladores de uma linha

- Ficam no repo como **modelos** com `@MARCADORES@` (`@VERSION@`, `@REPOSITORY@`, nomes e
  SHA-256 dos pacotes); o build da release preenche e falha se sobrar marcador.
- Baixam da release fixa da versão, conferem hash, instalam em pasta do usuário, são
  idempotentes (rodar de novo = atualizar), têm opções (`--autostart`, etc.).
- Linux: POSIX `sh`, passar no `shellcheck`; usar `| sh -s -- --opcao`.
- Windows: forma `irm URL | iex` e, com parâmetros,
  `& ([scriptblock]::Create((irm URL))) -Opcao`.
- **Armadilha comprovada:** o GitHub serve assets como `application/octet-stream`; o `irm`
  decodifica como ISO-8859-1. Um BOM UTF-8 vira `ï»¿` antes do `param()` (quebra os
  parâmetros) e acentos viram lixo. O `.ps1` baixado por `irm` deve ser **ASCII puro, sem
  BOM**, e o build deve recusar o contrário (com teste). Scripts `.ps1` executados de arquivo
  local com acentos, ao contrário, precisam de BOM no Windows PowerShell 5.1.
- Binários de terceiros redistribuídos: fixe por hash (manifesto por arquivo), inclua as
  licenças e um `NOTICE.txt`; confira se a licença permite redistribuir.

## 4. Build e pipeline

- `tools/build_release.py vX.Y.Z` → `dist/`: código via `git archive` (respeita
  `export-ignore`), pacotes de terceiros conferidos, instaladores renderizados,
  `SHA256SUMS`, e `release-notes.md` extraído da seção do CHANGELOG. Exige tag == versão do
  código e seção no CHANGELOG. Cubra com testes.
- `.github/workflows/ci.yml` (push na main, PR, `workflow_call`): testes em cada SO alvo,
  lint dos instaladores (shellcheck, parse dos `.ps1`).
- `.github/workflows/release.yml` (tags `v*.*.*`): `uses: ./.github/workflows/ci.yml`, depois
  job com `contents: write` que roda o build e
  `gh release create "$TAG" dist/* --notes-file release-notes.md --verify-tag`.
- `dependabot.yml` (actions + dependências), issue templates (bug/feature em YAML,
  `config.yml` com link de advisory), `pull_request_template.md`.
- Rode o build localmente antes da tag e confira os hashes embutidos.

## 5. Publicar (só com OK explícito do usuário)

1. Testes verdes localmente; commit sem dados pessoais.
2. `git push origin main`, depois `git tag -a vX.Y.Z -m vX.Y.Z && git push origin vX.Y.Z`.
3. **Armadilha:** tag enviada no mesmo push que cria o workflow pode não disparar a release.
   Se não aparecer run, reenvie a tag (`git push origin :refs/tags/vX.Y.Z` e push de novo) —
   apagar tag remota é ação do usuário se o modo de permissão negar.
4. `gh run watch <id> --exit-status`; `gh release view vX.Y.Z` para conferir os assets.
5. Baixe o instalador publicado e confira (sem BOM, ASCII, hashes batem com `SHA256SUMS`).
6. **Teste o instalador de uma linha de verdade numa máquina** — foi assim que o bug do BOM
  apareceu. Erro em release publicada = patch release (bump, seção no CHANGELOG, nova tag),
  nunca reescrever a tag existente.

## 6. Fechamento

Diga o que foi publicado (link), o que foi verificado e o que não foi; lembre ações que só o
usuário pode fazer (ativar private vulnerability reporting em Settings → Security, revisar
PRs do dependabot, desfazer instalações antigas/atalhos duplicados).
