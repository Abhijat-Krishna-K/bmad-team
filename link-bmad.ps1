param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Codebase
)

$ErrorActionPreference = 'Stop'
$bmad = $PSScriptRoot
$skills = Join-Path $bmad '.agents\skills'
$link = Join-Path $Codebase '.devin\skills'

if (-not (Test-Path -LiteralPath (Join-Path $skills 'bmad\SKILL.md'))) {
    throw "BMad skills not found in $skills. Clone or install the shared skills first."
}
if (-not (Test-Path -LiteralPath $Codebase -PathType Container)) {
    throw "Codebase directory not found: $Codebase"
}
$gitRoot = git -C $Codebase rev-parse --show-toplevel 2>$null
if ($LASTEXITCODE -ne 0 -or -not $gitRoot) {
    throw "Not a Git codebase: $Codebase"
}
if (Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue) {
    throw "Already exists: $link. Nothing was replaced."
}

New-Item -ItemType Directory -Path (Split-Path $link) -Force | Out-Null
New-Item -ItemType Junction -Path $link -Target $skills | Out-Null

$exclude = (git -C $Codebase rev-parse --path-format=absolute --git-path info/exclude).Trim()
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exclude)) {
    throw "Could not find this codebase's Git exclude file."
}
if (-not (Select-String -LiteralPath $exclude -Pattern '^/\.devin/skills/?$' -Quiet)) {
    Add-Content -LiteralPath $exclude -Value '/.devin/skills/'
}

git -C $Codebase config --local bmad.workspace $bmad
if ($LASTEXITCODE -ne 0) {
    throw "Could not set bmad.workspace in the codebase's local Git config."
}

Write-Host "Linked $link -> $skills"
Write-Host "Excluded /.devin/skills/ locally and set bmad.workspace to $bmad"
Write-Host "BMad skill available: $(Test-Path -LiteralPath (Join-Path $link 'bmad\SKILL.md'))"
