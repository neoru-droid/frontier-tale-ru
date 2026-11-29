<#
Frontier Tale - Ручная установка русификатора v1.5 без запуска .exe
Открытый текстовый скрипт: объединяет русские строки из payload\ft_ru_payload.json
с файлом FrontierTale_Data\StreamingAssets\Localization\en_US.json, сохраняя резервную
копию оригинала и контрольную сумму SHA-256 в ru_backup_orig\backup_manifest.json.
Сетевых обращений и скрытых действий нет - весь код читается в Блокноте.

Использование:
  install-manual.bat                           Интерактивное меню
  install-manual.bat --install [путь]          Установка русификатора
  install-manual.bat --uninstall [путь]        Откат и возврат оригинала
  install-manual.bat --status [путь]           Проверка состояния
  install-manual.bat --game-dir <путь>         Явно указать папку игры
#>
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CliArgs = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName System.Web.Extensions

$script:AppId = 4829780
$script:ModVersion = "1.5.0"
$script:DefaultGameFolder = "FrontierTale"
$script:AltGameFolder = "Frontier Tale"
$script:GameExeName = "FrontierTale.exe"
$script:EnJsonRel = "FrontierTale_Data\StreamingAssets\Localization\en_US.json"
$script:SchemaFileName = "UserGameStatsSchema_4829780.bin"
$script:BackupFolderName = "ru_backup_orig"
$script:ManifestFileName = "backup_manifest.json"
$script:SiteUrl = "https://neoru-droid.github.io/?utm_source=installer&utm_medium=manual&utm_campaign=frontier_tale"
$script:TelegramUrl = "https://t.me/neoru_droid"
$script:BoostyUrl = "https://boosty.to/cd_tixo/posts/486ebb53-422d-4023-9da7-b1fdbc0b2a7f?utm_source=installer&utm_medium=manual&utm_campaign=frontier_tale"
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$script:PlaceholderRegex = [regex]'\{[^{}]+\}'
$script:RichTagRegex = [regex]'<[^>]+>'
$script:CyrillicWordRegex = [regex]'[А-Яа-яЁё]{3,}'
$script:VdfPathRegex = [regex]'"path"\s+"([^"]+)"'
$script:AcfDirRegex = [regex]'"installdir"\s+"([^"]+)"'
$script:JsonEscapeRegex = [regex]'["\\\x00-\x1f]'
$script:JsonEscapeEval = [System.Text.RegularExpressions.MatchEvaluator]{
    param([System.Text.RegularExpressions.Match]$m)
    $code = [int]$m.Value[0]
    switch ($code) {
        34 { return '\"' }
        92 { return '\\' }
        8  { return '\b' }
        12 { return '\f' }
        10 { return '\n' }
        13 { return '\r' }
        9  { return '\t' }
        default { return ('\u{0:x4}' -f $code) }
    }
}

function Show-Usage {
    Write-Host "Frontier Tale - Ручной установщик русификатора v1.5 (без .exe)"
    Write-Host ""
    Write-Host "Использование:"
    Write-Host "  install-manual.bat                           Интерактивное меню"
    Write-Host "  install-manual.bat --status [параметры]      Проверка состояния и путей"
    Write-Host "  install-manual.bat --install [параметры]     Установка русификатора"
    Write-Host "  install-manual.bat --uninstall [параметры]   Возврат оригинальных файлов"
    Write-Host ""
    Write-Host "Параметры:"
    Write-Host "  --game-dir <путь>   Путь к папке FrontierTale"
    Write-Host "  --steam-dir <путь>  Путь к папке клиента Steam"
}

function Trim-TrailingSlash([string]$path) {
    if ([string]::IsNullOrEmpty($path)) { return "" }
    $clean = $path.Trim().Trim('"')
    if ($clean.Length -le 3 -and $clean.EndsWith(":\", [System.StringComparison]::Ordinal)) {
        return $clean
    }
    return $clean.TrimEnd('\', '/')
}

function Safe-FileExists([string]$path) {
    if ([string]::IsNullOrWhiteSpace($path)) { return $false }
    try { return [System.IO.File]::Exists($path) } catch { return $false }
}

function Safe-DirExists([string]$path) {
    if ([string]::IsNullOrWhiteSpace($path)) { return $false }
    try { return [System.IO.Directory]::Exists($path) } catch { return $false }
}

function Safe-FullPath([string]$path) {
    try { return Trim-TrailingSlash ([System.IO.Path]::GetFullPath($path)) } catch { return Trim-TrailingSlash $path }
}

function New-JsonSerializer {
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    $ser.RecursionLimit = 64
    return $ser
}

function Get-Sha256Hex([byte[]]$bytes) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash($bytes)
        $sb = New-Object System.Text.StringBuilder(64)
        for ($i = 0; $i -lt $hash.Length; $i++) {
            [void]$sb.Append($hash[$i].ToString("x2", [System.Globalization.CultureInfo]::InvariantCulture))
        }
        return $sb.ToString()
    } finally {
        $sha.Dispose()
    }
}

function ConvertTo-JsonLiteral([string]$val) {
    if ([string]::IsNullOrEmpty($val)) { return '""' }
    return '"' + $script:JsonEscapeRegex.Replace($val, $script:JsonEscapeEval) + '"'
}

function Strip-Utf8Bom([string]$text) {
    if (-not [string]::IsNullOrEmpty($text) -and $text[0] -eq [char]0xFEFF) {
        return $text.Substring(1)
    }
    return $text
}

function Test-ValidGameDir([string]$dir) {
    if ([string]::IsNullOrWhiteSpace($dir)) { return $false }
    $clean = Trim-TrailingSlash $dir
    try {
        $exePath = [System.IO.Path]::Combine($clean, $script:GameExeName)
        $enPath = [System.IO.Path]::Combine($clean, $script:EnJsonRel)
        return (Safe-FileExists $exePath) -and (Safe-FileExists $enPath)
    } catch {
        return $false
    }
}

