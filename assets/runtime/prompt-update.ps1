function Get-PromptBytes {
    param($Client, [string]$File, [int]$Seconds)

    $base = 'https://raw.githubusercontent.com/timeance/codex-pojia-launcher/main/assets/runtime/cli-home/prompts'
    try {
        $task = $Client.GetByteArrayAsync("$base/$File")
        if (-not $task.Wait($Seconds * 1000)) { throw 'Timeout' }
        return ,$task.Result
    } catch {
        throw "无法从 GitHub 下载 $File，请检查网络后重试。"
    }
}

function Assert-PromptManifest {
    param($Data)

    if ($Data -is [array] -or $Data.schema_version -ne 1 -or
        $Data.repository -isnot [string] -or $Data.commit -isnot [string] -or
        $Data.default_prompt -isnot [string] -or
        $Data.repository -cne 'https://github.com/MDX-Tom/gpt-instruct' -or
        $Data.commit -cnotmatch '\A[0-9a-f]{40}\z' -or
        $Data.prompts -isnot [array] -or $Data.prompts.Count -notin (1..64) -or
        $Data.default_prompt -cne $Data.prompts[0].id) {
        throw '不支持的远端提示词清单。'
    }
    $ids = @{}
    $files = @{}
    foreach ($item in $Data.prompts) {
        if ($item.file -isnot [string] -or $item.file -cnotmatch '\Agpt-[a-z0-9.-]{1,100}\.md\z' -or
            $item.id -isnot [string] -or $item.id -cnotmatch '\Agpt-[a-z0-9.-]{1,80}\z' -or
            $item.sha256 -isnot [string] -or $item.sha256 -cnotmatch '\A[0-9a-f]{64}\z' -or
            $item.label -isnot [string] -or $item.label -notmatch '\A[^\p{C}]{1,100}\z' -or
            $item.version -isnot [string] -or $item.version -notmatch '\A[a-z0-9.-]{1,40}\z' -or
            $ids.ContainsKey($item.id) -or $files.ContainsKey($item.file)) {
            throw '远端提示词条目无效或重复。'
        }
        $ids[$item.id] = $true
        $files[$item.file] = $true
    }
}

function Invoke-PromptUpdate {
    param([string]$HomePath, [switch]$Apply, [switch]$Automatic)

    $dir = Join-Path $HomePath 'prompts'
    $path = Join-Path $dir 'manifest.json'
    foreach ($target in $HomePath, $dir, $path) {
        if ((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw '更新路径包含链接，已停止更新。'
        }
    }
    $before = (Get-FileHash -LiteralPath $path -ErrorAction Stop).Hash
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $client = [Net.Http.HttpClient]::new($handler)
    $client.MaxResponseContentBufferSize = 1MB
    $seconds = if ($Automatic) { 2 } else { 20 }
    $stage = $null
    $lock = $null
    try {
        $bytes = Get-PromptBytes $client 'manifest.json' $seconds
        try { $remote = [Text.UTF8Encoding]::new($false, $true).GetString($bytes) | ConvertFrom-Json }
        catch { throw 'GitHub 返回的清单不是有效的 UTF-8 JSON。' }
        Assert-PromptManifest $remote
        $same = $before -eq (Get-FileHash -InputStream ([IO.MemoryStream]::new($bytes))).Hash
        if (-not $Apply) {
            if (-not $same) { Write-Host '提示词清单有更新，请使用启动入口的 -Update 参数更新。' -ForegroundColor Yellow }
            elseif (-not $Automatic) { Write-Host '提示词清单已是最新。' }
            return
        }

        try {
            $lock = [IO.FileStream]::new((Join-Path $dir '.update.lock'),
                [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None,
                1, [IO.FileOptions]::DeleteOnClose)
        } catch { throw '无法取得更新锁，请检查目录权限或等待其他更新完成。' }
        $stage = Join-Path $dir ('.update-' + [guid]::NewGuid().ToString('N'))
        [IO.Directory]::CreateDirectory($stage) | Out-Null
        $pending = @()
        foreach ($item in $remote.prompts) {
            $file = Join-Path $dir $item.file
            if (Test-Path -LiteralPath $file) {
                if (((Get-Item -LiteralPath $file -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                    (Get-FileHash -LiteralPath $file).Hash -ne $item.sha256) {
                    throw "本地同名文件冲突，未覆盖：$($item.file)"
                }
                continue
            }
            $temp = Join-Path $stage $item.file
            [IO.File]::WriteAllBytes($temp, (Get-PromptBytes $client $item.file $seconds))
            if ((Get-FileHash -LiteralPath $temp).Hash -ne $item.sha256) {
                throw "下载文件 SHA-256 校验失败：$($item.file)"
            }
            $pending += $item.file
        }
        if ($same -and !$pending.Count) { Write-Host '提示词已是最新，校验通过。'; return }

        # Publish immutable files first. The manifest is the only activation point.
        $candidate = Join-Path $stage 'manifest.json'
        [IO.File]::WriteAllBytes($candidate, $bytes)
        if ((Get-FileHash -LiteralPath $path).Hash -ne $before) { throw '本地清单已变化，请重新更新。' }
        foreach ($name in $pending) {
            [IO.File]::Move((Join-Path $stage $name), (Join-Path $dir $name))
        }
        if (!$same) {
            $backup = Join-Path $dir ('manifest.' + [guid]::NewGuid().ToString('N') + '.bak')
            [IO.File]::Replace($candidate, $path, $backup)
            Write-Host "旧清单备份：$backup"
        }
        Write-Host "提示词更新完成，共 $($remote.prompts.Count) 项。"
    } finally {
        $client.Dispose()
        if ($lock) { $lock.Dispose() }
        if ($stage -and [IO.Directory]::Exists($stage)) {
            foreach ($file in [IO.Directory]::GetFiles($stage)) { [IO.File]::Delete($file) }
            [IO.Directory]::Delete($stage)
        }
    }
}
