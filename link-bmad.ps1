<#
.SYNOPSIS
    One-step BMad team setup: gets the shared bmad-team repo, then links it into your application.

.DESCRIPTION
    1. Validates your application's Git checkout.
    2. Finds the shared bmad-team checkout. If this script sits inside one, that checkout is used.
       Otherwise it clones the repo to -BmadPath (default: ~\tools\bmad-team).
    3. Creates a .devin\skills junction in your application that points at bmad-team\.agents\skills.
    4. Hides the junction from the application's Git status (local exclude only, no repo change).
    5. Sets the local bmad.workspace Git setting so BMad finds the shared _bmad folder.

    Safe to re-run. It never overwrites an existing skills folder or a link that points elsewhere.

.PARAMETER Codebase
    Root folder of YOUR application's Git repository, wherever it lives.
    Example: 'D:\work\my app'. Quote it if the path has spaces. If you leave it out, PowerShell asks for it.

.PARAMETER BmadPath
    Where the shared bmad-team repo is (or should be cloned to).
    Default: C:\Users\<you>\tools\bmad-team. Only used when this script is not already inside a bmad-team checkout.

.PARAMETER RepoUrl
    Git URL of the shared repo.

.PARAMETER Branch
    Branch to clone. Default: develop.

.PARAMETER Update
    Also run 'git pull --ff-only' on an existing bmad-team checkout.

.EXAMPLE
    .\link-bmad.ps1 -Codebase 'C:\code\my-application'

.EXAMPLE
    .\link-bmad.ps1 -Codebase 'D:\work\my app' -BmadPath 'D:\tools\bmad-team' -Update
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0, HelpMessage = 'Root folder of your application Git repository')]
    [string]$Codebase,

    [string]$BmadPath = (Join-Path (Join-Path $HOME 'tools') 'bmad-team'),

    [string]$RepoUrl = 'https://github.com/Abhijat-Krishna-K/bmad-team.git',

    [string]$Branch = 'develop',

    [switch]$Update
)

$ErrorActionPreference = 'Stop'

function Invoke-Git {
    # Runs git without Windows PowerShell turning git's normal stderr messages into errors.
    # Check $LASTEXITCODE afterwards.
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & git @args 2>&1 | ForEach-Object { "$_" } }
    finally { $ErrorActionPreference = $previous }
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'Git was not found. Install Git for Windows, reopen PowerShell, and run this again.'
}

# --- 1. Check the application codebase before touching anything ---------------------------
if (-not (Test-Path -LiteralPath $Codebase -PathType Container)) {
    throw "Codebase directory not found: $Codebase"
}
$Codebase = (Resolve-Path -LiteralPath $Codebase).ProviderPath
$gitRoot = Invoke-Git -C $Codebase rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0 -or -not $gitRoot) {
    throw "Not a Git codebase: $Codebase"
}
$gitRoot = (Resolve-Path -LiteralPath ([string]($gitRoot | Select-Object -First 1))).ProviderPath
if ($gitRoot -ne $Codebase) {
    throw "Give the root of the Git repository, not a subfolder. Use: -Codebase '$gitRoot'"
}

# --- 2. Find or clone the shared bmad-team repo --------------------------------------------
$cloned = $false
if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.agents\skills\bmad\SKILL.md'))) {
    $bmad = $PSScriptRoot
    Write-Host "Using the shared BMad checkout that contains this script: $bmad"
}
else {
    $bmad = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BmadPath)
    if (Test-Path -LiteralPath $bmad) {
        Invoke-Git -C $bmad rev-parse --is-inside-work-tree | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "$bmad exists but is not a Git clone. Move it, or pick another folder with -BmadPath."
        }
        Write-Host "Using the existing shared BMad checkout: $bmad"
    }
    else {
        New-Item -ItemType Directory -Path (Split-Path $bmad -Parent) -Force | Out-Null
        Write-Host "Cloning $RepoUrl ($Branch) into $bmad ..."
        Invoke-Git clone --branch $Branch $RepoUrl $bmad | Write-Host
        if ($LASTEXITCODE -ne 0) {
            throw "Clone failed. Check your GitHub access to $RepoUrl and your network, then run this again."
        }
        $cloned = $true
    }
}

if ($Update -and -not $cloned) {
    Write-Host 'Updating the shared checkout ...'
    Invoke-Git -C $bmad pull --ff-only | Write-Host
    if ($LASTEXITCODE -ne 0) {
        throw "Could not update $bmad. Commit or stash local changes there, then try again."
    }
}

$skills = Join-Path $bmad '.agents\skills'
if (-not (Test-Path -LiteralPath (Join-Path $skills 'bmad\SKILL.md'))) {
    throw "BMad skills not found in $skills. Check that the right branch is checked out."
}

# --- 3. Create the .devin\skills junction --------------------------------------------------
$link = Join-Path $Codebase '.devin\skills'
$existing = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
if ($existing) {
    $target = if ($existing.Target) { [string]@($existing.Target)[0] } else { '' }
    if ($existing.LinkType -eq 'Junction' -and $target.TrimEnd('\') -ieq $skills.TrimEnd('\')) {
        Write-Host "Already linked: $link"
    }
    else {
        throw "Already exists: $link and it does not point at $skills. Nothing was replaced. Inspect it, then remove it yourself if appropriate."
    }
}
else {
    New-Item -ItemType Directory -Path (Split-Path $link -Parent) -Force | Out-Null
    New-Item -ItemType Junction -Path $link -Target $skills | Out-Null
    Write-Host "Linked $link -> $skills"
}

# --- 4. Hide the junction from Git (local exclude file only) -------------------------------
$exclude = (Invoke-Git -C $Codebase rev-parse --path-format=absolute --git-path info/exclude | Select-Object -First 1).Trim()
if ($LASTEXITCODE -ne 0 -or -not $exclude) {
    throw "Could not find this codebase's Git exclude file. Update Git (version 2.31 or newer is needed) and try again."
}
if (-not (Test-Path -LiteralPath $exclude)) {
    New-Item -ItemType File -Path $exclude -Force | Out-Null
}
if (-not (Select-String -LiteralPath $exclude -Pattern '^/\.devin/skills/?$' -Quiet)) {
    Add-Content -LiteralPath $exclude -Value '/.devin/skills/'
}

# --- 5. Tell BMad where the shared _bmad folder is -----------------------------------------
Invoke-Git -C $Codebase config --local bmad.workspace $bmad | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "Could not set bmad.workspace in the codebase's local Git config."
}

# --- Summary -------------------------------------------------------------------------------
Write-Host ''
Write-Host "Shared BMad checkout : $bmad"
Write-Host "Application          : $Codebase"
Write-Host "Junction             : $link"
Write-Host "bmad.workspace       : $bmad"
Write-Host "BMad skill available : $(Test-Path -LiteralPath (Join-Path $link 'bmad\SKILL.md'))"
Write-Host 'Next: open the application in Devin (start a new chat if it was already open).'