function Normalize-GameDir([string]$rawDir) {
    if ([string]::IsNullOrWhiteSpace($rawDir)) { return "" }
    $clean = Trim-TrailingSlash $rawDir
    if (Safe-FileExists $clean) {
        $clean = [System.IO.Path]::GetDirectoryName($clean)
    }
    if (Test-ValidGameDir $clean) { return Safe-FullPath $clean }
    $cur = $clean
    for ($depth = 0; $depth -lt 4 -and -not [string]::IsNullOrEmpty($cur); $depth++) {
        try { $cur = [System.IO.Path]::GetDirectoryName($cur) } catch { break }
        if (-not [string]::IsNullOrEmpty($cur) -and (Test-ValidGameDir $cur)) {
            return Safe-FullPath $cur
        }
    }
    return $clean
}

function Get-RegistrySteamRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    $probes = @(
        @("HKCU:\Software\Valve\Steam", "SteamPath"),
        @("HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "InstallPath"),
        @("HKLM:\SOFTWARE\Valve\Steam", "InstallPath")
    )
    foreach ($probe in $probes) {
        try {
            if (Test-Path -LiteralPath $probe[0]) {
                $props = Get-ItemProperty -LiteralPath $probe[0] -ErrorAction SilentlyContinue
                if ($null -ne $props) {
                    $propObj = $props.PSObject.Properties[$probe[1]]
                    if ($null -ne $propObj -and -not [string]::IsNullOrWhiteSpace([string]$propObj.Value)) {
                        $norm = Trim-TrailingSlash (([string]$propObj.Value) -replace '/', '\')
                        if (-not [string]::IsNullOrWhiteSpace($norm) -and -not $roots.Contains($norm)) {
                            $roots.Add($norm)
                        }
                    }
                }
            }
        } catch {
        }
    }
    return $roots
}

function Get-SafeLocalDrives {
    $roots = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($drv in [System.IO.DriveInfo]::GetDrives()) {
            try {
                if (($drv.DriveType -eq [System.IO.DriveType]::Fixed -or $drv.DriveType -eq [System.IO.DriveType]::Removable) -and $drv.IsReady) {
                    if (-not $roots.Contains($drv.Name)) { $roots.Add($drv.Name) }
                }
            } catch {
            }
        }
    } catch {
    }
    return $roots
}

function Add-LibraryGameCandidates([System.Collections.Generic.List[string]]$candidates, [string]$libRoot) {
    if ([string]::IsNullOrWhiteSpace($libRoot) -or -not (Safe-DirExists $libRoot)) { return }
    try {
        $steamapps = [System.IO.Path]::Combine($libRoot, "steamapps")
        if (-not (Safe-DirExists $steamapps)) { return }
        $commonDir = [System.IO.Path]::Combine($steamapps, "common")
        $acfPath = [System.IO.Path]::Combine($steamapps, "appmanifest_" + $script:AppId + ".acf")
        if (Safe-FileExists $acfPath) {
            $acfText = [System.IO.File]::ReadAllText($acfPath, [System.Text.Encoding]::UTF8)
            $m = $script:AcfDirRegex.Match($acfText)
            if ($m.Success -and -not [string]::IsNullOrWhiteSpace($m.Groups[1].Value)) {
                $candidates.Add([System.IO.Path]::Combine($commonDir, $m.Groups[1].Value))
            }
        }
        $candidates.Add([System.IO.Path]::Combine($commonDir, $script:DefaultGameFolder))
        $candidates.Add([System.IO.Path]::Combine($commonDir, $script:AltGameFolder))
    } catch {
    }
}

