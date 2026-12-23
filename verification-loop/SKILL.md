---
name: verification-loop
description: "Verificação em seis fases do trabalho de uma sessão: build, type-check, lint, testes com cobertura, varredura de segurança e revisão do diff, com relatório PASSOU/FALHOU. Use ao concluir feature ou refatoração, antes de abrir PR ou quando um gate de qualidade precisa passar."
license: MIT
metadata:
  origin: ECC
---

**Tipo:** internal

> Origem: adaptada do Everything Claude Code (ECC), github.com/affaan-m/ECC, licença MIT. Ver `THIRD_PARTY_NOTICES.md` na raiz do repo.

## Quando executar

Ao terminar uma feature ou refatoração, antes de abrir PR, ou quando o gate completo do `arquiteto` (regra 10) precisa de um roteiro. Lembre a regra 8 do `arquiteto`: o gate se prova pelo log (contagem de testes, build succeeded), não pelo exit code.

# Verification Loop Skill

A comprehensive verification system for Claude Code sessions.

## When to Use

Invoke this skill:
- After completing a feature or significant code change
- Before creating a PR
- When you want to ensure quality gates pass
- After refactoring

## Verification Phases

### Phase 1: Build Verification
```bash
# Check if project builds
npm run build 2>&1 | tail -20
# OR
pnpm build 2>&1 | tail -20
```

If build fails, STOP and fix before continuing.

### Phase 2: Type Check
```bash
set -o pipefail
# TypeScript projects
npx --no-install tsc --noEmit 2>&1 | head -30

# Python projects
pyright . 2>&1 | head -30
```

Report all type errors. Fix critical ones before continuing.

### Phase 3: Lint Check
```bash
# JavaScript/TypeScript
npm run lint 2>&1 | head -30

# Python
ruff check . 2>&1 | head -30
```

### Phase 4: Test Suite
```bash
# Run tests with coverage
npm run test -- --coverage 2>&1 | tail -50

# Check coverage threshold
# Target: 80% minimum
```

Report:
- Total tests: X
- Passed: X
- Failed: X
- Coverage: X%

### Phase 5: Security Scan
```bash
# Check for secrets in tracked and new files, any language.
# Print file:line only, never the match: it may be a real key.
# Two passes: --untracked skips tracked files listed in .gitignore, such as an .env committed earlier.
for opt in "" --untracked; do
  git grep $opt -nIiE "(^|[^[:alnum:]])sk-[[:alnum:]_-]{16,}|api_?key[\"']?[[:space:]]*[:=][[:space:]]*[\"']?[[:alnum:]_+/-]{16,}"
done | cut -d: -f1,2 | sort -u | head -20

# Check for console.log
grep -rn "console.log" --include="*.ts" --include="*.tsx" src/ 2>/dev/null | head -10
```

### Phase 6: Diff Review
```bash
# Show what changed
git diff --stat
git diff HEAD~1 --name-only
```

Review each changed file for:
- Unintended changes
- Missing error handling
- Potential edge cases

## Output Format

After running all phases, produce a verification report:

```
VERIFICATION REPORT
==================

Build:     [PASS/FAIL]
Types:     [PASS/FAIL] (X errors)
Lint:      [PASS/FAIL] (X warnings)
Tests:     [PASS/FAIL] (X/Y passed, Z% coverage)
Security:  [PASS/FAIL] (X issues)
Diff:      [X files changed]

Overall:   [READY/NOT READY] for PR

Issues to Fix:
1. ...
2. ...
```

## Continuous Mode

For long sessions, run verification every 15 minutes or after major changes:

```markdown
Set a mental checkpoint:
- After completing each function
- After finishing a component
- Before moving to next task

Run: /verification-loop
```

## Integration with Hooks

This skill complements PostToolUse hooks but provides deeper verification.
Hooks catch issues immediately; this skill provides comprehensive review.
