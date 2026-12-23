#!/usr/bin/env pwsh
# sync-skills.ps1 -- (re)cria as skills deste repo nos locais que cada CLI de IA espera.
#
# Em vez de link (symlink/junction), copia o conteudo de cada skill -- evita problemas de
# link em Windows (exige admin) e deixa o destino sempre como uma copia fiel e descartavel.
#
# Alvos (parametro -Cli, default "all"):
#   claude  -> copia cada skill (diretorio com SKILL.md na raiz) para ~/.claude/skills/<nome>,
#              recriando o destino a cada run. So apaga o que este script criou: copia cujo arquivo
#              .ai-skills-sync traz o nome da pasta. Link ou pasta de outra origem fica, com aviso; se
#              tiver o nome de uma skill daqui, vai para skills-reserva/, ao lado de skills/.
#   kilo    -> garante que ~/.config/kilo/kilo.jsonc tenha o caminho deste repo em "skills.paths"
#              (o Kilo le os SKILL.md direto da fonte, nao precisa de copia).
#   codex   -> copia (mesmo criterio de claude) cada skill para ~/.agents/skills/<nome> --
#              diretorio de escopo de usuario que o Codex CLI escaneia nativamente (skills
#              auto-descobertas, mesmo formato de SKILL.md com frontmatter name+description).
#   gemini  -> Gemini CLI nao tem diretorio solto de skills: o mecanismo oficial e uma extension
#              em ~/.gemini/extensions/<nome>/ com manifesto gemini-extension.json e as skills
#              dentro de skills/<nome>/SKILL.md da propria extension. Por isso mantemos aqui uma
#              extension propria "ai-skills" em ~/.gemini/extensions/ai-skills/, com manifesto
#              minimo, e sincronizamos as skills para dentro de extensions/ai-skills/skills/.
#
# Nota sobre opencode: NAO tem alvo proprio aqui de proposito. A doc oficial confirma que o
# opencode ja le skills nativamente de ~/.claude/skills/ (compat nativa com Claude Code, ligada
# por padrao, desativavel via OPENCODE_DISABLE_CLAUDE_CODE_SKILLS) -- rodar o alvo "claude" ja e
# suficiente, mesmo em maquina sem o binario `claude` instalado (Sync-Claude so escreve um
# diretorio). Nao recriar um alvo "opencode" aqui.
#
# Uso:
#   pwsh bin/sync-skills.ps1                  # aplica em claude + kilo + codex + gemini
#   pwsh bin/sync-skills.ps1 -Cli claude      # aplica so no Claude Code
#   pwsh bin/sync-skills.ps1 -Cli kilo        # aplica so no Kilo
#   pwsh bin/sync-skills.ps1 -Cli codex       # aplica so no Codex CLI
#   pwsh bin/sync-skills.ps1 -Cli gemini      # aplica so na extension do Gemini CLI
#   pwsh bin/sync-skills.ps1 -DryRun          # so mostra o que faria
[CmdletBinding()]   # sem isto, parametro desconhecido (--dry-run) seria ignorado e o script aplicaria
param(
    [ValidateSet("claude", "kilo", "codex", "gemini", "all")]
    [string]$Cli = "all",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

$RepoDir = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Mode = if ($DryRun) { "dry-run" } else { "apply" }
$Marcador = ".ai-skills-sync"   # mesmo nome no sync-skills.sh (modo copia)
$PastaReserva = Join-Path "skills-reserva" (Get-Date -Format "yyyyMMdd-HHmmss")

function Get-Skills {
    Get-ChildItem -Path $RepoDir -Directory | Where-Object {
        Test-Path (Join-Path $_.FullName "SKILL.md")
    }
}

# Copia feita por este script: pasta, e nao link, cujo marcador traz o nome dela. Quem duplica uma copia para
# adaptar leva o marcador junto, com o nome antigo.
function Test-CriadoAqui {
    param([string]$Path)
    $marca = Join-Path $Path $Marcador
    if ((Get-Item -LiteralPath $Path -Force).LinkType -or -not (Test-Path -LiteralPath $marca)) { return $false }
    return (Get-Content -LiteralPath $marca -TotalCount 1) -eq (Split-Path $Path -Leaf)
}

# Abre espaco para a skill do repo: apaga a copia feita por este script e guarda o resto.
function Clear-Destino {
    param([string]$Path)
    if (-not (Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue)) { return }
    if (Test-CriadoAqui $Path) {
        if ($Mode -eq "apply") { Remove-Item -LiteralPath $Path -Recurse -Force }
        return
    }
    $reserva = Join-Path (Split-Path (Split-Path $Path)) $PastaReserva
    Write-Warning "$Path nao foi criado por este script; ${Mode}: guarda em $reserva"
    if ($Mode -eq "apply") {
        New-Item -ItemType Directory -Path $reserva -Force | Out-Null
        Move-Item -LiteralPath $Path -Destination $reserva
    }
}

function Sync-SkillDirTarget {
    param([string]$TargetDir)

    if (Test-Path -LiteralPath (Join-Path (Join-Path $TargetDir "bin") "sync-skills.ps1")) {
        throw "$TargetDir e um clone deste repo, e nao uma pasta de skills; nada foi alterado"
    }
    if (-not (Test-Path $TargetDir) -and $Mode -eq "apply") {
        New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
    }

    $skills = Get-Skills
    $skillNames = $skills.Name

    # 1) (Re)cria uma copia fiel de cada skill
    foreach ($skill in $skills) {
        $dest = Join-Path $TargetDir $skill.Name
        Clear-Destino $dest
        Write-Output "${Mode}: recria $dest <- $($skill.FullName)"
        if ($Mode -eq "apply") {
            Copy-Item -Path $skill.FullName -Destination $dest -Recurse -Force
            Set-Content -Path (Join-Path $dest $Marcador) -Value $skill.Name -Encoding ascii
        }
    }

    # 2) Remove copias orfas (nome nao existe mais como skill no repo). Skill local, link para outro projeto
    #    e "synced" (skills da conta, do app Claude) nao foram criados por este script e ficam.
    if (Test-Path $TargetDir) {
        Get-ChildItem -Path $TargetDir -Directory | ForEach-Object {
            if ($skillNames -contains $_.Name) { return }
            if (Test-CriadoAqui $_.FullName) {
                Write-Output "${Mode}: rm $($_.FullName) (orfao -- $($_.Name) nao e mais skill)"
                if ($Mode -eq "apply") { Remove-Item -LiteralPath $_.FullName -Recurse -Force }
            } else {
                Write-Warning "$($_.FullName) nao e skill deste repo e foi mantido"
            }
        }
    }
}

function Sync-Claude {
    Sync-SkillDirTarget (Join-Path $HOME ".claude\skills")
}

function Sync-Codex {
    Sync-SkillDirTarget (Join-Path $HOME ".agents\skills")
}

function Sync-Gemini {
    $extDir = Join-Path $HOME ".gemini\extensions\ai-skills"
    $manifest = Join-Path $extDir "gemini-extension.json"

    if ($Mode -eq "apply") {
        if (-not (Test-Path $extDir)) { New-Item -ItemType Directory -Path $extDir -Force | Out-Null }
        $manifestContent = @'
{
  "name": "ai-skills",
  "version": "1.0.0"
}
'@
        Set-Content -Path $manifest -Value $manifestContent -Encoding utf8
    } else {
        Write-Output "${Mode}: escreveria $manifest"
    }

    Sync-SkillDirTarget (Join-Path $extDir "skills")

    $configDir = Join-Path $HOME ".gemini\config"
    if ($Mode -eq "apply") {
        if (-not (Test-Path $configDir)) { New-Item -ItemType Directory -Path $configDir -Force | Out-Null }
        $skillsJsonPath = Join-Path $configDir "skills.json"
        $repoPathForward = $RepoDir -replace '\\', '/'
        # Acrescenta o repo sem perder as outras entradas do arquivo.
        $config = if (Test-Path $skillsJsonPath) { Get-Content $skillsJsonPath -Raw | ConvertFrom-Json }
        if (-not $config) { $config = [PSCustomObject]@{} }
        $entries = @($config.entries | Where-Object { $_ })
        if ($entries.path -notcontains $repoPathForward) {
            $entries += [PSCustomObject]@{ path = $repoPathForward }
            $config | Add-Member -MemberType NoteProperty -Name "entries" -Value $entries -Force
            Set-Content -Path $skillsJsonPath -Value ($config | ConvertTo-Json -Depth 10) -Encoding utf8
        }
    } else {
        Write-Output "${Mode}: escreveria skills.json em $configDir"
    }
    Sync-SkillDirTarget (Join-Path $configDir "skills")
}

function Sync-Kilo {
    $configPath = Join-Path $HOME ".config\kilo\kilo.jsonc"
    if (-not (Test-Path $configPath)) {
        Write-Warning "  $configPath nao existe -- pulando configuracao do Kilo."
        return
    }

    $texto = Get-Content $configPath -Raw
    $repoPathForward = $RepoDir -replace '\\', '/'
    if ($texto -match '(^|[\s,{\[])(//|/\*)') {
        if (-not $texto.Contains("`"$repoPathForward`"")) {
            Write-Warning "  $configPath tem comentario, que regravar apagaria; acrescente '$repoPathForward' em skills.paths a mao."
        }
        return
    }
    $config = $texto | ConvertFrom-Json

    $hasSkills = $null -ne $config.skills
    # @() por fora: o if devolve texto solto quando a lista tem um item so.
    $paths = @(if ($hasSkills) { $config.skills.paths | Where-Object { $_ } })

    if ($paths -contains $repoPathForward) {
        Write-Output "kilo.jsonc ja aponta para $repoPathForward -- nada a fazer."
        return
    }

    Write-Output "${Mode}: adiciona '$repoPathForward' em skills.paths de $configPath"
    if ($Mode -ne "apply") { return }

    $paths += $repoPathForward
    if (-not $hasSkills) {
        $config | Add-Member -MemberType NoteProperty -Name "skills" -Value ([PSCustomObject]@{ paths = $paths })
    } else {
        $config.skills | Add-Member -MemberType NoteProperty -Name "paths" -Value $paths -Force
    }

    $tmp = New-TemporaryFile
    try {
        $config | ConvertTo-Json -Depth 10 | Set-Content -Path $tmp -Encoding utf8
        Copy-Item -Path $tmp -Destination $configPath -Force
    } finally {
        Remove-Item -Path $tmp -Force -ErrorAction SilentlyContinue
    }
}

if ($Cli -eq "claude" -or $Cli -eq "all") { Sync-Claude }
if ($Cli -eq "kilo" -or $Cli -eq "all") { Sync-Kilo }
if ($Cli -eq "codex" -or $Cli -eq "all") { Sync-Codex }
if ($Cli -eq "gemini" -or $Cli -eq "all") { Sync-Gemini }

Write-Output "Feito ($Mode)."
