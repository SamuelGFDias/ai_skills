# Avisos de terceiros

Algumas skills deste repositório foram adaptadas de projetos de terceiros. Cada uma traz no topo a nota de origem.

## Everything Claude Code (ECC)

- Fonte: https://github.com/affaan-m/ECC (pacote npm `ecc-universal` 2.2.3)
- Skills adaptadas: `angular-developer`, `api-design`, `architecture-decision-records`, `codebase-onboarding`, `context-budget`, `csharp-testing`, `database-migrations`, `dotnet-patterns`, `healthcare-phi-compliance`, `security-review`, `verification-loop`.
- A `angular-developer` do ECC parte da skill oficial do Angular (https://github.com/angular/skills, gerada de `angular/angular`): MIT, Copyright (c) 2010-2026 Google LLC, https://angular.dev/license. Vale o mesmo texto de licença abaixo.
- Trechos incorporados (sem cópia literal): checklists dos agents `silent-failure-hunter`, `security-reviewer` e `build-error-resolver` nos papéis do `arquiteto`; tabela de tiers do `orch-pipeline` na regra 19 do `arquiteto`; detecção do runner, relatório de evidência RED/GREEN e erros comuns de teste da `tdd-workflow` na `tdd-first`.
- Correções locais na `database-migrations`: a ordem para renomear coluna (escrita dupla, preenchimento em lotes, conferência, remoção), as fases e a linha do tempo do expand-contract, o aviso sobre coluna NOT NULL, o filtro do laço de lotes e o índice concorrente em arquivo próprio no golang-migrate. Na `angular-developer`, a lista de skills relacionadas aponta para as deste repo (`tdd-first`, `frontend-design`).
- Na `verification-loop`, são deste repositório a busca de segredos da fase 5 (mostra só `arquivo:linha` e cobre arquivos versionados e novos, em qualquer linguagem) e o comando `/verification-loop` no lugar de `/verify`.

Licença original:

```
MIT License

Copyright (c) 2026 Affaan Mustafa

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Cloudflare security-audit-skill

- Fonte: https://github.com/cloudflare/security-audit-skill (commit c1c8a8c)
- Skill incorporada sem alterações além do cabeçalho do repo: `security-audit`.
- Trechos adaptados (sem cópia literal): regra de evidência, âncoras de severidade e anti-padrões na `security-review`.

Licença original:

```
MIT License

Copyright (c) 2025-2026 Cloudflare, Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Anthropic skills — frontend-design

- Fonte: https://github.com/anthropics/skills (`skills/frontend-design`, commit e4bb5d9)
- Skill incorporada sem alterações além do frontmatter e do cabeçalho do repo: `frontend-design`.
- Licença: Apache-2.0, texto completo em `frontend-design/LICENSE.txt`.

## UI UX Pro Max

- Fonte: https://github.com/nextlevelbuilder/ui-ux-pro-max-skill (`.claude/skills/ui-ux-pro-max`, commit e59ff37)
- Skill incorporada: `ui-ux-pro-max`. Alterações: frontmatter, cabeçalho do repo, caminho dos scripts e remoção de `scripts/tests`.
- Licença: MIT, Copyright (c) 2024 Next Level Builder, texto completo em `ui-ux-pro-max/LICENSE`.
- Dados de outras fontes que vieram junto:
  - `ui-ux-pro-max/data/react-performance.csv` condensa as regras de React da Vercel
    (https://github.com/vercel-labs/agent-skills, `skills/react-best-practices`), que ela publica sob a licença MIT.
  - `ui-ux-pro-max/data/phosphor-icons-upstream.json` é o catálogo do Phosphor Icons
    (https://github.com/phosphor-icons/core, `@phosphor-icons/core` 2.1.1): MIT, Copyright (c) 2023 Phosphor Icons. Vale o
    texto da licença MIT reproduzido na seção do ECC.

## taste-skill (tasteskill 2.5.1)

- Fonte: https://github.com/Leonxlnx/taste-skill (`skills/taste-skill`, commit f6b7657)
- Skill incorporada como `design-taste-frontend`, sem alterações além da description em uma linha e do cabeçalho do repo.
- Código e textos: MIT, Copyright (c) 2026 Leonxlnx, texto completo em `design-taste-frontend/LICENSE`.

O que está em `design-taste-frontend/assets/` e tem outra licença:

- **Fotografias: não são MIT.** Cada uma mantém a licença de origem (Unsplash, CC0, domínio público, CC BY ou CC BY-SA), com
  autor, licença e, quando há, a página de origem no arquivo da própria pasta: `photos/photos.json`,
  `layout/img/credits.json`, `scenes/_demo/credits.json`, `moments/_demo/credits.json`, `objects/photo-kit/photos.json` e
  `components/fx-photo/meta.json`. As cópias foram reduzidas, e as de `photos/img` também convertidas para WebP. Quem
  reutilizar uma foto CC BY ou CC BY-SA precisa creditar o autor; na CC BY-SA, a versão modificada sai sob a mesma licença.
- **Ícones** de `icons/demo` e `ui/icons`, listados no `icons-credits.json` de cada pasta:
  - Lucide (https://github.com/lucide-icons/lucide): ISC, Copyright (c) 2026 Lucide Icons and Contributors, texto abaixo.
    Parte deles vem do Feather: MIT, Copyright (c) 2013-present Cole Bemis.
  - VSCode Icons (https://github.com/vscode-icons/vscode-icons): MIT, Copyright The vscode-icons Contributors.
  - SVG Logos (https://github.com/gilbarbara/logos) e Simple Icons (https://github.com/simple-icons/simple-icons): CC0 1.0.
    Os logotipos são marcas dos respectivos donos.
- **Mapa** de `components/fx-map/sample-map.json`: dados © OpenStreetMap contributors, sob a Open Database License (ODbL),
  https://www.openstreetmap.org/copyright.

Para os ícones MIT vale o texto reproduzido na seção do ECC. Licença dos ícones Lucide:

```
ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
```

## mattpocock/skills — grilling

- Fonte: https://github.com/mattpocock/skills (`skills/productivity/grilling`, commit 86cba45)
- Skill adaptada: `grilling`. Alterações: cabeçalho do repo e a forma de perguntar, que passou a usar a ferramenta `AskUserQuestion`.
- Licença: MIT, Copyright (c) 2026 Matt Pocock. Vale o texto da licença MIT reproduzido na seção do ECC.

## shimo4228/search-first

- Fonte: https://github.com/shimo4228/search-first (`skills/search-first`, commit 3d00282)
- Skill incorporada: `search-first`, sem alterações além do cabeçalho do repo, da seção "Quando executar" e de uma nota local na seção 4. O agente `researcher` e o hook `research-gate.sh`, citados no texto, não fazem parte do repositório de origem e não vieram.
- Licença: MIT, Copyright (c) 2026 shimo4228. Vale o texto da licença MIT reproduzido na seção do ECC.

## One Skill to Rule Them All — task-observer

- Fonte: https://github.com/rebelytics/one-skill-to-rule-them-all (versão de julho de 2026)
- Autor: Eoghan Henn, https://rebelytics.com
- Skill incorporada com alterações: `task-observer`. Alterações: roda só sob demanda (frontmatter), com nota local no passo 4 do "Session Start Protocol" do `SKILL.md` e nas seções de ativação e de compactação de `references/environments.md`; subagente delegado não registra observação; seção "Provenance and installation" em `references/weekly-review.md`; regra de repo público no `SKILL.md`, em `references/skill-authoring.md` e em `references/weekly-review.md`.
- Licença: CC BY 4.0, texto completo em `task-observer/LICENSE.txt`.
