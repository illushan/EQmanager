<#
  Make-Release.ps1 - make an EQmanager release on Windows (PowerShell is built into Windows 10 and 11).
  The same as make_release.py, for a PC without Python.

  Right-click this file > Run with PowerShell, or in PowerShell:
    .\Make-Release.ps1 -Version 1.33 -Owner YOUR-GITHUB-NAME -Source "C:\...\lua\EQmanager" -Notes "what changed"

  It makes .\release\EQmanager-<version>.zip and .\release\latest.json:
    - init.lua must say that version (local VERSION = '1.33');
    - personal*.lua is left out (your own settings);
    - update-source.txt gets your GitHub address, so players' EQmanager knows where to look;
    - words from private-words.txt (your toons' names) are listed where they are found;
    - the zip has paths with / (tar.exe and every unzip read it right).
  If Windows says scripts are not allowed:  powershell -ExecutionPolicy Bypass -File .\Make-Release.ps1 ...
#>
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$Owner,
    [string]$Repo = 'EQmanager',
    [string]$Source = (Join-Path $PSScriptRoot '..\EQmanager'),
    [string]$Notes = '',
    [string]$Out = (Join-Path $PSScriptRoot 'release')
)
$ErrorActionPreference = 'Stop'
$Source = (Resolve-Path $Source).Path
$initPath = Join-Path $Source 'init.lua'
if (-not (Test-Path $initPath)) { throw "No init.lua in $Source" }
$init = [IO.File]::ReadAllText($initPath)
if ($init -notmatch "local VERSION = '([^']+)'") { throw 'init.lua has no "local VERSION = ..." line' }
if ($Matches[1] -ne $Version) { throw "init.lua says $($Matches[1]), not $Version - change VERSION in init.lua first" }

New-Item -ItemType Directory -Force -Path $Out | Out-Null
$zipName = "EQmanager-$Version.zip"
$zipPath = Join-Path $Out $zipName
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
$base = "https://github.com/$Owner/$Repo/releases"
$sourceLine = "$base/latest/download/latest.json"

$words = @()
$pw = Join-Path $PSScriptRoot 'private-words.txt'
if (Test-Path $pw) { $words = Get-Content $pw | Where-Object { $_.Trim() -ne '' -and -not $_.StartsWith('#') } | ForEach-Object { $_.Trim() } }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
$count = 0
$found = @{}
try {
    Get-ChildItem -Path $Source -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($Source.Length).TrimStart('\', '/').Replace('\', '/')
        $name = $_.Name.ToLower()
        if (($name.StartsWith('personal') -and $name.EndsWith('.lua')) -or $rel -match '(^|/)\.git/' -or $name -eq 'thumbs.db' -or $name -eq 'desktop.ini') { return }
        $bytes = [IO.File]::ReadAllBytes($_.FullName)
        if ($rel -eq 'update-source.txt') { $bytes = [Text.Encoding]::ASCII.GetBytes("# Where EQmanager looks for updates (Setup > Updates).`r`n$sourceLine`r`n") }
        if ($words.Count -gt 0 -and $rel -match '\.(lua|md|txt)$') {
            $text = [Text.Encoding]::UTF8.GetString($bytes)
            foreach ($w in $words) {
                $c = ([regex]::Matches($text, '(?<![A-Za-z])' + [regex]::Escape($w) + '(?![a-z])', 'IgnoreCase')).Count
                if ($c -gt 0) { if (-not $found[$rel]) { $found[$rel] = @() }; $found[$rel] += "$w x$c" }
            }
        }
        $entry = $zip.CreateEntry('EQmanager/' + $rel, [IO.Compression.CompressionLevel]::Optimal)
        $s = $entry.Open(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
        $count++
    }
} finally { $zip.Dispose() }

$sha = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLower()
$manifest = [ordered]@{
    name = 'EQmanager'; version = $Version; date = (Get-Date -Format 'yyyy-MM-dd')
    zip = "$base/download/v$Version/$zipName"; sha256 = $sha; notes = $Notes
}
$json = $manifest | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $Out 'latest.json'), $json, (New-Object Text.UTF8Encoding($false)))   # no BOM

Write-Host "Made $zipName ($count files, SHA-256 $sha) and latest.json in $Out"
Write-Host "Players get updates from: $sourceLine"
if ($found.Count -gt 0) {
    Write-Host "`nWords from private-words.txt in the release (check before you publish):" -ForegroundColor Yellow
    foreach ($k in ($found.Keys | Sort-Object)) { Write-Host "  ${k}: $($found[$k] -join ', ')" -ForegroundColor Yellow }
}
Write-Host "`nNext: on GitHub, make a release with the tag v$Version and attach $zipName and latest.json."
