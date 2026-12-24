param([Parameter(Mandatory = $true)][string]$TestDirectory)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\assets\runtime\prompt-update.ps1"

# Keep the fixture for inspection. Never reuse an existing installation.
$root = (New-Item -ItemType Directory -Path $TestDirectory).FullName
$dir = (New-Item -ItemType Directory -Path "$root\prompts").FullName
$manifest = "$dir\manifest.json"
$source = (Resolve-Path "$PSScriptRoot\..\assets\runtime\cli-home\prompts").Path
$remote = Get-Content "$source\manifest.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$first = $remote.prompts[0]
Copy-Item -LiteralPath "$source\$($first.file)" -Destination $dir
$local = Get-Content "$source\manifest.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$local.prompts = @($first)
$local | ConvertTo-Json -Depth 5 | Set-Content $manifest -Encoding UTF8
$before = (Get-FileHash $manifest).Hash
foreach ($name in 'config.toml', 'api-key.dpapi', 'last-prompt.txt', 'prompts\custom.md') {
    Set-Content -LiteralPath "$root\$name" -Value 'sentinel' -NoNewline
}

function Get-PromptBytes($Client, $File, $Seconds) {
    if ($mode -eq 'offline') { throw 'offline' }
    if ($File -eq 'manifest.json') {
        return ,[Text.Encoding]::UTF8.GetBytes(($remote | ConvertTo-Json -Depth 5))
    }
    if ($mode -eq 'corrupt' -and $File -eq $remote.prompts[-1].file) { return ,[byte[]](1,2) }
    return ,[IO.File]::ReadAllBytes("$source\$File")
}

function Assert-Rejected($pattern) {
    try {
        Invoke-PromptUpdate $root -Apply
        throw 'Unexpected success'
    } catch { if ($_.Exception.Message -notmatch $pattern) { throw } }
    if ((Get-FileHash $manifest).Hash -ne $before -or (Get-ChildItem $dir -Force).Count -ne 3) {
        throw 'Failed update changed the installation'
    }
}

$mode = 'offline'
Assert-Rejected 'offline'
$mode = 'corrupt'
Assert-Rejected 'SHA-256'
$mode = 'normal'
$originalFile = $first.file
$first.file = '../config.toml'
Assert-Rejected '条目无效'
$first.file = $originalFile
$sha = $first.sha256
$first.sha256 = '0' * 64
Assert-Rejected '同名文件冲突'
$first.sha256 = $sha
Invoke-PromptUpdate $root -Automatic
if ((Get-FileHash $manifest).Hash -ne $before) { throw 'Automatic check wrote changes' }
Invoke-PromptUpdate $root -Apply
if ((Get-Content $manifest -Raw -Encoding UTF8 | ConvertFrom-Json).prompts.Count -ne $remote.prompts.Count) {
    throw 'Manifest not activated'
}
Invoke-PromptUpdate $root -Apply
$backups = @(Get-ChildItem $dir -Filter '*.bak')
if ($backups.Count -ne 1 -or (Get-FileHash $backups[0].FullName).Hash -ne $before) { throw 'Bad backup' }
foreach ($p in $remote.prompts) {
    if ((Get-FileHash "$dir\$($p.file)").Hash -ne $p.sha256) { throw 'Bad prompt' }
}
foreach ($name in 'config.toml', 'api-key.dpapi', 'last-prompt.txt', 'prompts\custom.md') {
    if ((Get-Content -LiteralPath "$root\$name" -Raw) -ne 'sentinel') { throw "Changed $name" }
}
Write-Host 'PASS'
