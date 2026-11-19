<#
.SYNOPSIS
    Shows what changed in the Blizzard files KorwenPlus depends on since docs/forever-api.md was last checked.

.DESCRIPTION
    Reads the baseline commit and the watch list from docs/forever-api.md. It finds the current head
    of the `forever` branch in Gethe/wow-ui-source with `git ls-remote`, then downloads each watched
    file raw at the baseline and at the head. Changed files are diffed locally into one file.
    It needs no GitHub token and makes at most one GitHub API call, to read the new build number.

    Exit codes: 0 = no watched file changed (or already up to date), 1 = watched files changed, 2 = error.

.PARAMETER Baseline
    Compare from this commit instead of the one in the docs file (e.g. to test, or to recheck an older range).

.PARAMETER OutDir
    Where to write the baseline/head copies and the combined diff (default: %TEMP%\forever-api-check).

.PARAMETER SetBaseline
    After the docs and code have been updated for the changes, writes the current head as the new baseline.

.EXAMPLE
    pwsh .github/skills/forever-api/check-forever-api.ps1
.EXAMPLE
    pwsh .github/skills/forever-api/check-forever-api.ps1 -SetBaseline
#>
param(
    [string]$Baseline,
    [string]$OutDir = (Join-Path ([IO.Path]::GetTempPath()) 'forever-api-check'),
    [switch]$SetBaseline
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repo = 'Gethe/wow-ui-source'
$branch = 'forever'
$docsPath = Join-Path $PSScriptRoot '..\..\..\docs\forever-api.md' | Resolve-Path
$markerPattern = '<!-- forever-api:baseline (\w+) (\S+) -->'

$docs = Get-Content -Raw -LiteralPath $docsPath
$marker = [regex]::Match($docs, $markerPattern)
if (-not $marker.Success) {
    Write-Error "No baseline marker ($markerPattern) in $docsPath"
    exit 2
}
$docsBaseline = $marker.Groups[1].Value
$docsBuild = $marker.Groups[2].Value
if (-not $Baseline) { $Baseline = $docsBaseline }

# Watch list rows look like: | `Blizzard_Path/File.lua` | ... |
$watched = [regex]::Matches($docs, '(?m)^\|\s*`(Blizzard_[^`]+)`\s*\|') | ForEach-Object { $_.Groups[1].Value }
if (-not $watched) {
    Write-Error "No watch list rows found in $docsPath"
    exit 2
}

$head = (git ls-remote "https://github.com/$repo.git" "refs/heads/$branch") -split '\s+' | Select-Object -First 1
if (-not $head) {
    Write-Error "Couldn't read the head of $repo@$branch (git ls-remote failed)"
    exit 2
}

# Commit messages are the build, e.g. "1.60.1 (70959)".
function Get-Build([string]$sha) {
    try {
        $message = (Invoke-RestMethod "https://api.github.com/repos/$repo/commits/$sha").commit.message
        $m = [regex]::Match($message, '^(\d+\.\d+\.\d+) \((\d+)\)')
        if ($m.Success) { return "$($m.Groups[1].Value).$($m.Groups[2].Value)" }
        return $message
    } catch {
        return $null
    }
}

function Set-DocsBaseline([string]$sha, [string]$build) {
    $date = Get-Date -Format 'yyyy-MM-dd'
    $text = Get-Content -Raw -LiteralPath $docsPath
    $text = [regex]::Replace($text, $markerPattern, "<!-- forever-api:baseline $sha $build -->")
    $text = [regex]::Replace($text, '(?m)^\*\*Baseline:\*\*.*$',
        "**Baseline:** everything tagged **[source]** below was checked against ``$repo@$branch``, commit ``$($sha.Substring(0, 8))`` (build **$build**, checked $date). The script reads the comment above, so keep its format.")
    [IO.File]::WriteAllText($docsPath, $text, [Text.UTF8Encoding]::new($false))
    Write-Host "Baseline set to $($sha.Substring(0, 8)) ($build) in $docsPath"
}

$baselineLabel = if ($Baseline -eq $docsBaseline) { " ($docsBuild)" } else { ' (from -Baseline)' }
Write-Host "Baseline: $($Baseline.Substring(0, 8))$baselineLabel"
Write-Host "Head:     $($head.Substring(0, 8))"

if ($head -eq $Baseline) {
    Write-Host 'Up to date: the forever branch has no new builds since the baseline.'
    exit 0
}

$headBuild = Get-Build $head
if ($headBuild) { Write-Host "Head build: $headBuild" }
$newPatch = $headBuild -and ($headBuild -replace '\.\d+$') -ne ($docsBuild -replace '\.\d+$')
if ($newPatch) {
    Write-Host "New patch version ($($headBuild -replace '\.\d+$')): check its warcraft.wiki.gg API changes page and the TOC's ## Interface."
}

if ($SetBaseline) {
    if (-not $headBuild) {
        Write-Error "Couldn't read the head build from the GitHub API; edit the marker in $docsPath by hand."
        exit 2
    }
    Set-DocsBaseline $head $headBuild
    exit 0
}

if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
$null = New-Item -ItemType Directory -Force $OutDir

function Get-Raw([string]$sha, [string]$path) {
    try {
        return (Invoke-WebRequest -UseBasicParsing "https://raw.githubusercontent.com/$repo/$sha/Interface/AddOns/$path").Content
    } catch {
        if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { return $null }
        throw
    }
}

$changed = @()
foreach ($path in $watched) {
    $old = Get-Raw $Baseline $path
    $new = Get-Raw $head $path
    if ($old -ceq $new) { continue }
    foreach ($side in @(@('baseline', $old), @('head', $new))) {
        if ($null -eq $side[1]) { continue }
        $file = Join-Path $OutDir (Join-Path $side[0] $path)
        $null = New-Item -ItemType Directory -Force (Split-Path $file)
        [IO.File]::WriteAllText($file, $side[1], [Text.UTF8Encoding]::new($false))
    }
    $status = if ($null -eq $old) { 'ADDED' } elseif ($null -eq $new) { 'REMOVED' } else { 'CHANGED' }
    $changed += [pscustomobject]@{ Status = $status; Path = $path }
}

if (-not $changed) {
    Write-Host "No watched file changed between the baseline and $headBuild."
    Write-Host 'Run again with -SetBaseline to record the head as checked.'
    exit 0
}

# git diff --no-index needs both sides to exist; a missing side is diffed against an empty file.
$empty = Join-Path $OutDir 'empty'
[IO.File]::WriteAllText($empty, '')
$diffFile = Join-Path $OutDir 'forever-api.diff'
Push-Location $OutDir
try {
    $diff = foreach ($c in $changed) {
        $a = if ($c.Status -eq 'ADDED') { 'empty' } else { "baseline/$($c.Path)" }
        $b = if ($c.Status -eq 'REMOVED') { 'empty' } else { "head/$($c.Path)" }
        git -c core.autocrlf=false diff --no-index --no-color -U3 -- $a $b
    }
} finally {
    Pop-Location
}
[IO.File]::WriteAllLines($diffFile, [string[]]$diff, [Text.UTF8Encoding]::new($false))

Write-Host ''
Write-Host "Watched files changed ($($changed.Count)):"
foreach ($c in $changed) {
    $marker = "+++ b/head/$($c.Path)"
    $start = [array]::IndexOf([string[]]$diff, $marker)
    $lines = 0
    if ($start -ge 0) {
        for ($i = $start + 1; $i -lt $diff.Count -and $diff[$i] -notlike 'diff --git*'; $i++) {
            if ($diff[$i] -match '^[+-]') { $lines++ }
        }
    }
    $count = if ($start -ge 0) { "$lines changed lines" } else { 'see diff' }
    Write-Host ("  {0,-8} {1}  ({2})" -f $c.Status, $c.Path, $count)
}
Write-Host ''
Write-Host "Diff:    $diffFile"
Write-Host "Compare: https://github.com/$repo/compare/$Baseline...$head"
exit 1