function Add-VdfLibraryCandidates([System.Collections.Generic.List[string]]$candidates, [string]$vdfPath) {
    if (-not (Safe-FileExists $vdfPath)) { return }
    try {
        $text = [System.IO.File]::ReadAllText($vdfPath, [System.Text.Encoding]::UTF8)
        foreach ($m in $script:VdfPathRegex.Matches($text)) {
            $rawVal = $m.Groups[1].Value
            $libRoot = Trim-TrailingSlash ($rawVal -replace '\\\\', '\')
            Add-LibraryGameCandidates $candidates $libRoot
        }
    } catch {
    }
}

function Find-SteamDirectory([string]$explicitSteamDir, [string]$hintGameDir) {
    if (-not [string]::IsNullOrWhiteSpace($explicitSteamDir)) {
        $clean = Trim-TrailingSlash $explicitSteamDir
        if (Safe-DirExists $clean) { return Safe-FullPath $clean }
        return ""
    }
    $cands = New-Object System.Collections.Generic.List[string]
    foreach ($r in @(Get-RegistrySteamRoots)) { if (-not [string]::IsNullOrWhiteSpace($r)) { $cands.Add($r) } }
    $pf86 = ${env:ProgramFiles(x86)}
    if (-not [string]::IsNullOrWhiteSpace($pf86)) { $cands.Add([System.IO.Path]::Combine($pf86, "Steam")) }
    $pf64 = $env:ProgramFiles
    if (-not [string]::IsNullOrWhiteSpace($pf64)) { $cands.Add([System.IO.Path]::Combine($pf64, "Steam")) }
    if (-not [string]::IsNullOrWhiteSpace($hintGameDir)) {
        try {
            $cleanHint = Trim-TrailingSlash $hintGameDir
            $commonDir = [System.IO.Directory]::GetParent($cleanHint)
            if ($null -ne $commonDir -and $commonDir.Name -ieq "common") {
                $saDir = $commonDir.Parent
                if ($null -ne $saDir -and $saDir.Name -ieq "steamapps" -and $null -ne $saDir.Parent) {
                    $cands.Add($saDir.Parent.FullName)
                }
            }
        } catch {
        }
    }
    foreach ($drv in @(Get-SafeLocalDrives)) {
        if (-not [string]::IsNullOrWhiteSpace($drv)) { $cands.Add([System.IO.Path]::Combine($drv, "Steam")) }
    }
    foreach ($c in $cands) {
        if (-not (Safe-DirExists $c)) { continue }
        $hasStats = Safe-DirExists ([System.IO.Path]::Combine($c, "appcache\stats"))
        $hasExe = Safe-FileExists ([System.IO.Path]::Combine($c, "steam.exe"))
        $hasVdf = Safe-FileExists ([System.IO.Path]::Combine($c, "steamapps\libraryfolders.vdf"))
        if ($hasStats -or $hasExe -or $hasVdf) {
            return Safe-FullPath $c
        }
    }
    return ""
}

function Find-GameDirectory([string]$explicitGameDir, [string]$steamDir, [string]$baseDir) {
    if (-not [string]::IsNullOrWhiteSpace($explicitGameDir)) {
        $norm = Normalize-GameDir $explicitGameDir
        if (Test-ValidGameDir $norm) { return $norm }
        return ""
    }
    $candidates = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($steamDir)) {
        Add-LibraryGameCandidates $candidates $steamDir
        Add-VdfLibraryCandidates $candidates ([System.IO.Path]::Combine($steamDir, "steamapps\libraryfolders.vdf"))
    }
    foreach ($r in @(Get-RegistrySteamRoots)) {
        if ([string]::IsNullOrWhiteSpace($r)) { continue }
        Add-LibraryGameCandidates $candidates $r
        Add-VdfLibraryCandidates $candidates ([System.IO.Path]::Combine($r, "steamapps\libraryfolders.vdf"))
    }
    $pf86 = ${env:ProgramFiles(x86)}
    if (-not [string]::IsNullOrWhiteSpace($pf86)) {
        $defSteam = [System.IO.Path]::Combine($pf86, "Steam")
        Add-LibraryGameCandidates $candidates $defSteam
        Add-VdfLibraryCandidates $candidates ([System.IO.Path]::Combine($defSteam, "steamapps\libraryfolders.vdf"))
    }
    foreach ($drv in @(Get-SafeLocalDrives)) {
        if ([string]::IsNullOrWhiteSpace($drv)) { continue }
        $steamLib = [System.IO.Path]::Combine($drv, "SteamLibrary")
        $steamRoot = [System.IO.Path]::Combine($drv, "Steam")
        Add-LibraryGameCandidates $candidates $steamLib
        Add-VdfLibraryCandidates $candidates ([System.IO.Path]::Combine($steamLib, "steamapps\libraryfolders.vdf"))
        Add-LibraryGameCandidates $candidates $steamRoot
        Add-VdfLibraryCandidates $candidates ([System.IO.Path]::Combine($steamRoot, "steamapps\libraryfolders.vdf"))
        $gamesDir = [System.IO.Path]::Combine($drv, "Games")
        $candidates.Add([System.IO.Path]::Combine($gamesDir, $script:DefaultGameFolder))
        $candidates.Add([System.IO.Path]::Combine($gamesDir, $script:AltGameFolder))
    }
    if (-not [string]::IsNullOrWhiteSpace($baseDir)) {
        $candidates.Add($baseDir)
        try {
            $parentDir = [System.IO.Path]::GetDirectoryName($baseDir)
            if (-not [string]::IsNullOrWhiteSpace($parentDir)) { $candidates.Add($parentDir) }
        } catch {
        }
    }

    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($cand in $candidates) {
        if ([string]::IsNullOrWhiteSpace($cand) -or -not $seen.Add($cand)) { continue }
        if (Test-ValidGameDir $cand) { return Safe-FullPath $cand }
    }
    return ""
}

function Assert-GameClosed([string]$gameDir) {
    $targetExe = [System.IO.Path]::Combine($gameDir, $script:GameExeName)
    $procs = @(Get-Process -Name "FrontierTale" -ErrorAction SilentlyContinue)
    foreach ($p in $procs) {
        $modPath = $null
        try {
            if ($null -ne $p.MainModule) { $modPath = $p.MainModule.FileName }
        } catch {
            $modPath = $null
        }
        if ($null -eq $modPath -or [string]::Equals($modPath, $targetExe, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw ("Игра Frontier Tale сейчас запущена (PID " + $p.Id + "). Закройте игру перед установкой или возвратом оригинала.")
        }
    }
}

function Read-PayloadBundle([string]$baseDir) {
    $payloadDir = [System.IO.Path]::Combine($baseDir, "payload")
    $payloadPath = [System.IO.Path]::Combine($payloadDir, "ft_ru_payload.json")
    if (-not (Safe-FileExists $payloadPath)) {
        throw "Не найден файл payload\ft_ru_payload.json. Распакуйте архив целиком вместе с папкой payload\ и запустите снова."
    }
    $rawText = Strip-Utf8Bom ([System.IO.File]::ReadAllText($payloadPath, [System.Text.Encoding]::UTF8))
    $ser = New-JsonSerializer
    $root = $ser.DeserializeObject($rawText)
    if ($null -eq $root -or -not ($root -is [System.Collections.IDictionary]) -or -not $root.ContainsKey("lang")) {
        throw "Некорректный формат файла payload\ft_ru_payload.json."
    }
    $rawLang = $root["lang"]
    if ($null -eq $rawLang -or -not ($rawLang -is [System.Collections.IDictionary])) {
        throw "В файле payload\ft_ru_payload.json отсутствует секция lang."
    }
    $langMap = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([System.StringComparer]::Ordinal)
    foreach ($entry in $rawLang.GetEnumerator()) {
        $k = [string]$entry.Key
        $v = if ($null -eq $entry.Value) { "" } else { [System.Convert]::ToString($entry.Value, [System.Globalization.CultureInfo]::InvariantCulture) }
        $langMap[$k] = $v
    }
    if ($langMap.Count -eq 0) {
        throw "В файле payload\ft_ru_payload.json пустой словарь перевода."
    }
    $ver = if ($root.ContainsKey("version") -and $null -ne $root["version"]) { [string]$root["version"] } else { $script:ModVersion }
    $aid = if ($root.ContainsKey("app_id") -and $null -ne $root["app_id"]) { [int]$root["app_id"] } else { $script:AppId }
    return [PSCustomObject]@{
        Version = $ver
        AppId   = $aid
        Lang    = $langMap
    }
}

function Test-ContainsCyrillicValues([byte[]]$jsonBytes) {
    try {
        $text = Strip-Utf8Bom ($script:Utf8NoBom.GetString($jsonBytes))
        $ser = New-JsonSerializer
        $dict = $ser.DeserializeObject($text)
        if ($null -eq $dict -or -not ($dict -is [System.Collections.IDictionary])) { return $false }
        $values = 0
        $hits = 0
        foreach ($entry in $dict.GetEnumerator()) {
            $val = $entry.Value -as [string]
            if ([string]::IsNullOrEmpty($val)) { continue }
            $values++
            if ($script:CyrillicWordRegex.IsMatch($val)) { $hits++ }
        }
        $threshold = [Math]::Max(1, [int][Math]::Floor($values / 100))
        return ($hits -ge $threshold)
    } catch {
        return $false
    }
}

function Test-RegexMultisetEqual([regex]$pattern, [string]$a, [string]$b) {
    $ma = $pattern.Matches($a)
    $mb = $pattern.Matches($b)
    if ($ma.Count -ne $mb.Count) { return $false }
    if ($ma.Count -eq 0) { return $true }
    $ta = New-Object string[] $ma.Count
    $tb = New-Object string[] $mb.Count
    for ($i = 0; $i -lt $ma.Count; $i++) {
        $ta[$i] = $ma[$i].Value
        $tb[$i] = $mb[$i].Value
    }
    [Array]::Sort($ta, [System.StringComparer]::Ordinal)
    [Array]::Sort($tb, [System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $ta.Length; $i++) {
        if (-not [string]::Equals($ta[$i], $tb[$i], [System.StringComparison]::Ordinal)) {
            return $false
        }
    }
    return $true
}

function Test-ValidReplacement([string]$enVal, [string]$ruVal) {
    if ($null -eq $ruVal) { return $false }
    if ($enVal.Length -gt 0 -and $ruVal.Length -eq 0) { return $false }
    return (Test-RegexMultisetEqual $script:PlaceholderRegex $enVal $ruVal) `
        -and (Test-RegexMultisetEqual $script:RichTagRegex $enVal $ruVal)
}

function Merge-RussianIntoEnJson([byte[]]$cleanEnBytes, $payloadLang) {
    $cleanText = Strip-Utf8Bom ($script:Utf8NoBom.GetString($cleanEnBytes))
    $ser = New-JsonSerializer
    $baseMap = $ser.DeserializeObject($cleanText)
    if ($null -eq $baseMap -or -not ($baseMap -is [System.Collections.IDictionary])) {
        throw "Некорректный формат JSON в Localization\en_US.json."
    }

    $keys = New-Object 'System.Collections.Generic.List[string]'
    foreach ($k in $baseMap.Keys) { $keys.Add([string]$k) }

    $sb = New-Object System.Text.StringBuilder($cleanText.Length + 131072)
    [void]$sb.Append("{`n")

    $total = $keys.Count
    $translated = 0
    $preserved = 0

    for ($i = 0; $i -lt $total; $i++) {
        $key = $keys[$i]
        $rawVal = $baseMap[$key]
        $enVal = if ($null -eq $rawVal) { "" } else { [System.Convert]::ToString($rawVal, [System.Globalization.CultureInfo]::InvariantCulture) }
        $chosen = $enVal
        if ($null -ne $payloadLang -and $payloadLang.ContainsKey($key)) {
            $ruCand = [string]$payloadLang[$key]
            if (Test-ValidReplacement $enVal $ruCand) {
                $chosen = $ruCand
                $translated++
            } else {
                $preserved++
            }
        } else {
            $preserved++
        }

        [void]$sb.Append("  ")
        [void]$sb.Append((ConvertTo-JsonLiteral $key))
        [void]$sb.Append(": ")
        [void]$sb.Append((ConvertTo-JsonLiteral $chosen))
        if ($i -lt ($total - 1)) {
            [void]$sb.Append(",")
        }
        [void]$sb.Append("`n")
    }

    [void]$sb.Append("}`n")
    return [PSCustomObject]@{
        Bytes          = $script:Utf8NoBom.GetBytes($sb.ToString())
        TotalKeys      = $total
        TranslatedKeys = $translated
        PreservedKeys  = $preserved
    }
}

function Read-BackupManifest([string]$manifestPath) {
    if (-not (Safe-FileExists $manifestPath)) { return $null }
    try {
        $raw = Strip-Utf8Bom ([System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8))
        $ser = New-JsonSerializer
        $doc = $ser.DeserializeObject($raw)
        if ($null -eq $doc -or -not ($doc -is [System.Collections.IDictionary])) { return $null }
        return $doc
    } catch {
        return $null
    }
}

function Find-ManifestRecord($manifest, [string]$kind, [string]$relPath) {
    if ($null -eq $manifest -or -not $manifest.ContainsKey("files")) { return $null }
    $filesObj = $manifest["files"]
    if ($null -eq $filesObj) { return $null }
    $normTarget = ($relPath -replace '/', '\')
    foreach ($item in @($filesObj)) {
        if (-not ($item -is [System.Collections.IDictionary])) { continue }
        $k = if ($item.ContainsKey("target_kind")) { [string]$item["target_kind"] } else { "" }
        $r = if ($item.ContainsKey("rel_path")) { ([string]$item["rel_path"]) -replace '/', '\' } else { "" }
        if ([string]::Equals($k, $kind, [System.StringComparison]::OrdinalIgnoreCase) -and [string]::Equals($r, $normTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $item
        }
    }
    return $null
}

function Test-HasValidBackup([string]$gameDir) {
    if (-not (Test-ValidGameDir $gameDir)) { return $false }
    $manifestPath = [System.IO.Path]::Combine([System.IO.Path]::Combine($gameDir, $script:BackupFolderName), $script:ManifestFileName)
    $m = Read-BackupManifest $manifestPath
    if ($null -eq $m -or -not $m.ContainsKey("files")) { return $false }
    return (@($m["files"]).Count -gt 0)
}

function Test-RussifierInstalled([string]$gameDir) {
    if (-not (Test-HasValidBackup $gameDir)) { return $false }
    $manifestPath = [System.IO.Path]::Combine([System.IO.Path]::Combine($gameDir, $script:BackupFolderName), $script:ManifestFileName)
    $m = Read-BackupManifest $manifestPath
    $rec = Find-ManifestRecord $m "game" $script:EnJsonRel
    if ($null -eq $rec -or -not $rec.ContainsKey("patched_sha256")) { return $false }
    $livePath = [System.IO.Path]::Combine($gameDir, $script:EnJsonRel)
    if (-not (Safe-FileExists $livePath)) { return $false }
    try {
        $liveHash = Get-Sha256Hex ([System.IO.File]::ReadAllBytes($livePath))
        return [string]::Equals($liveHash, [string]$rec["patched_sha256"], [System.StringComparison]::OrdinalIgnoreCase)
    } catch {
        return $false
    }
}

function Ensure-ParentDir([string]$filePath) {
    $dir = [System.IO.Path]::GetDirectoryName($filePath)
    if (-not [string]::IsNullOrWhiteSpace($dir) -and -not (Safe-DirExists $dir)) {
        [void][System.IO.Directory]::CreateDirectory($dir)
    }
}

function Remove-DirForce([string]$dirPath) {
    if (-not (Safe-DirExists $dirPath)) { return }
    try {
        foreach ($f in [System.IO.Directory]::GetFiles($dirPath, "*", [System.IO.SearchOption]::AllDirectories)) {
            try {
                $attrs = [System.IO.File]::GetAttributes($f)
                if (($attrs -band [System.IO.FileAttributes]::ReadOnly) -ne 0) {
                    [System.IO.File]::SetAttributes($f, ($attrs -band (-bnot [System.IO.FileAttributes]::ReadOnly)))
                }
            } catch {
            }
        }
        [System.IO.Directory]::Delete($dirPath, $true)
    } catch {
    }
}

function Write-ViaStaging([string]$stagingRoot, [string]$relPath, [string]$targetPath, [byte[]]$content) {
    $stageFile = [System.IO.Path]::Combine($stagingRoot, ($relPath -replace '/', '\'))
    Ensure-ParentDir $stageFile
    [System.IO.File]::WriteAllBytes($stageFile, $content)

    Ensure-ParentDir $targetPath
    if (Safe-FileExists $targetPath) {
        $attrs = [System.IO.File]::GetAttributes($targetPath)
        if (($attrs -band [System.IO.FileAttributes]::ReadOnly) -ne 0) {
            [System.IO.File]::SetAttributes($targetPath, ($attrs -band (-bnot [System.IO.FileAttributes]::ReadOnly)))
        }
    }
    [System.IO.File]::Copy($stageFile, $targetPath, $true)
}

function Assert-NoLeftovers([string]$gameDir) {
    $locDir = [System.IO.Path]::Combine($gameDir, "FrontierTale_Data\StreamingAssets\Localization")
    if (-not (Safe-DirExists $locDir)) { return }
    foreach ($f in [System.IO.Directory]::GetFiles($locDir, "*", [System.IO.SearchOption]::AllDirectories)) {
        $ext = [System.IO.Path]::GetExtension($f)
        if ($ext -ieq ".bak" -or $ext -ieq ".tmp" -or $ext -ieq ".orig") {
            throw "Обнаружен временный файл в папке локализации: $f"
        }
    }
}

function Save-BackupManifest([string]$manifestPath, [string]$installerVersion, [int]$appId, [string]$createdUtc, [string]$updatedUtc, $steamSchemaSourcePath, [System.Collections.ArrayList]$filesList) {
    $sb = New-Object System.Text.StringBuilder(1024)
    $schemaJson = if ([string]::IsNullOrWhiteSpace([string]$steamSchemaSourcePath)) { "null" } else { ConvertTo-JsonLiteral ([string]$steamSchemaSourcePath) }
    [void]$sb.Append("{`r`n")
    [void]$sb.Append("  `"manifest_version`": 1,`r`n")
    [void]$sb.Append("  `"installer_version`": " + (ConvertTo-JsonLiteral $installerVersion) + ",`r`n")
    [void]$sb.Append("  `"app_id`": " + $appId + ",`r`n")
    [void]$sb.Append("  `"created_utc`": " + (ConvertTo-JsonLiteral $createdUtc) + ",`r`n")
    [void]$sb.Append("  `"updated_utc`": " + (ConvertTo-JsonLiteral $updatedUtc) + ",`r`n")
    [void]$sb.Append("  `"steam_schema_source_path`": " + $schemaJson + ",`r`n")
    [void]$sb.Append("  `"files`": [`r`n")
    for ($i = 0; $i -lt $filesList.Count; $i++) {
        $rec = $filesList[$i]
        $existedStr = if ([bool]$rec["existed_originally"]) { "true" } else { "false" }
        [void]$sb.Append("    {`r`n")
        [void]$sb.Append("      `"target_kind`": " + (ConvertTo-JsonLiteral ([string]$rec["target_kind"])) + ",`r`n")
        [void]$sb.Append("      `"rel_path`": " + (ConvertTo-JsonLiteral ([string]$rec["rel_path"])) + ",`r`n")
        [void]$sb.Append("      `"backup_rel_path`": " + (ConvertTo-JsonLiteral ([string]$rec["backup_rel_path"])) + ",`r`n")
        [void]$sb.Append("      `"orig_sha256`": " + (ConvertTo-JsonLiteral ([string]$rec["orig_sha256"])) + ",`r`n")
        [void]$sb.Append("      `"patched_sha256`": " + (ConvertTo-JsonLiteral ([string]$rec["patched_sha256"])) + ",`r`n")
        [void]$sb.Append("      `"existed_originally`": " + $existedStr + "`r`n")
        if ($i -lt ($filesList.Count - 1)) {
            [void]$sb.Append("    },`r`n")
        } else {
            [void]$sb.Append("    }`r`n")
        }
    }
    [void]$sb.Append("  ]`r`n")
    [void]$sb.Append("}`r`n")

    Ensure-ParentDir $manifestPath
    [System.IO.File]::WriteAllBytes($manifestPath, $script:Utf8NoBom.GetBytes($sb.ToString()))
}

function Invoke-Install([string]$baseDir, [string]$gameDir) {
    if (-not (Test-ValidGameDir $gameDir)) {
        throw "Папка игры не содержит FrontierTale.exe и Localization\en_US.json: $gameDir"
    }
    Assert-GameClosed $gameDir
    $payload = Read-PayloadBundle $baseDir

    $backupRoot = [System.IO.Path]::Combine($gameDir, $script:BackupFolderName)
    $manifestPath = [System.IO.Path]::Combine($backupRoot, $script:ManifestFileName)
    $stagingRoot = [System.IO.Path]::Combine($backupRoot, "_staging")
    $existingManifest = Read-BackupManifest $manifestPath

    $nowUtc = [DateTime]::UtcNow.ToString("o", [System.Globalization.CultureInfo]::InvariantCulture)
    $createdUtc = $nowUtc
    if ($null -ne $existingManifest -and $existingManifest.ContainsKey("created_utc") -and -not [string]::IsNullOrWhiteSpace([string]$existingManifest["created_utc"])) {
        $createdUtc = [string]$existingManifest["created_utc"]
    }

    Remove-DirForce $stagingRoot
    [void][System.IO.Directory]::CreateDirectory($stagingRoot)

    try {
        $livePath = [System.IO.Path]::Combine($gameDir, $script:EnJsonRel)
        $backupPath = [System.IO.Path]::Combine($backupRoot, $script:EnJsonRel)
        $prevRec = Find-ManifestRecord $existingManifest "game" $script:EnJsonRel

        $liveBytes = [System.IO.File]::ReadAllBytes($livePath)
        $liveSha = Get-Sha256Hex $liveBytes
        $liveHasCyr = Test-ContainsCyrillicValues $liveBytes

        $reuseBackup = $false
        if ($null -ne $prevRec -and (Safe-FileExists $backupPath)) {
            $prevOrigSha = if ($prevRec.ContainsKey("orig_sha256")) { [string]$prevRec["orig_sha256"] } else { "" }
            $prevPatchedSha = if ($prevRec.ContainsKey("patched_sha256")) { [string]$prevRec["patched_sha256"] } else { "" }
            $bakSha = Get-Sha256Hex ([System.IO.File]::ReadAllBytes($backupPath))
            if ([string]::Equals($bakSha, $prevOrigSha, [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($liveHasCyr `
                    -or [string]::Equals($liveSha, $prevPatchedSha, [System.StringComparison]::OrdinalIgnoreCase) `
                    -or [string]::Equals($liveSha, $prevOrigSha, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $reuseBackup = $true
                } else {
                    Write-Host "Обнаружено обновление игры в Steam для Localization\en_US.json: обновляется резервная копия."
                }
            }
        }

        if (-not $reuseBackup -and $liveHasCyr) {
            if (Safe-FileExists $backupPath) {
                $savedBytes = [System.IO.File]::ReadAllBytes($backupPath)
                if (-not (Test-ContainsCyrillicValues $savedBytes)) {
                    $reuseBackup = $true
                }
            }
            if (-not $reuseBackup) {
                throw "Файл Localization\en_US.json уже содержит русский текст, а чистая резервная копия оригинала отсутствует. Выполните проверку целостности файлов игры в Steam и запустите установку снова."
            }
        }

        if (-not $reuseBackup) {
            Ensure-ParentDir $backupPath
            [System.IO.File]::WriteAllBytes($backupPath, $liveBytes)
        }

        $cleanEnBytes = [System.IO.File]::ReadAllBytes($backupPath)
        $origSha = Get-Sha256Hex $cleanEnBytes

        $merged = Merge-RussianIntoEnJson $cleanEnBytes $payload.Lang
        Write-ViaStaging $stagingRoot $script:EnJsonRel $livePath $merged.Bytes
        $patchedSha = Get-Sha256Hex $merged.Bytes

        $writtenSha = Get-Sha256Hex ([System.IO.File]::ReadAllBytes($livePath))
        if (-not [string]::Equals($writtenSha, $patchedSha, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "Ошибка проверки SHA-256 после записи Localization\en_US.json."
        }

        $filesList = New-Object System.Collections.ArrayList
        [void]$filesList.Add(@{
            target_kind        = "game"
            rel_path           = $script:EnJsonRel
            backup_rel_path    = $script:EnJsonRel
            orig_sha256        = $origSha
            patched_sha256     = $patchedSha
            existed_originally = $true
        })

        $legacySchemaSource = $null
        $legacySchemaRec = Find-ManifestRecord $existingManifest "steam_schema" $script:SchemaFileName
        if ($null -ne $legacySchemaRec) {
            if ($existingManifest.ContainsKey("steam_schema_source_path")) {
                $legacySchemaSource = $existingManifest["steam_schema_source_path"]
            }
            [void]$filesList.Add($legacySchemaRec)
        }

        Save-BackupManifest $manifestPath $payload.Version $payload.AppId $createdUtc $nowUtc $legacySchemaSource $filesList

        if ($merged.PreservedKeys -gt 0) {
            Write-Host ("Обновлён Localization\en_US.json: переведено {0} из {1} ключей (сохранено новых строк обновления: {2})." -f $merged.TranslatedKeys, $merged.TotalKeys, $merged.PreservedKeys)
        } else {
            Write-Host ("Обновлён Localization\en_US.json: все ключи ({0}) переведены и проверены." -f $merged.TranslatedKeys)
        }
    } finally {
        Remove-DirForce $stagingRoot
    }

    Assert-NoLeftovers $gameDir
    Write-Host "Готово: русификатор Frontier Tale v1.5 установлен (без запуска .exe)."
    Write-Host "Резервная копия оригинала сохранена в: $backupRoot"
    Write-Host ""
    Write-Host "Все переводы и обновления:  $script:SiteUrl"
    Write-Host "Фиксы под патчи Steam:      $script:TelegramUrl"
    Write-Host "Поддержать перевод (Boosty): $script:BoostyUrl"
}

function Invoke-Uninstall([string]$gameDir, [string]$steamDir) {
    if (-not (Test-ValidGameDir $gameDir)) {
        throw "Папка игры не содержит FrontierTale.exe и Localization\en_US.json: $gameDir"
    }
    Assert-GameClosed $gameDir

    $backupRoot = [System.IO.Path]::Combine($gameDir, $script:BackupFolderName)
    $manifestPath = [System.IO.Path]::Combine($backupRoot, $script:ManifestFileName)
    if (-not (Safe-FileExists $manifestPath)) {
        throw "Резервная копия ru_backup_orig не найдена: оригинальные файлы уже используются."
    }

    $manifest = Read-BackupManifest $manifestPath
    if ($null -eq $manifest -or -not $manifest.ContainsKey("files")) {
        throw "Повреждён файл backup_manifest.json."
    }

    $stagingRoot = [System.IO.Path]::Combine($backupRoot, "_staging")
    Remove-DirForce $stagingRoot
    [void][System.IO.Directory]::CreateDirectory($stagingRoot)

    try {
        foreach ($rec in @($manifest["files"])) {
            if (-not ($rec -is [System.Collections.IDictionary])) { continue }
            $kind = if ($rec.ContainsKey("target_kind")) { [string]$rec["target_kind"] } else { "game" }
            $relPath = $(if ($rec.ContainsKey("rel_path")) { [string]$rec["rel_path"] } else { "" }) -replace '/', '\'
            $bakRelPath = $(if ($rec.ContainsKey("backup_rel_path")) { [string]$rec["backup_rel_path"] } else { "" }) -replace '/', '\'
            $origSha = if ($rec.ContainsKey("orig_sha256")) { [string]$rec["orig_sha256"] } else { "" }
            $existed = if ($rec.ContainsKey("existed_originally")) { [bool]$rec["existed_originally"] } else { $true }

            if ([string]::Equals($kind, "game", [System.StringComparison]::OrdinalIgnoreCase)) {
                $targetPath = [System.IO.Path]::Combine($gameDir, $relPath)
                if (-not $existed) {
                    if (Safe-FileExists $targetPath) { [System.IO.File]::Delete($targetPath) }
                    continue
                }
                $backupFile = [System.IO.Path]::Combine($backupRoot, $bakRelPath)
                if (-not (Safe-FileExists $backupFile)) {
                    throw "Отсутствует файл резервной копии: $backupFile"
                }
                $origBytes = [System.IO.File]::ReadAllBytes($backupFile)
                if (-not [string]::IsNullOrEmpty($origSha)) {
                    $bakHash = Get-Sha256Hex $origBytes
                    if (-not [string]::Equals($bakHash, $origSha, [System.StringComparison]::OrdinalIgnoreCase)) {
                        throw "Несовпадение контрольной суммы SHA-256 резервной копии $relPath."
                    }
                }
                Write-ViaStaging $stagingRoot $relPath $targetPath $origBytes
                if (-not [string]::IsNullOrEmpty($origSha)) {
                    $restoredHash = Get-Sha256Hex ([System.IO.File]::ReadAllBytes($targetPath))
                    if (-not [string]::Equals($restoredHash, $origSha, [System.StringComparison]::OrdinalIgnoreCase)) {
                        throw "Несовпадение контрольной суммы SHA-256 после восстановления $relPath."
                    }
                }
            }
            elseif ([string]::Equals($kind, "steam_schema", [System.StringComparison]::OrdinalIgnoreCase)) {
                $schemaTarget = ""
                if (-not [string]::IsNullOrWhiteSpace($steamDir)) {
                    $statsDir = [System.IO.Path]::Combine($steamDir, "appcache\stats")
                    if (Safe-DirExists $statsDir) {
                        $schemaTarget = [System.IO.Path]::Combine($statsDir, $script:SchemaFileName)
                    }
                }
                if ([string]::IsNullOrWhiteSpace($schemaTarget) -and $manifest.ContainsKey("steam_schema_source_path") -and $null -ne $manifest["steam_schema_source_path"]) {
                    $schemaTarget = [string]$manifest["steam_schema_source_path"]
                }
                $backupSchema = [System.IO.Path]::Combine($backupRoot, $bakRelPath)
                if (-not [string]::IsNullOrWhiteSpace($schemaTarget) -and (Safe-FileExists $backupSchema)) {
                    $schemaParent = [System.IO.Path]::GetDirectoryName($schemaTarget)
                    if (-not [string]::IsNullOrWhiteSpace($schemaParent) -and (Safe-DirExists $schemaParent)) {
                        $origSchema = [System.IO.File]::ReadAllBytes($backupSchema)
                        if (-not [string]::IsNullOrEmpty($origSha)) {
                            $sHash = Get-Sha256Hex $origSchema
                            if (-not [string]::Equals($sHash, $origSha, [System.StringComparison]::OrdinalIgnoreCase)) {
                                throw "Несовпадение контрольной суммы SHA-256 резервной копии схемы достижений."
                            }
                        }
                        try {
                            Write-ViaStaging $stagingRoot $bakRelPath $schemaTarget $origSchema
                            Write-Host "Восстановлена оригинальная схема достижений Steam."
                        } catch {
                            Write-Host "Примечание: нет прав записи в папку Steam ($schemaTarget). Оригинальные файлы игры восстановлены."
                        }
                    }
                }
            }
        }
    } finally {
        Remove-DirForce $stagingRoot
    }

    Remove-DirForce $backupRoot
    if (Safe-DirExists $backupRoot) {
        throw "Не удалось полностью удалить папку резервной копии: $backupRoot"
    }

    Assert-NoLeftovers $gameDir
    Write-Host "Готово: оригинальные файлы Frontier Tale полностью восстановлены."
}

function Show-Status([string]$gameDir, [string]$steamDir) {
    $valid = Test-ValidGameDir $gameDir
    $installed = $valid -and (Test-RussifierInstalled $gameDir)
    $hasManifest = $valid -and (Test-HasValidBackup $gameDir)

    Write-Host ("GameDir: " + $(if ($valid) { $gameDir } else { "NOT_FOUND" }))
    Write-Host ("SteamDir: " + $(if (-not [string]::IsNullOrWhiteSpace($steamDir)) { $steamDir } else { "NOT_FOUND" }))
    Write-Host ("Installed: " + $(if ($installed) { "true" } else { "false" }))
    Write-Host ("BackupManifest: " + $(if ($hasManifest) { "present" } else { "absent" }))
    return $(if ($valid) { 0 } else { 2 })
}

# --- Parse CLI arguments ---
$mode = "interactive"
$explicitGameDir = ""
$explicitSteamDir = ""
$showHelp = $false

for ($i = 0; $i -lt $CliArgs.Count; $i++) {
    $a = [string]$CliArgs[$i]
    if ($a -ieq "--help" -or $a -ieq "-h" -or $a -ieq "/?") { $showHelp = $true }
    elseif ($a -ieq "--install" -or $a -ieq "-install") { $mode = "install" }
    elseif ($a -ieq "--uninstall" -or $a -ieq "-uninstall" -or $a -ieq "--restore" -or $a -ieq "-restore") { $mode = "uninstall" }
    elseif ($a -ieq "--status" -or $a -ieq "-status") { $mode = "status" }
    elseif (($a -ieq "--game-dir" -or $a -ieq "-gamedir") -and ($i + 1) -lt $CliArgs.Count) { $explicitGameDir = [string]$CliArgs[++$i] }
    elseif ($a -match '^--game-dir=(.+)$') { $explicitGameDir = $Matches[1] }
    elseif (($a -ieq "--steam-dir" -or $a -ieq "-steamdir") -and ($i + 1) -lt $CliArgs.Count) { $explicitSteamDir = [string]$CliArgs[++$i] }
    elseif ($a -match '^--steam-dir=(.+)$') { $explicitSteamDir = $Matches[1] }
    elseif ([string]::IsNullOrWhiteSpace($explicitGameDir) -and -not $a.StartsWith("-")) { $explicitGameDir = $a }
    else {
        Write-Error ("Неизвестный аргумент: " + $a)
        exit 1
    }
}

if ($showHelp) {
    Show-Usage
    exit 0
}

$scriptDir = Trim-TrailingSlash ([System.IO.Path]::GetDirectoryName($MyInvocation.MyCommand.Path))
$interactive = ($mode -eq "interactive")

try {
    $steamDir = Find-SteamDirectory $explicitSteamDir $explicitGameDir
    $gameDir = Find-GameDirectory $explicitGameDir $steamDir $scriptDir
    if ([string]::IsNullOrWhiteSpace($steamDir) -and (Test-ValidGameDir $gameDir)) {
        $steamDir = Find-SteamDirectory "" $gameDir
    }

    if ($mode -eq "status") {
        $code = Show-Status $gameDir $steamDir
        exit $code
    }

    if (-not (Test-ValidGameDir $gameDir)) {
        if (-not $interactive) {
            throw "Папка игры Frontier Tale не найдена. Укажите путь: install-manual.bat --$mode --game-dir `"C:\...\FrontierTale`""
        }
        Write-Host "============================================================"
        Write-Host "Frontier Tale - Ручная установка русификатора v1.5 (без .exe)"
        Write-Host "============================================================"
        $entered = [string](Read-Host "Укажите путь к папке FrontierTale (можно перетащить папку сюда)")
        $gameDir = Normalize-GameDir $entered
        if (-not (Test-ValidGameDir $gameDir)) {
            throw "В указанной папке нет FrontierTale.exe и Localization\en_US.json: $gameDir"
        }
        if ([string]::IsNullOrWhiteSpace($steamDir)) {
            $steamDir = Find-SteamDirectory "" $gameDir
        }
    }

    if ($mode -eq "install") {
        Invoke-Install $scriptDir $gameDir
        exit 0
    }
    if ($mode -eq "uninstall") {
        Invoke-Uninstall $gameDir $steamDir
        exit 0
    }

    while ($true) {
        $stateText = if (Test-RussifierInstalled $gameDir) { "Установлен" } else { "Не установлен" }
        Write-Host ""
        Write-Host "============================================================"
        Write-Host "Frontier Tale - Русификатор v1.5 (ручной режим, без .exe)"
        Write-Host "Папка игры: $gameDir"
        Write-Host "Статус:     $stateText"
        Write-Host "------------------------------------------------------------"
        Write-Host "  1 - Установить / обновить русификатор"
        Write-Host "  2 - Удалить русификатор и вернуть оригинал"
        Write-Host "  3 - Статус"
        Write-Host "  0 - Выход"
        $choice = ([string](Read-Host "Выберите действие [1/2/3/0]")).Trim()
        if ($choice -eq "0" -or $choice -ieq "q") {
            break
        }
        elseif ($choice -eq "1") {
            try { Invoke-Install $scriptDir $gameDir } catch { Write-Host ("ОШИБКА: " + $_.Exception.Message) -ForegroundColor Red }
        }
        elseif ($choice -eq "2") {
            try { Invoke-Uninstall $gameDir $steamDir } catch { Write-Host ("ОШИБКА: " + $_.Exception.Message) -ForegroundColor Red }
        }
        elseif ($choice -eq "3") {
            [void](Show-Status $gameDir $steamDir)
        }
        else {
            Write-Host "Введите 1, 2, 3 или 0."
        }
    }
    exit 0
}
catch {
    Write-Error ("ОШИБКА: " + $_.Exception.Message)
    if ($interactive) { Read-Host "Нажмите Enter для выхода" | Out-Null }
    exit 1
}
