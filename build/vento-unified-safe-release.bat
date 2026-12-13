@echo off
setlocal
chcp 65001 >nul
title Vento Unified Safe Release
set "VENTO_UNIFIED_BAT_PATH=%~f0"
set "VENTO_UNIFIED_BAT_DIR=%~dp0"
set "VENTO_UNIFIED_CLI_ARGS=%*"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $lines = [System.IO.File]::ReadAllLines($env:VENTO_UNIFIED_BAT_PATH, [System.Text.Encoding]::UTF8); $idx = [Array]::IndexOf($lines, '# === POWERSHELL_PAYLOAD_START ==='); if ($idx -lt 0) { Write-Error 'Payload marker not found!'; exit 1 };$code = ($lines[($idx + 1)..($lines.Length - 1)] -join [Environment]::NewLine); & ([ScriptBlock]::Create($code))"
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if not "%EXIT_CODE%"=="0" (
    echo ============================================================================
    echo   [KRITIK HATA] Unified Safe Release islemi durduruldu! ^(Kod: %EXIT_CODE%^)
    echo   Sahadaki verileri ve lisans uyumunu korumak icin islem iptal edildi.
    echo ============================================================================
) else (
    echo ============================================================================
    echo   [BASARILI] Istenen islem ve guvenlik denetimleri tamamlandi!
    echo ============================================================================
)
echo.
if "%~1"=="" pause
exit /b %EXIT_CODE%

# === POWERSHELL_PAYLOAD_START ===
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ---------------------------------------------------------------------------
# Yardimci Fonksiyonlar & Cikti Formatlama
# ---------------------------------------------------------------------------
function Write-Section([string]$Title) {
    Write-Host ""
    Write-Host "============================================================================" -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "============================================================================" -ForegroundColor DarkCyan
}

function Write-SubHeader([string]$Title) {
    Write-Host "`n  ---> $Title" -ForegroundColor Magenta
}

function Write-Pass([string]$Message) { Write-Host "  [OK] $Message" -ForegroundColor Green }
function Write-WarnMsg([string]$Message) { Write-Host "  [UYARI] $Message" -ForegroundColor Yellow }

function Write-Utf8NoBom([string]$FilePath, [string]$Content) {
    $Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($FilePath, $Content,$Utf8NoBom)
}

function Initialize-ReleaseLogs {
    $script:LogsDir = Join-Path $script:BatDir 'logs'
    $script:ActiveStepLog = $null
    [System.IO.Directory]::CreateDirectory($script:LogsDir) | Out-Null
    # Keep only the latest run: wipe previous step logs before writing fresh ones.
    Get-ChildItem -LiteralPath $script:LogsDir -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like '*.log' } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    Write-Host ("  Adim loglari          : " + $script:LogsDir) -ForegroundColor Gray
    Append-PipelineLog 'RUN_START'
}

function Write-StepLog([string]$LogName, [string]$Content) {
    if ([string]::IsNullOrWhiteSpace($script:LogsDir)) { return }
    $safeName = ($LogName -replace '[\\/:*?"<>|]', '_').Trim()
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = 'step' }
    Write-Utf8NoBom -FilePath (Join-Path $script:LogsDir ($safeName + '.log')) -Content $(if ($null -eq $Content) { '' } else { $Content })
}

function Append-PipelineLog([string]$Message) {
    if ([string]::IsNullOrWhiteSpace($script:LogsDir)) { return }
    $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath (Join-Path $script:LogsDir 'pipeline.log') -Value $line -Encoding utf8
}

function Enter-PipelineStep([string]$StepName) {
    $script:ActiveStepLog = $StepName
    Append-PipelineLog ("ENTER $StepName")
}

function Exit-PipelineStep([string]$StepName, [string]$Result = 'PASS') {
    Append-PipelineLog ("EXIT  $StepName result=$Result")
    if ($script:ActiveStepLog -eq $StepName) { $script:ActiveStepLog = $null }
}

$script:VersionBackups = [ordered]@{}
$script:ReleaseCommitted = $false

function Save-VersionBackup([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or $script:VersionBackups.Contains($Path)) { return }
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $script:VersionBackups[$Path] = [System.IO.File]::ReadAllBytes($Path)
    }
}

# Puts version files back to their pre-run bytes when no package was published (idempotent).
function Restore-VersionBackups {
    if ($script:ReleaseCommitted -or $script:VersionBackups.Count -eq 0) { return }
    $restored = New-Object System.Collections.Generic.List[string]
    foreach ($path in @($script:VersionBackups.Keys)) {
        try {
            [System.IO.File]::WriteAllBytes($path, [byte[]]$script:VersionBackups[$path])
            $restored.Add($path)
        } catch {
            Write-Host "  [UYARI] Surum dosyasi geri alinamadi: $path ($($_.Exception.Message))" -ForegroundColor Yellow
        }
    }
    $script:VersionBackups.Clear()
    if ($restored.Count -gt 0) {
        Write-Host "  [GERI ALINDI] Derleme basarisiz/iptal: surum dosyalari calisma oncesi haline getirildi:" -ForegroundColor Yellow
        foreach ($p in $restored) { Write-Host "    - $p" -ForegroundColor Yellow }
        Append-PipelineLog ("VERSION_ROLLBACK files=" + ($restored -join ';'))
    }
}

function Write-FailAndExit([string]$Message) {
    Write-Host "`n  [HATA] $Message" -ForegroundColor Red
    Restore-VersionBackups
    $active = $script:ActiveStepLog
    if (-not [string]::IsNullOrWhiteSpace($script:LogsDir)) {
        $errBody = @(
            'result=FAIL'
            "active_step=$active"
            "error=$Message"
        ) -join [Environment]::NewLine
        Write-StepLog -LogName 'error' -Content $errBody
        if (-not [string]::IsNullOrWhiteSpace($active)) {
            $stepPath = Join-Path $script:LogsDir ($active + '.log')
            if (Test-Path -LiteralPath $stepPath) {
                Add-Content -LiteralPath $stepPath -Value ([Environment]::NewLine + $errBody) -Encoding utf8
            } else {
                Write-StepLog -LogName $active -Content $errBody
            }
        }
        Append-PipelineLog ("FAIL  active=$active error=$Message")
    }
    exit 1
}

function Invoke-LoggedCommand {
    param(
        [Parameter(Mandatory = $true)][string]$LogName,
        [Parameter(Mandatory = $true)][scriptblock]$Command
    )
    Enter-PipelineStep $LogName
    # Native tools (flutter analyze/test/build) write diagnostics to stderr.
    # With $ErrorActionPreference=Stop those lines become terminating ErrorRecords
    # and the catch path used to overwrite step logs with only "result=FAIL".
    #
    # Stream stdout/stderr to the console AND the step log as each line arrives.
    # Do NOT assign @(& $Command 2>&1) — that buffers until process exit (no live
    # feedback during long flutter test / apk steps).
    $prevEap = $ErrorActionPreference
    $exitCode = 1
    $safeName = ($LogName -replace '[\\/:*?"<>|]', '_').Trim()
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = 'step' }
    if ([string]::IsNullOrWhiteSpace($script:LogsDir)) {
        Write-FailAndExit 'Invoke-LoggedCommand: LogsDir is not initialized.'
    }
    $logPath = Join-Path $script:LogsDir ($safeName + '.log')
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $writer = $null
    try {
        $writer = New-Object System.IO.StreamWriter($logPath, $false, $utf8NoBom)
        $writer.AutoFlush = $true
        $ErrorActionPreference = 'Continue'
        & $Command 2>&1 | ForEach-Object {
            if ($null -eq $_) { return }
            $line = if ($_ -is [System.Management.Automation.ErrorRecord]) {
                [string]$_.ToString()
            } else {
                [string]$_
            }
            Write-Host $line
            $writer.WriteLine($line)
        }
        if ($null -eq $LASTEXITCODE) { $exitCode = 0 } else { $exitCode = [int]$LASTEXITCODE }
    } catch {
        $exLine = "exception=$($_.Exception.Message)"
        Write-Host $exLine
        if ($null -ne $writer) { $writer.WriteLine($exLine) }
        if (-not [string]::IsNullOrWhiteSpace($_.ScriptStackTrace)) {
            Write-Host $_.ScriptStackTrace
            if ($null -ne $writer) { $writer.WriteLine($_.ScriptStackTrace) }
        }
        if ($null -eq $LASTEXITCODE) { $exitCode = 1 } else { $exitCode = [int]$LASTEXITCODE }
        if ($exitCode -eq 0) { $exitCode = 1 }
    } finally {
        $ErrorActionPreference = $prevEap
        $result = if ([int]$exitCode -eq 0) { 'PASS' } else { 'FAIL' }
        if ($null -ne $writer) {
            try {
                $writer.WriteLine('')
                $writer.WriteLine("exit_code=$exitCode")
                $writer.WriteLine("result=$result")
            } catch { }
            try { $writer.Dispose() } catch { }
            $writer = $null
        } else {
            # Writer failed to open — still persist FAIL/PASS footer via Write-StepLog.
            Write-StepLog -LogName $LogName -Content (@('', "exit_code=$exitCode", "result=$result") -join [Environment]::NewLine)
        }
        Exit-PipelineStep $LogName $result
    }
    return [int]$exitCode
}

function Clear-ConsoleMenuLines([int]$StartTop, [int]$LineCount) {
    $width = [Math]::Max(1, [Console]::WindowWidth - 1)
    $blank = (' ' * $width)
    $maxTop = [Console]::BufferHeight - 1
    for ($i = 0; $i -lt $LineCount; $i++) {
        $row = $StartTop + $i
        if ($row -gt $maxTop) { break }
        [Console]::SetCursorPosition(0, $row)
        [Console]::Write($blank)
    }
}

function Read-ConsoleMenu {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [Parameter(Mandatory = $true)][object[]]$Items,
        [int]$DefaultIndex = 0,
        [string]$Footer = 'Ok tuslari ile gezinin, Enter ile onaylayin.',
        [switch]$AllowCancel
    )
    if ($null -eq $Items -or $Items.Count -eq 0) {
        throw 'Read-ConsoleMenu: secenek listesi bos olamaz.'
    }
    $safeDefault = [Math]::Max(0, [Math]::Min($DefaultIndex, $Items.Count - 1))
    if (-not ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected)) {
        return [string]$Items[$safeDefault].Id
    }

    $index = $safeDefault
    $headerLines = 2
    $footerLines = if ([string]::IsNullOrWhiteSpace($Footer)) { 1 } else { 2 }
    $lineCount = $headerLines + $Items.Count + $footerLines
    for ($i = 0; $i -lt $lineCount; $i++) { Write-Host '' }
    $startTop = [Console]::CursorTop - $lineCount
    if ($startTop -lt 0) { $startTop = 0 }
    $prevCursorVisible = $true
    try { $prevCursorVisible = [Console]::CursorVisible } catch { $prevCursorVisible = $true }
    try {
        try { [Console]::CursorVisible = $false } catch { }
        while ($true) {
            Clear-ConsoleMenuLines -StartTop $startTop -LineCount $lineCount
            [Console]::SetCursorPosition(0, $startTop)
            Write-Host "  $Title" -ForegroundColor Yellow
            Write-Host ''
            for ($i = 0; $i -lt $Items.Count; $i++) {
                $text = [string]$Items[$i].Text
                if ($i -eq $index) {
                    Write-Host ("  > " + $text) -ForegroundColor Black -BackgroundColor Cyan
                } else {
                    Write-Host ("    " + $text) -ForegroundColor Gray
                }
            }
            if (-not [string]::IsNullOrWhiteSpace($Footer)) {
                Write-Host ''
                $footerText = $Footer
                if ($AllowCancel) { $footerText = $footerText + '  [Q] Iptal' }
                Write-Host ("  " + $footerText) -ForegroundColor DarkGray
            }

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                ([ConsoleKey]::UpArrow) {
                    $index = ($index - 1 + $Items.Count) % $Items.Count
                    continue
                }
                ([ConsoleKey]::DownArrow) {
                    $index = ($index + 1) % $Items.Count
                    continue
                }
                ([ConsoleKey]::Home) {
                    $index = 0
                    continue
                }
                ([ConsoleKey]::End) {
                    $index = $Items.Count - 1
                    continue
                }
                ([ConsoleKey]::Enter) {
                    Clear-ConsoleMenuLines -StartTop $startTop -LineCount $lineCount
                    [Console]::SetCursorPosition(0, $startTop)
                    Write-Host ("  Secilen: " + [string]$Items[$index].Text) -ForegroundColor Green
                    return [string]$Items[$index].Id
                }
                ([ConsoleKey]::Escape) {
                    if ($AllowCancel) {
                        Clear-ConsoleMenuLines -StartTop $startTop -LineCount $lineCount
                        [Console]::SetCursorPosition(0, $startTop)
                        Write-Host '  Islem kullanici tarafindan iptal edildi.' -ForegroundColor Yellow
                        return 'CANCEL'
                    }
                    continue
                }
                default {
                    $ch = $key.KeyChar.ToString()
                    if ($AllowCancel -and ($ch -eq 'q' -or $ch -eq 'Q')) {
                        Clear-ConsoleMenuLines -StartTop $startTop -LineCount $lineCount
                        [Console]::SetCursorPosition(0, $startTop)
                        Write-Host '  Islem kullanici tarafindan iptal edildi.' -ForegroundColor Yellow
                        return 'CANCEL'
                    }
                    $hotkey = $ch.ToUpperInvariant()
                    for ($i = 0; $i -lt $Items.Count; $i++) {
                        $itemHotkey = [string]$Items[$i].Hotkey
                        if (-not [string]::IsNullOrWhiteSpace($itemHotkey) -and $itemHotkey.ToUpperInvariant() -eq $hotkey) {
                            $index = $i
                            break
                        }
                    }
                }
            }
        }
    } finally {
        try { [Console]::CursorVisible = $prevCursorVisible } catch { }
    }
}

# ---------------------------------------------------------------------------
# CLI Argumanlarini Ayristir
# ---------------------------------------------------------------------------
$CliTokens = @()
if (-not [string]::IsNullOrWhiteSpace($env:VENTO_UNIFIED_CLI_ARGS)) {
    $CliTokens = $env:VENTO_UNIFIED_CLI_ARGS.Trim() -split '\s+'
}

$VerifyOnly   = $CliTokens -contains '--verify-only'
$SelfTest     = $CliTokens -contains '--self-test'
$NoGit        = -not (($CliTokens -contains '--commit') -or ($CliTokens -contains '--push') -or ($CliTokens -contains '--no-push'))
if ($CliTokens -contains '--no-git') { $NoGit = $true }
$PreviousBuilds = @{}
$NoPush       = -not ($CliTokens -contains "--push")
$SkipCodegen  = $CliTokens -contains "--skip-codegen"
$NoOpenDist   = $CliTokens -contains "--no-open"
if ($SkipCodegen) { throw 'Guvenli release icin --skip-codegen desteklenmiyor.' }
if ($CliTokens -contains '--help') {
    Write-Host 'build.bat (or build\vento-unified-safe-release.bat) --pos|--keygen|--both [--pos-version X.Y.Z(+-test)+N] [--keygen-version X.Y.Z+N]'
    Write-Host '--test: TEST APK (demo seed ON, VP_DESIGN_DEMO_SEED + VP_AUTO_DEMO_SEED, X.Y.Z-test+N surum).'
    Write-Host '--release: RELEASE / saha SSOT APK (demo seed OFF, production packaging).'
    Write-Host 'Interactive: when neither --test nor --release is passed, the script asks first.'
    Write-Host '--verify-only: mevcut APKlari denetler; surum/derleme/Git islemi yapmaz.'
    Write-Host '--self-test: dahili sertifika, paket ve yayin testlerini calistirir.'
    Write-Host '--no-open, --commit, --push, --no-push (yerel commit), --no-git (varsayilan)'
    Write-Host 'Per-step logs: build\logs\ (latest run only; previous *.log files are deleted at start).'
    Write-Host 'Includes pipeline.log, error.log, *-version.log, analyze/test/apk logs when those steps run.'
    exit 0
}
$AllowedSwitches = @('--pos','--ventopos','--keygen','--both','--all','--pos-version','--keygen-version','--version','--verify-only','--self-test','--no-open','--no-push','--no-git','--commit','--push','--test','--release')
$VersionSpecPattern = '^\d+\.\d+\.\d+(?:-test)?\+[1-9]\d*$'
for ($argumentIndex = 0; $argumentIndex -lt $CliTokens.Count; $argumentIndex++) {
    $argument = $CliTokens[$argumentIndex]
    if ($AllowedSwitches -notcontains $argument) { throw "Bilinmeyen parametre: $argument" }
    if ($argument -in @('--pos-version','--keygen-version','--version')) {
        $argumentIndex++
        if ($argumentIndex -ge $CliTokens.Count -or $CliTokens[$argumentIndex] -notmatch $VersionSpecPattern) { throw 'Surum X.Y.Z+N veya X.Y.Z-test+N biciminde olmali.' }
    }
}
$BuildProfile = $null
if ($CliTokens -contains '--test') { $BuildProfile = 'TEST' }
if ($CliTokens -contains '--release') {
    if ($BuildProfile -eq 'TEST') { throw '--test ve --release birlikte kullanilamaz.' }
    $BuildProfile = 'RELEASE'
}

$TargetMode   = $null # "POS", "KEYGEN", "BOTH"
if (($CliTokens -contains "--both") -or ($CliTokens -contains "--all")) {
    $TargetMode = "BOTH"
} elseif (($CliTokens -contains "--pos") -and ($CliTokens -contains "--keygen")) {
    $TargetMode = "BOTH"
} elseif (($CliTokens -contains "--pos") -or ($CliTokens -contains "--ventopos")) {
    $TargetMode = "POS"
} elseif ($CliTokens -contains "--keygen") {
    $TargetMode = "KEYGEN"
}

$ForcedPosVersion    = $null
$ForcedKeygenVersion = $null
for ($i = 0; $i -lt $CliTokens.Count; $i++) {
    if ($CliTokens[$i] -eq "--pos-version" -and ($i + 1) -lt $CliTokens.Count) {
        $ForcedPosVersion = $CliTokens[$i + 1].Trim('"')
    }
    if ($CliTokens[$i] -eq "--keygen-version" -and ($i + 1) -lt $CliTokens.Count) {
        $ForcedKeygenVersion = $CliTokens[$i + 1].Trim('"')
    }
    if ($CliTokens[$i] -eq "--version" -and ($i + 1) -lt $CliTokens.Count) {
        # Tek hedef secildiginde genel --version bayragi destegi
        $v = $CliTokens[$i + 1].Trim('"')
        if ($TargetMode -eq "POS") { $ForcedPosVersion = $v }
        elseif ($TargetMode -eq "KEYGEN") { $ForcedKeygenVersion = $v }
    }
}

# ---------------------------------------------------------------------------
# Depo Tanima ve Otomatik Dizin Kesfi (ventoPOS & ventoPOS_Keygen)
# ---------------------------------------------------------------------------
function Test-IsPosRepo([string]$DirPath) {
    if ([string]::IsNullOrWhiteSpace($DirPath)) { return $false }
    $pub = Join-Path $DirPath "pubspec.yaml"
    $lic = Join-Path $DirPath "lib\core\license\license_constants.dart"
    if ((-not (Test-Path $pub)) -or (-not (Test-Path $lic))) { return $false }
    $pubTxt = [System.IO.File]::ReadAllText($pub, [System.Text.Encoding]::UTF8)
    return ($pubTxt -match '(?m)^name:\s*ventopos\b')
}

function Test-IsKeygenRepo([string]$DirPath) {
    if ([string]::IsNullOrWhiteSpace($DirPath)) { return $false }
    $pub = Join-Path $DirPath "pubspec.yaml"
    $kconst = Join-Path $DirPath "lib\core\constants\keygen_constants.dart"
    if ((-not (Test-Path $pub)) -or (-not (Test-Path $kconst))) { return $false }
    $pubTxt = [System.IO.File]::ReadAllText($pub, [System.Text.Encoding]::UTF8)
    return ($pubTxt -match '(?m)^name:\s*ventopos_keygen\b')
}

$BatDir = $env:VENTO_UNIFIED_BAT_DIR.TrimEnd('\', '/')
# Script lives under build\; umbrella repo root is its parent.
if ((Split-Path -Leaf $BatDir) -ieq 'build') {
    $UmbrellaRoot = Split-Path -Parent $BatDir
} else {
    $UmbrellaRoot = $BatDir
}
$SearchRoots = @($UmbrellaRoot)
if ($BatDir -ne $UmbrellaRoot) { $SearchRoots += $BatDir }
$ParentOfUmbrella = Split-Path -Parent $UmbrellaRoot
if (-not [string]::IsNullOrWhiteSpace($ParentOfUmbrella)) { $SearchRoots += $ParentOfUmbrella }

$PosRoot = $null
$KeygenRoot = $null

foreach ($root in $SearchRoots) {
    if ((-not $PosRoot) -and (Test-IsPosRepo $root)) { $PosRoot = $root }
    if ((-not $KeygenRoot) -and (Test-IsKeygenRepo $root)) { $KeygenRoot = $root }

    $SubDirs = Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue
    foreach ($sd in $SubDirs) {
        if ((-not $PosRoot) -and (Test-IsPosRepo $sd.FullName)) { $PosRoot = $sd.FullName }
        if ((-not $KeygenRoot) -and (Test-IsKeygenRepo $sd.FullName)) { $KeygenRoot = $sd.FullName }
    }
}

# Flutter & Dart ikililerini bul
$FlutterCandidates = @(
    "C:\Users\codeislife\.google\flutter\bin\flutter.bat",
    (Join-Path $env:USERPROFILE ".google\flutter\bin\flutter.bat")
)
$FlutterBin = $null
foreach ($cand in $FlutterCandidates) {
    if (Test-Path $cand) { $FlutterBin = $cand; break }
}
if (-not $FlutterBin) {
    $FlutterCmd = Get-Command "flutter" -ErrorAction SilentlyContinue
    if ($FlutterCmd) { $FlutterBin = $FlutterCmd.Source }
    else { Write-FailAndExit "Flutter bulunamadi! C:\Users\codeislife\.google\flutter\bin\flutter.bat veya PATH kontrol edin." }
}

$DartCandidates = @(
    "C:\Users\codeislife\.google\flutter\bin\dart.bat",
    (Join-Path $env:USERPROFILE ".google\flutter\bin\dart.bat")
)
$DartBin = $null
foreach ($cand in $DartCandidates) {
    if (Test-Path $cand) { $DartBin = $cand; break }
}
if (-not $DartBin) {
    $DartCmd = Get-Command "dart" -ErrorAction SilentlyContinue
    if ($DartCmd) { $DartBin = $DartCmd.Source } else { $DartBin = "dart" }
}

function Test-JavaHomeValid([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    $clean = $Path.Trim().Trim('"').TrimEnd('\', '/')
    if ([string]::IsNullOrWhiteSpace($clean)) { return $false }
    try { return [bool](Test-Path -LiteralPath (Join-Path $clean 'bin\java.exe') -PathType Leaf -ErrorAction Stop) } catch { return $false }
}

function Get-JavaMajorVersion([string]$Path) {
    $releaseFile = Join-Path $Path 'release'
    if (Test-Path -LiteralPath $releaseFile -PathType Leaf) {
        $versionLine = Select-String -LiteralPath $releaseFile -Pattern '^JAVA_VERSION="?(\d+)(?:\.(\d+))?' | Select-Object -First 1
        if ($versionLine) {
            $major = [int]$versionLine.Matches[0].Groups[1].Value
            if ($major -eq 1 -and $versionLine.Matches[0].Groups[2].Success) { $major = [int]$versionLine.Matches[0].Groups[2].Value }
            return $major
        }
    }
    return 0
}

# Session-only fallback: never writes user/machine environment variables.
function Initialize-JavaHomeFallback {
    $minJavaMajor = 17
    $current = $env:JAVA_HOME
    if (Test-JavaHomeValid $current) { return }
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($scope in @('User', 'Machine')) {
        $scoped = [Environment]::GetEnvironmentVariable('JAVA_HOME', $scope)
        if (-not [string]::IsNullOrWhiteSpace($scoped)) { $candidates.Add($scoped.Trim().Trim('"').TrimEnd('\', '/')) }
    }
    foreach ($studio in @(
        (Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Android Studio\jbr'),
        (Join-Path $env:ProgramFiles 'Android\Android Studio Preview\jbr')
    )) { if ($studio) { $candidates.Add($studio) } }
    foreach ($vendorRoot in @('Eclipse Adoptium', 'Java', 'Microsoft', 'Zulu', 'Amazon Corretto', 'BellSoft', 'Semeru')) {
        $vendorPath = Join-Path $env:ProgramFiles $vendorRoot
        if (Test-Path -LiteralPath $vendorPath -PathType Container) {
            Get-ChildItem -LiteralPath $vendorPath -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '^(jdk|jre)' } |
                Sort-Object Name -Descending |
                ForEach-Object { $candidates.Add($_.FullName) }
        }
    }
    $javaOnPath = Get-Command 'java' -ErrorAction SilentlyContinue
    if ($javaOnPath -and $javaOnPath.Source) {
        $candidates.Add((Split-Path -Parent (Split-Path -Parent $javaOnPath.Source)))
    }
    foreach ($candidate in ($candidates | Select-Object -Unique)) {
        if (-not (Test-JavaHomeValid $candidate)) { continue }
        if ((Get-JavaMajorVersion $candidate) -lt $minJavaMajor) { continue }
        $reason = if ([string]::IsNullOrWhiteSpace($current)) { 'JAVA_HOME tanimli degil' } else { "JAVA_HOME gecersiz ($current)" }
        Write-WarnMsg "$reason; bu oturum icin gecerli JDK kullaniliyor: $candidate"
        $env:JAVA_HOME = $candidate
        Append-PipelineLog "JAVA_HOME fallback: $candidate (reason=$reason)"
        return
    }
    Write-FailAndExit "Gecerli bir JDK ($minJavaMajor+) bulunamadi (JAVA_HOME='$current'). JDK 17+ kurup JAVA_HOME ayarlayin."
}

# Flutter prefers `flutter config jdk-dir` over JAVA_HOME and exports it to Gradle, so a dangling
# jdk-dir breaks assembleRelease even when JAVA_HOME is valid. Repair it only when it is broken.
function Repair-FlutterJdkDir {
    if (-not (Test-JavaHomeValid $env:JAVA_HOME)) { return }
    $configured = $null
    $configLines = @(& $FlutterBin config --list 2>$null)
    foreach ($configLine in $configLines) {
        if ([string]$configLine -match '^\s*jdk-dir:\s*(.+?)\s*$' -and $Matches[1] -notmatch '^\(Not set\)') {
            $configured = $Matches[1]
        }
    }
    if ([string]::IsNullOrWhiteSpace($configured) -or (Test-JavaHomeValid $configured)) { return }
    $target = $env:JAVA_HOME.Trim().Trim('"').TrimEnd('\', '/')
    Write-WarnMsg "flutter config jdk-dir gecersiz ($configured); gecerli JDK'ya guncelleniyor: $target"
    & $FlutterBin config --jdk-dir "$target" 2>&1 | Out-Null
    Append-PipelineLog "flutter jdk-dir repaired: $configured -> $target"
}

$script:BatDir = $BatDir
$script:UmbrellaRoot = $UmbrellaRoot
Initialize-ReleaseLogs
if (-not $VerifyOnly -and -not $SelfTest) { Initialize-JavaHomeFallback; Repair-FlutterJdkDir }

# ---------------------------------------------------------------------------
# Baslangic Ozeti ve Hedef Secim Menusu
# ---------------------------------------------------------------------------
Write-Section "VENTOPOS & KEYGEN UNIFIED SAFE RELEASE PIPELINE"
Write-Host ("  Umbrella Kok          : " + $UmbrellaRoot) -ForegroundColor Gray
Write-Host ("  ventoPOS Dizini        : " + $(if ($PosRoot) { $PosRoot } else { "[BULUNAMADI]" })) -ForegroundColor $(if ($PosRoot) { "Gray" } else { "Red" })
Write-Host ("  ventoPOS_Keygen Dizini : " + $(if ($KeygenRoot) { $KeygenRoot } else { "[BULUNAMADI]" })) -ForegroundColor $(if ($KeygenRoot) { "Gray" } else { "Red" })
Write-Host "  Flutter Yolu           : $FlutterBin" -ForegroundColor Gray

if (-not $PosRoot -and -not $KeygenRoot) {
    Write-FailAndExit "Ne ventoPOS ne de ventoPOS_Keygen klasoru bulunabildi! build\vento-unified-safe-release.bat umbrella kokunun altinda olmali."
}

if (-not $BuildProfile -and ($VerifyOnly -or $SelfTest)) { $BuildProfile = 'RELEASE' }
if (-not $BuildProfile) {
    Write-Host ""
    $profileItems = @(
        [pscustomobject]@{ Id = 'TEST'; Hotkey = 'T'; Text = '[T] TEST APK     (demo seed ON, X.Y.Z-test+N, temiz test telefonu)' }
        [pscustomobject]@{ Id = 'RELEASE'; Hotkey = 'R'; Text = '[R] RELEASE APK  (demo seed OFF, saha SSOT / production)' }
    )
    $ProfileChoice = Read-ConsoleMenu `
        -Title 'Bu derleme TEST mi, RELEASE mi?' `
        -Items $profileItems `
        -DefaultIndex 1 `
        -Footer 'TEST = demo veri otomatik yuklenir. RELEASE = saha paketleme.' `
        -AllowCancel
    switch ($ProfileChoice) {
        'TEST' { $BuildProfile = 'TEST' }
        'RELEASE' { $BuildProfile = 'RELEASE' }
        'CANCEL' { exit 0 }
        default { $BuildProfile = 'RELEASE' }
    }
}
$IsTestBuild = ($BuildProfile -eq 'TEST')
$PosDartDefines = @()
if ($IsTestBuild) {
    $PosDartDefines = @(
        '--dart-define=VP_DESIGN_DEMO_SEED=true',
        '--dart-define=VP_AUTO_DEMO_SEED=true'
    )
    Write-Host "  Derleme Profili        : TEST (demo seed ON + auto-seed)" -ForegroundColor Yellow
} else {
    Write-Host "  Derleme Profili        : RELEASE (demo seed OFF / saha SSOT)" -ForegroundColor Green
}

if (-not $TargetMode -and ($VerifyOnly -or $SelfTest)) { $TargetMode = "BOTH" }
if (-not $TargetMode) {
    Write-Host ""
    $appItems = @(
        [pscustomobject]@{ Id = 'POS'; Hotkey = '1'; Text = '[1] Sadece VentoPOS        (Musteri Saha Uygulamasi)' }
        [pscustomobject]@{ Id = 'KEYGEN'; Hotkey = '2'; Text = '[2] Sadece VentoPOS_Keygen (Yonetici Lisans Uretici)' }
        [pscustomobject]@{ Id = 'BOTH'; Hotkey = '3'; Text = '[3] Her Ikisini Birden     (VentoPOS + VentoPOS_Keygen)' }
    )
    $appDefault = 2
    if (-not ($PosRoot -and $KeygenRoot)) {
        if ($PosRoot) { $appDefault = 0 }
        elseif ($KeygenRoot) { $appDefault = 1 }
    }
    $MenuChoice = Read-ConsoleMenu `
        -Title 'Hangi uygulamayi derlemek ve yayinlamak istiyorsunuz?' `
        -Items $appItems `
        -DefaultIndex $appDefault `
        -Footer 'Ok tuslari ile gezinin, Enter ile onaylayin.' `
        -AllowCancel
    switch ($MenuChoice) {
        'POS' { $TargetMode = 'POS' }
        'KEYGEN' { $TargetMode = 'KEYGEN' }
        'BOTH' { $TargetMode = 'BOTH' }
        'CANCEL' { exit 0 }
        default {
            if ($PosRoot -and $KeygenRoot) { $TargetMode = 'BOTH' }
            elseif ($PosRoot) { $TargetMode = 'POS' }
            else { $TargetMode = 'KEYGEN' }
        }
    }
}

$BuildPos    = ($TargetMode -eq "POS" -or $TargetMode -eq "BOTH")
$BuildKeygen = ($TargetMode -eq "KEYGEN" -or $TargetMode -eq "BOTH")

if ($BuildPos -and (-not $PosRoot)) {
    Write-FailAndExit "VentoPOS secildi ancak ventoPOS proje klasoru bulunamadi!"
}
if ($BuildKeygen -and (-not $KeygenRoot)) {
    Write-FailAndExit "VentoPOS_Keygen secildi ancak ventoPOS_Keygen proje klasoru bulunamadi!"
}

# ---------------------------------------------------------------------------
# Ortak Yardimci: Surum Secici & APK Imza Dogrulayici
# ---------------------------------------------------------------------------
function ConvertFrom-VersionSpecText {
    param([string]$Spec)
    if ([string]::IsNullOrWhiteSpace($Spec)) { return $null }
    $trimmed = $Spec.Trim()
    if ($trimmed -notmatch '^(\d+)\.(\d+)\.(\d+)(?:-test)?\+(\d+)$') { return $null }
    $major = [int]$Matches[1]; $minor = [int]$Matches[2]; $patch = [int]$Matches[3]; $build = [int]$Matches[4]
    $hasTest = $trimmed -match '-test\+'
    $label = if ($hasTest) { '-test' } else { '' }
    return [pscustomobject]@{
        Major = $major
        Minor = $minor
        Patch = $patch
        Build = $build
        HasTestLabel = [bool]$hasTest
        Spec = "$major.$minor.$patch$label+$build"
        Rank = ([int64]$major * 1000000000L) + ([int64]$minor * 1000000L) + ([int64]$patch * 1000L) + [int64]$build
    }
}

function Get-HighestVersionRecord {
    param([object[]]$Records)
    $best = $null
    foreach ($record in @($Records | Where-Object { $null -ne $_ })) {
        if ($null -eq $best -or [int64]$record.Rank -gt [int64]$best.Rank) {
            $best = $record
        }
    }
    return $best
}

function Get-VersionRecordsFromApkNames {
    param(
        [string]$AppName,
        [string[]]$SearchRoots
    )
    $records = New-Object System.Collections.Generic.List[object]
    $pattern = ('^{0}-v(\d+)\.(\d+)\.(\d+)(?:-test)?-build(\d+)-(?:release|test)\.apk$' -f [regex]::Escape($AppName))
    foreach ($root in @($SearchRoots | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        Get-ChildItem -LiteralPath $root -Recurse -File -Filter ($AppName + '-v*.apk') -ErrorAction SilentlyContinue |
            ForEach-Object {
                $apkMatch = [regex]::Match($_.Name, $pattern)
                if ($apkMatch.Success) {
                    # Capture groups BEFORE any secondary -match (PowerShell $Matches is global).
                    $maj = $apkMatch.Groups[1].Value
                    $min = $apkMatch.Groups[2].Value
                    $pat = $apkMatch.Groups[3].Value
                    $bld = $apkMatch.Groups[4].Value
                    $label = if ($_.Name -like '*-test-build*-test.apk') { '-test' } else { '' }
                    $spec = "$maj.$min.$pat$label+$bld"
                    $parsed = ConvertFrom-VersionSpecText $spec
                    if ($null -ne $parsed) { $records.Add($parsed) }
                }
            }
    }
    return $records
}

function Get-HighestKnownVersionSpec {
    param(
        [string]$AppName,
        [string]$RepoDir,
        [string]$PubspecRaw,
        [string]$AppInfoPath = '',
        [string[]]$ExtraDistRoots = @()
    )
    $candidates = New-Object System.Collections.Generic.List[object]
    $fromPubspec = $null
    if ($PubspecRaw -match '(?m)^version:\s*(\d+\.\d+\.\d+(?:-test)?\+\d+)') {
        $fromPubspec = ConvertFrom-VersionSpecText $Matches[1]
        if ($null -ne $fromPubspec) { $candidates.Add($fromPubspec) }
    }
    if (-not [string]::IsNullOrWhiteSpace($AppInfoPath) -and (Test-Path -LiteralPath $AppInfoPath -PathType Leaf)) {
        $appInfoRaw = [IO.File]::ReadAllText($AppInfoPath)
        foreach ($token in @(
            [regex]::Match($appInfoRaw, "fallbackPubspecVersionSpec\s*=\s*'([^']+)'").Groups[1].Value,
            [regex]::Match($appInfoRaw, "appFullVersion\s*=\s*'([^']+)'").Groups[1].Value
        )) {
            $parsed = ConvertFrom-VersionSpecText $token
            if ($null -ne $parsed) { $candidates.Add($parsed) }
        }
    }
    $distRoots = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($RepoDir)) {
        $distRoots.Add((Join-Path $RepoDir 'dist'))
    }
    foreach ($extra in @($ExtraDistRoots)) {
        if (-not [string]::IsNullOrWhiteSpace($extra)) { $distRoots.Add($extra) }
    }
    foreach ($apkRecord in (Get-VersionRecordsFromApkNames -AppName $AppName -SearchRoots ($distRoots | Select-Object -Unique))) {
        $candidates.Add($apkRecord)
    }
    $highest = Get-HighestVersionRecord $candidates.ToArray()
    if ($null -eq $highest) {
        Write-FailAndExit "$AppName icin pubspec/AppInfo/dist APK kaynaklarindan surum okunamadi!"
    }
    return $highest
}

function Select-NextVersionSpec {
    param(
        [string]$AppName,
        [string]$RepoDir,
        [string]$PubspecRaw,
        [string]$ForcedSpec,
        [int]$PreviousBuild = 0,
        [string]$AppInfoPath = '',
        [string[]]$ExtraDistRoots = @(),
        [switch]$PreferTestLabel
    )
    $treeRecord = $null
    if ($PubspecRaw -match '(?m)^version:\s*(\d+\.\d+\.\d+(?:-test)?\+\d+)') {
        $treeRecord = ConvertFrom-VersionSpecText $Matches[1]
    }
    if ($null -eq $treeRecord) {
        Write-FailAndExit "$AppName pubspec.yaml icinde 'version: X.Y.Z+N' formati okunamadi!"
    }
    $CurFullSpec = $treeRecord.Spec
    $CurBuild = [int]$treeRecord.Build

    $highest = Get-HighestKnownVersionSpec `
        -AppName $AppName `
        -RepoDir $RepoDir `
        -PubspecRaw $PubspecRaw `
        -AppInfoPath $AppInfoPath `
        -ExtraDistRoots $ExtraDistRoots
    $baseline = Get-HighestVersionRecord @($treeRecord, $highest)
    $floorBuild = [Math]::Max([Math]::Max($CurBuild, [int]$PreviousBuild), [int]$baseline.Build)

    if (-not [string]::IsNullOrWhiteSpace($ForcedSpec)) {
        if ($ForcedSpec -notmatch '^\d+\.\d+\.\d+(?:-test)?\+(\d+)$') {
            throw "$AppName icin gecersiz surum formati: $ForcedSpec (Ornek: 1.1.0+15 veya 1.1.0-test+15)"
        }
        if ([int]$Matches[1] -le $floorBuild) {
            throw "$AppName yeni build numarasi ($($Matches[1])) bilinen en yuksek buildden ($floorBuild) buyuk olmali!"
        }
        return $ForcedSpec
    }

    # Reuse a prepared working-tree bump only when it STRICTLY clears HEAD,
    # PreviousBuild floor, AND the highest known SSOT (pubspec/AppInfo/dist).
    # Equal-to-highest means that build was already suggested/built — bump again.
    $HeadBuild = -1
    $HeadFullSpec = $null
    if (Get-Command "git" -ErrorAction SilentlyContinue) {
        Push-Location $RepoDir
        $PrevEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = "Continue"
            $HeadPub = (& git show HEAD:pubspec.yaml 2>$null | Out-String)
            if ($LASTEXITCODE -eq 0 -and $HeadPub -match '(?m)^version:\s*(\d+\.\d+\.\d+(?:-test)?\+\d+)') {
                $headRecord = ConvertFrom-VersionSpecText $Matches[1]
                if ($null -ne $headRecord) {
                    $HeadFullSpec = $headRecord.Spec
                    $HeadBuild = [int]$headRecord.Build
                }
            }
        } finally {
            $ErrorActionPreference = $PrevEap
            Pop-Location
        }
    }

    if (
        $HeadBuild -ge 0 -and
        $CurBuild -gt $HeadBuild -and
        $CurBuild -gt $PreviousBuild -and
        [int64]$treeRecord.Rank -gt [int64]$highest.Rank
    ) {
        Write-Host "  [$AppName] Calisma agacinda surum zaten artirilmis ($HeadFullSpec -> $CurFullSpec)." -ForegroundColor Cyan
        if ($PreferTestLabel -and $CurFullSpec -notmatch '-test\+') {
            return ($CurFullSpec -replace '\+', '-test+')
        }
        return $CurFullSpec
    }

    $NextBuild = $floorBuild + 1
    $label = if ($PreferTestLabel) { '-test' } else { '' }
    $baseMajor = [int]$baseline.Major
    $baseMinor = [int]$baseline.Minor
    $basePatch = [int]$baseline.Patch
    # Default: same x.y.z, build +1 (never re-offer the highest known build).
    $SuggestedBuild = "$baseMajor.$baseMinor.$basePatch$label+$NextBuild"
    $SuggestedPatch = "$baseMajor.$baseMinor.$($basePatch + 1)$label+$NextBuild"
    $SuggestedMinor = "$baseMajor.$($baseMinor + 1).0$label+$NextBuild"
    $SuggestedMajor = "$($baseMajor + 1).0.0$label+$NextBuild"

    Write-Host ""
    if ($baseline.Spec -ne $CurFullSpec) {
        Write-Host "  [$AppName] Pubspec/agac : $CurFullSpec" -ForegroundColor DarkYellow
        Write-Host "  [$AppName] Bilinen max : $($highest.Spec) (pubspec + AppInfo + dist APK)" -ForegroundColor Cyan
    }
    Write-Host "  [$AppName] Mevcut Surum : $($baseline.Spec)  -->  Varsayilan Yeni Surum : $SuggestedBuild" -ForegroundColor Yellow
    $versionItems = @(
        [pscustomobject]@{ Id = 'BUILD'; Hotkey = 'B'; Text = "[B] Build  ($SuggestedBuild)" }
        [pscustomobject]@{ Id = 'PATCH'; Hotkey = 'P'; Text = "[P] Patch  ($SuggestedPatch)" }
        [pscustomobject]@{ Id = 'MINOR'; Hotkey = 'M'; Text = "[M] Minor  ($SuggestedMinor)" }
        [pscustomobject]@{ Id = 'MAJOR'; Hotkey = 'J'; Text = "[J] Major  ($SuggestedMajor)" }
        [pscustomobject]@{ Id = 'CUSTOM'; Hotkey = 'O'; Text = $(if ($PreferTestLabel) { '[O] Ozel Gir (X.Y.Z-test+N)' } else { '[O] Ozel Gir (X.Y.Z+N)' }) }
    )
    $Sel = Read-ConsoleMenu `
        -Title "[$AppName] Surum secimi" `
        -Items $versionItems `
        -DefaultIndex 0 `
        -Footer 'Ok tuslari ile gezinin, Enter ile onaylayin. Ayni build tekrar onerilmez.'
    switch ($Sel) {
        'PATCH' { return $SuggestedPatch }
        'MINOR' { return $SuggestedMinor }
        'MAJOR' { return $SuggestedMajor }
        'CUSTOM' {
            $hint = if ($PreferTestLabel) { 'X.Y.Z-test+N' } else { 'X.Y.Z+N' }
            $formatHelp = "Gecerli format: $hint (ornek: 3.3.6+84 veya 3.3.6-test+84). Build ayiraci '+' olmali; '3.3.6-test-84' gecersizdir."
            while ($true) {
                $CustomInput = (Read-Host "  [$AppName] Yeni surumu girin ($hint)").Trim()
                if ($CustomInput -notmatch '^\d+\.\d+\.\d+(?:-test)?\+(\d+)$') {
                    Write-Host "  [HATA] $AppName gecersiz surum formati: $CustomInput" -ForegroundColor Red
                    Write-Host "  [IPUCU] $formatHelp" -ForegroundColor Yellow
                    continue
                }
                if ([int]$Matches[1] -le $floorBuild) {
                    Write-Host "  [HATA] $AppName yeni build numarasi bilinen en yuksek buildden ($floorBuild) buyuk olmali!" -ForegroundColor Red
                    Write-Host "  [IPUCU] En az +$($floorBuild + 1) veya daha yuksek bir build numarasi girin ($hint)." -ForegroundColor Yellow
                    continue
                }
                return $CustomInput
            }
        }
        default { return $SuggestedBuild }
    }
}

function Verify-BuiltReleaseApk {
    param(
        [string]$ApkPath,
        [string]$ExpectedPackageId,
        [int]$ExpectedVersionCode,
        [string]$ExpectedVersionName = ""
    )
    $repo = if ($ExpectedPackageId -eq 'com.ventopos.ventopos') { $PosRoot } else { $KeygenRoot }
    $CertificatePinPath = Join-Path $repo 'android\release_certificate.sha256'
    if (-not (Test-Path -LiteralPath $ApkPath -PathType Leaf)) { throw 'Release APK bulunamadi.' }
    if (-not (Test-Path -LiteralPath $CertificatePinPath -PathType Leaf)) { throw 'Uretim sertifika ozeti eksik.' }
    $expectedDigest = ([IO.File]::ReadAllText($CertificatePinPath)).Trim().ToLowerInvariant()
    $tools = Get-AndroidBuildTools
    $signer = $tools.Signer; $aapt = $tools.Aapt
$certificateOutput = (& $signer verify --print-certs $ApkPath | Out-String)
if ($LASTEXITCODE -ne 0 -or $certificateOutput -match 'CN=Android Debug') { throw 'Release APK imzasi gecersiz.' }
Assert-ReleaseCertificate $certificateOutput $expectedDigest
$metadata = (& $aapt dump badging $ApkPath | Out-String)
if ($LASTEXITCODE -ne 0 -or $metadata -notmatch ("name='" + [regex]::Escape($ExpectedPackageId) + "'")) { throw 'APK paket kimligi dogrulanamadi.' }
if ($metadata -notmatch "(?m)^sdkVersion:'24'" -or $metadata -notmatch "(?m)^targetSdkVersion:'36'") { throw 'APK SDK hedefleri beklenen surumlerle eslesmiyor.' }
if ($ExpectedVersionCode -gt 0 -and $metadata -notmatch ("versionCode='" + $ExpectedVersionCode + "'")) { throw 'APK build numarasi kaynakla eslesmiyor.' }
if ($ExpectedVersionName -and $metadata -notmatch ("versionName='" + [regex]::Escape($ExpectedVersionName) + "'")) { throw 'APK surum adi kaynakla eslesmiyor.' }
return $expectedDigest
}

function Get-AndroidBuildTools([string]$Root = '') {
    $candidateRoots = @()
    if ($Root) {
        $candidateRoots += $Root
    } else {
        if ($env:ANDROID_SDK_ROOT) { $candidateRoots += (Join-Path $env:ANDROID_SDK_ROOT 'build-tools') }
        if ($env:ANDROID_HOME) { $candidateRoots += (Join-Path $env:ANDROID_HOME 'build-tools') }
        foreach ($repoCand in @($PosRoot, $KeygenRoot)) {
            if ($repoCand) {
                $lp = Join-Path $repoCand 'android\local.properties'
                if (Test-Path -LiteralPath $lp -PathType Leaf) {
                    foreach ($ln in [IO.File]::ReadAllLines($lp)) {
                        if ($ln -match '^\s*sdk\.dir\s*=\s*(.+)$') {
                            $parsedSdk = ($Matches[1].Trim() -replace '\\\\', '\' -replace '\\:', ':')
                            if ($parsedSdk) { $candidateRoots += (Join-Path $parsedSdk 'build-tools') }
                        }
                    }
                }
            }
        }
        if ($env:USERPROFILE) { $candidateRoots += (Join-Path $env:USERPROFILE 'android-sdk\build-tools') }
        if ($env:LOCALAPPDATA) { $candidateRoots += (Join-Path $env:LOCALAPPDATA 'Android\sdk\build-tools') }
    }
    $existingRoots = @($candidateRoots | Select-Object -Unique | Where-Object { Test-Path -LiteralPath $_ -PathType Container -ErrorAction SilentlyContinue })
    if ($existingRoots.Count -eq 0) { throw 'Android SDK build-tools bulunamadi.' }
    $available = @()
    foreach ($btRoot in $existingRoots) {
        $available += @(Get-ChildItem -LiteralPath $btRoot -Directory -ErrorAction SilentlyContinue | Where-Object {
            $ok = $false
            try {
                $ok = (Test-Path -LiteralPath (Join-Path $_.FullName 'apksigner.bat') -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'aapt.exe') -ErrorAction SilentlyContinue)
            } catch { $ok = $false }
            $ok
        })
    }
    $available = @($available | Sort-Object { [version]($_.Name -replace '-.*$', '') } -Descending)
    if ($available.Count -eq 0) { throw 'aapt ve apksigner zorunludur; APK denetimi atlanamaz.' }
    return [pscustomobject]@{ Signer = (Join-Path $available[0].FullName 'apksigner.bat'); Aapt = (Join-Path $available[0].FullName 'aapt.exe') }
}
function Assert-ReleaseCertificate([string]$Text, [string]$Expected) {
    if ($Expected -notmatch '^[a-f0-9]{64}$' -or $Text -match 'CN\s*=\s*Android Debug') { throw 'Gecersiz uretim sertifikasi.' }
    $digests = @([regex]::Matches($Text, 'certificate SHA-256 digest:\s*([a-fA-F0-9]{64})') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() } | Select-Object -Unique)
    if ($digests.Count -ne 1 -or $digests[0] -cne $Expected) { throw 'Uretim sertifikasi onceki surumle eslesmiyor.' }
}
function Assert-UpgradeBuild([string]$Spec, [int]$Previous) {
    if ($Spec -notmatch '^\d+\.\d+\.\d+(?:-test)?\+([1-9]\d*)$' -or [int]$Matches[1] -le $Previous) { throw 'Yeni build numarasi onceki dagitilan APKdan buyuk olmali.' }
}
function Invoke-ReleasePreflight([string]$Name, [string]$Repo, [string]$Package) {
    Write-SubHeader "${Name}: derleme oncesi guvenlik denetimi"
    $logName = if ($Name -eq 'VentoPOS') { 'pos-preflight' } else { 'keygen-preflight' }
    $logLines = New-Object System.Collections.Generic.List[string]
    try {
        $gradle = [IO.File]::ReadAllText((Join-Path $Repo 'android\app\build.gradle.kts'))
        if ($gradle -notmatch ('applicationId\s*=\s*"' + [regex]::Escape($Package) + '"') -or $gradle -notmatch 'minSdk\s*=\s*24\b' -or $gradle -notmatch 'targetSdk\s*=\s*36\b' -or $gradle -notmatch 'JavaVersion.VERSION_17') { throw 'Android paket/SDK/Java uyumlulugu bozulmus.' }
        $properties = @{}
        foreach ($line in [IO.File]::ReadAllLines((Join-Path $Repo 'android\key.properties'))) {
            if ($line -match '^\s*([^#!\s=]+)\s*=\s*(.*?)\s*$') { $properties[$Matches[1]] = $Matches[2] }
        }
        foreach ($key in @('storeFile','storePassword','keyAlias','keyPassword')) {
            if (-not $properties.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($properties[$key])) { throw 'Uretim imza yapilandirmasi eksik.' }
        }
        $keystore = $properties['storeFile']
        if (-not [IO.Path]::IsPathRooted($keystore)) { $keystore = Join-Path (Join-Path $Repo 'android\app') $keystore }
        if (-not (Test-Path -LiteralPath $keystore -PathType Leaf)) { throw 'Gradle keystore dosyasi bulunamadi.' }
        $tracked = @(& git -C $Repo ls-files)
        if ($LASTEXITCODE -ne 0) { throw 'Git depo denetimi basarisiz.' }
        if (@($tracked | Where-Object { $_ -match '(^|/)key\.properties$|\.jks$|\.keystore$|^secrets/|^dist/|^debug_symbols/|^build/|\.apk$|\.aab$' }).Count -gt 0) { throw 'Git tarafindan izlenen gizli dosya veya derleme ciktisi var.' }
        $constantFile = if ($Name -eq 'VentoPOS') { 'lib\core\license\license_constants.dart' } else { 'lib\core\constants\keygen_constants.dart' }
        $constants = [IO.File]::ReadAllText((Join-Path $Repo $constantFile))
        $publicKey = [regex]::Match($constants, '(?:publicKeyBase64Url|expectedPublicKeyBase64Url)\s*=\s*''([^'']+)''')
        if (-not $publicKey.Success -or $publicKey.Groups[1].Value -cne 'jf10UMxb1rMu00bH-VIL5oLHo3r0u5p5VVtzuW9j-d0') { throw 'Sahadaki lisanslarin acik anahtari degismis.' }
        if ($constants -notmatch "signatureDomainTag\s*=\s*'VP-LICENSE-V1:'" -or $constants -notmatch 'protocolVersion\s*=\s*1\b') { throw 'Lisans protokolu degismis.' }
        foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Repo 'lib') -Recurse -Filter '*.dart') {
            $text = [IO.File]::ReadAllText($file.FullName)
            $relative = $file.FullName.Substring($Repo.Length + 1).Replace('\','/')
            if ($text -match 'VP_KEYGEN_PRIVATE_SEED|compileTimePrivateSeed' -or $text -match '\.runtimeType\.toString\(\)') { throw 'Obfuscation/gizli anahtar guvenlik denetimi basarisiz.' }
        }
        $canonical = Join-Path $Repo "dist\$Name-release.apk"
        $tools = Get-AndroidBuildTools
        $previousFromCanonical = 0
        if (Test-Path -LiteralPath $canonical) {
            $null = Verify-BuiltReleaseApk -ApkPath $canonical -ExpectedPackageId $Package -ExpectedVersionCode 0
            $metadata = (& $tools.Aapt dump badging $canonical | Select-String '^package:' | Out-String)
            if ($LASTEXITCODE -ne 0 -or $metadata -notmatch "versionCode='(\d+)'") { throw 'Onceki APK build numarasi okunamadi.' }
            $previousFromCanonical = [int]$Matches[1]
            $logLines.Add("canonical_apk=$canonical")
            $logLines.Add("canonical_version_code=$previousFromCanonical")
        } else {
            if ($VerifyOnly) { throw 'Dogrulanacak onceki APK bulunamadi.' }
            $logLines.Add('canonical_apk=missing')
        }
        $pubspec = [IO.File]::ReadAllText((Join-Path $Repo 'pubspec.yaml'))
        $appInfoPath = if ($Name -eq 'VentoPOS') {
            Join-Path $Repo 'lib\core\constants\app_info_constants.dart'
        } else {
            Join-Path $Repo 'lib\core\constants\keygen_constants.dart'
        }
        $highestKnown = Get-HighestKnownVersionSpec `
            -AppName $Name `
            -RepoDir $Repo `
            -PubspecRaw $pubspec `
            -AppInfoPath $appInfoPath `
            -ExtraDistRoots @((Join-Path $script:UmbrellaRoot 'dist'))
        $PreviousBuilds[$Name] = [Math]::Max($previousFromCanonical, [int]$highestKnown.Build)
        $logLines.Add("highest_known_spec=$($highestKnown.Spec)")
        $logLines.Add("previous_version_code=$($PreviousBuilds[$Name])")
        $logLines.Add("repo=$Repo")
        $logLines.Add("package=$Package")
        $logLines.Add('result=PASS')
        Write-StepLog -LogName $logName -Content ($logLines -join [Environment]::NewLine)
    } catch {
        $logLines.Add("repo=$Repo")
        $logLines.Add("package=$Package")
        $logLines.Add('result=FAIL')
        $logLines.Add("error=$($_.Exception.Message)")
        Write-StepLog -LogName $logName -Content ($logLines -join [Environment]::NewLine)
        throw
    }
}
function Publish-VerifiedFile([string]$Source, [string]$Destination, [switch]$Immutable) {
    if ($Immutable -and [IO.File]::Exists($Destination)) {
        if ((Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash) {
            throw ("Ayni surumlu APK arsivi farkli icerikle degistirilemez: {0}. Build numarasini artirin veya ayni surumu tekrar yayinlamayin." -f (Split-Path -Leaf $Destination))
        }
        return
    }
    $directory = Split-Path -Parent $Destination
    [IO.Directory]::CreateDirectory($directory) | Out-Null
    $temporary = Join-Path $directory ('.publish-' + [guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::Copy($Source, $temporary)
        if ([IO.File]::Exists($Destination)) { [IO.File]::Replace($temporary, $Destination, [NullString]::Value) }
        else { [IO.File]::Move($temporary, $Destination) }
    } finally { if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) } }
}
function New-UpdatePackage([array]$Items, [string]$OutputRoot) {
    $prefix = if ($Items.Count -gt 1) { 'Vento-admin-release-' } elseif ($Items[0].App -eq 'VentoPOS_Keygen') { 'VentoPOS_Keygen-admin-update-' } else { $Items[0].App + '-update-' }
    $id = $prefix + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
    $staging = Join-Path $OutputRoot ('.staging-' + $id)
    [IO.Directory]::CreateDirectory($staging) | Out-Null
    $records = @()
    foreach ($item in $Items) {
        $name = Split-Path -Leaf $item.VersionedApk; $copy = Join-Path $staging $name
        [IO.File]::Copy($item.CandidateApk, $copy)
        $hash = (Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash.ToLowerInvariant()
        [IO.File]::WriteAllText("$copy.sha256", "$hash  $name`n", (New-Object Text.UTF8Encoding($false)))
        $sourceCommit = 'fixture'; $dirty = $false
        if ($item.PSObject.Properties['RepoRoot']) {
            $sourceCommit = (& git -C $item.RepoRoot rev-parse HEAD | Out-String).Trim()
            if ($LASTEXITCODE -ne 0) { throw 'Git kaynak surumu okunamadi.' }
            $dirty = -not [string]::IsNullOrWhiteSpace((& git -C $item.RepoRoot status --porcelain | Out-String))
        }
        $parts = $item.VersionSpec.Split('+')
        $records += [ordered]@{ application = $item.App; version = $item.VersionSpec; versionName = $parts[0]; buildNumber = [int]$parts[1]; apk = $name; sha256 = $hash; certificateSha256 = $item.Certificate; sourceCommit = $sourceCommit; sourceHasUncommittedChanges = $dirty }
    }
    $manifest = [ordered]@{ schemaVersion = 1; createdAtUtc = [DateTime]::UtcNow.ToString('o'); licenseProtocol = 'VPK1'; applications = $records }
    [IO.File]::WriteAllText((Join-Path $staging 'release-manifest.json'), ($manifest | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
    $instructions = "VENTO GUNCELLEME PAKETI`r`n`r`n1. Uygulama icinden yedek alin ve cihaz disina kopyalayin.`r`n2. Mevcut uygulamayi KALDIRMADAN ilgili APKyi kurun.`r`n3. Musteriye yalnizca VentoPOS APKsini verin; Keygen yoneticiye ozeldir.`r`n4. Lisans, musteri/siparis kayitlari ve yaziciyi kontrol edin.`r`n5. Keygen anahtari APKya gomulmez; gerekiyorsa mevcut yonetici anahtarini kurulum ekranindan tanimlayin.`r`n`r`nKeygen iceren ZIP yoneticiye ozeldir; tum paketi musteriye gondermeyin. Musteriye VentoPOS-update ZIP dosyasini iletin.`r`nPaket keystore, ozel anahtar, musteri verisi veya debug sembolu icermez.`r`n"
    [IO.File]::WriteAllText((Join-Path $staging 'INSTALLATION.txt'), $instructions, (New-Object Text.UTF8Encoding($false)))
    $zipStaging = Join-Path $OutputRoot ('.staging-' + $id + '.zip')
    Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zipStaging -CompressionLevel Optimal
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($zipStaging)
    try {
        if ($archive.Entries.Count -ne ($Items.Count * 2 + 2)) { throw 'Paket dosya sayisi dogrulanamadi.' }
        foreach ($record in $records) {
            $entry = $archive.GetEntry($record.apk)
            if (-not $entry) { throw 'Paket APK dosyasi eksik.' }
            $stream = $entry.Open(); $algorithm = [Security.Cryptography.SHA256]::Create()
            try { $hash = ([BitConverter]::ToString($algorithm.ComputeHash($stream))).Replace('-','').ToLowerInvariant() }
            finally { $stream.Dispose(); $algorithm.Dispose() }
            if ($hash -cne $record.sha256) { throw 'ZIP icindeki APK ozeti dogrulanamadi.' }
        }
    } finally { $archive.Dispose() }
    $final = Join-Path $OutputRoot $id; $zip = Join-Path $OutputRoot "$id.zip"
    [IO.Directory]::Move($staging, $final); [IO.File]::Move($zipStaging, $zip)
    $zipHash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText("$zip.sha256", "$zipHash  $id.zip`n", (New-Object Text.UTF8Encoding($false)))
    $children = @()
    if ($Items.Count -gt 1) {
        foreach ($item in $Items) { $children += New-UpdatePackage @($item) $OutputRoot }
    }
    return [pscustomobject]@{ Directory = $final; Zip = $zip; ApplicationPackages = $children }
}
function Invoke-ReleaseSelfTest {
    $expected = 'a' * 64
    Assert-ReleaseCertificate "V2 Signer: certificate SHA-256 digest: $expected" $expected
    $rejections = 0
    foreach ($text in @('', 'CN=Android Debug', "V2 Signer: certificate SHA-256 digest: $('b' * 64)")) { try { Assert-ReleaseCertificate $text $expected } catch { $rejections++ } }
    Assert-UpgradeBuild '2.8.5+26' 25
    foreach ($version in @('2.8.4+25', '2.8.3+24', 'invalid')) { try { Assert-UpgradeBuild $version 25 } catch { $rejections++ } }
    if ($rejections -ne 6) { throw 'Sertifika/build guvenlik testleri basarisiz.' }
    $testRoot = Join-Path ([IO.Path]::GetTempPath()) ('vento-release-selftest-' + [guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($testRoot) | Out-Null
    try {
        # Keep version-selection tests non-interactive and independent of workspace Git state.
        function Read-ConsoleMenu {
            param(
                [Parameter(Mandatory = $true)][string]$Title,
                [Parameter(Mandatory = $true)][object[]]$Items,
                [int]$DefaultIndex = 0,
                [string]$Footer = '',
                [switch]$AllowCancel
            )
            $safeDefault = [Math]::Max(0, [Math]::Min($DefaultIndex, $Items.Count - 1))
            return [string]$Items[$safeDefault].Id
        }
        foreach ($fixture in @(
            @{ Name = 'VentoPOS'; Head = '2.8.4+25'; Current = '2.8.5+26'; Previous = 26; Next = '2.8.5+27' },
            @{ Name = 'VentoPOS_Keygen'; Head = '1.1.2+4'; Current = '1.1.3+5'; Previous = 5; Next = '1.1.3+6' }
        )) {
            $repo = Join-Path $testRoot $fixture.Name
            [IO.Directory]::CreateDirectory($repo) | Out-Null
            & git -C $repo init --quiet
            if ($LASTEXITCODE -ne 0) { throw 'Surum testi deposu olusturulamadi.' }
            [IO.File]::WriteAllText((Join-Path $repo 'pubspec.yaml'), "version: $($fixture.Head)`n")
            & git -C $repo -c core.autocrlf=false add -- pubspec.yaml
            if ($LASTEXITCODE -ne 0) { throw 'Surum testi hazirlanamadi.' }
            & git -C $repo -c user.name=ReleaseTest -c user.email=release-test@example.invalid -c commit.gpgsign=false -c core.hooksPath=NUL commit --quiet -m 'test: seed version fixture'
            if ($LASTEXITCODE -ne 0) { throw 'Surum testi HEAD kaydi olusturulamadi.' }
            $current = "version: $($fixture.Current)`n"
            [IO.File]::WriteAllText((Join-Path $repo 'pubspec.yaml'), $current)
            $selected = Select-NextVersionSpec -AppName $fixture.Name -RepoDir $repo -PubspecRaw $current -PreviousBuild $fixture.Previous
            if ($selected -cne $fixture.Next) { throw "Yayinlanmis build tekrar kullanildi: $selected; beklenen: $($fixture.Next)" }
            Assert-UpgradeBuild $selected $fixture.Previous
            # Even when PreviousBuild is behind the tree, equal-to-highest must still +1 (no sticky reuse).
            $retry = Select-NextVersionSpec -AppName $fixture.Name -RepoDir $repo -PubspecRaw $current -PreviousBuild ($fixture.Previous - 1)
            if ($retry -cne $fixture.Next) { throw "Ayni max build tekrar onerildi: $retry; beklenen: $($fixture.Next)" }
            $ahead = Select-NextVersionSpec -AppName $fixture.Name -RepoDir $repo -PubspecRaw $current -PreviousBuild 40
            if ($ahead -notmatch '\+41$') { throw 'APK build numarasi kaynak build numarasindan ilerideyken otomatik artirma basarisiz.' }
            $forcedRejected = $false
            try {
                $null = Select-NextVersionSpec -AppName $fixture.Name -RepoDir $repo -PubspecRaw $current -PreviousBuild $fixture.Previous -ForcedSpec $fixture.Current
            } catch { $forcedRejected = $true }
            if (-not $forcedRejected) { throw 'Elle girilen yayinlanmis build kabul edildi.' }
        }
        # Stale feature-branch pubspec must not regress suggestions below dist APK / AppInfo max.
        $staleRepo = Join-Path $testRoot 'VentoPOS-stale'
        [IO.Directory]::CreateDirectory((Join-Path $staleRepo 'dist')) | Out-Null
        [IO.Directory]::CreateDirectory((Join-Path $staleRepo 'lib\core\constants')) | Out-Null
        & git -C $staleRepo init --quiet
        if ($LASTEXITCODE -ne 0) { throw 'Stale surum testi deposu olusturulamadi.' }
        [IO.File]::WriteAllText((Join-Path $staleRepo 'pubspec.yaml'), "version: 3.2.2-test+74`n")
        & git -C $staleRepo -c core.autocrlf=false add -- pubspec.yaml
        & git -C $staleRepo -c user.name=ReleaseTest -c user.email=release-test@example.invalid -c commit.gpgsign=false -c core.hooksPath=NUL commit --quiet -m 'test: stale seed'
        if ($LASTEXITCODE -ne 0) { throw 'Stale surum HEAD kaydi olusturulamadi.' }
        [IO.File]::WriteAllText(
            (Join-Path $staleRepo 'lib\core\constants\app_info_constants.dart'),
            "static const String fallbackPubspecVersionSpec = '3.3.8-test+86';`n"
        )
        [IO.File]::WriteAllBytes(
            (Join-Path $staleRepo 'dist\VentoPOS-v3.3.8-test-build86-test.apk'),
            [byte[]](1, 2, 3)
        )
        $stalePub = [IO.File]::ReadAllText((Join-Path $staleRepo 'pubspec.yaml'))
        $staleSelected = Select-NextVersionSpec `
            -AppName 'VentoPOS' `
            -RepoDir $staleRepo `
            -PubspecRaw $stalePub `
            -PreviousBuild 75 `
            -AppInfoPath (Join-Path $staleRepo 'lib\core\constants\app_info_constants.dart') `
            -PreferTestLabel
        if ($staleSelected -cne '3.3.8-test+87') {
            throw "Eski pubspec'e geri dusuldu: $staleSelected; beklenen: 3.3.8-test+87"
        }
        # Dist TEST APK must bump past already-built build even when pubspec was reverted.
        [IO.File]::WriteAllBytes(
            (Join-Path $staleRepo 'dist\VentoPOS-v3.3.9-test-build87-test.apk'),
            [byte[]](4, 5, 6)
        )
        $afterDist = Select-NextVersionSpec `
            -AppName 'VentoPOS' `
            -RepoDir $staleRepo `
            -PubspecRaw $stalePub `
            -PreviousBuild 75 `
            -AppInfoPath (Join-Path $staleRepo 'lib\core\constants\app_info_constants.dart') `
            -PreferTestLabel
        if ($afterDist -cne '3.3.9-test+88') {
            throw "Dist TEST APK yok sayildi: $afterDist; beklenen: 3.3.9-test+88"
        }
        # RELEASE APK floor must also force +1 build.
        [IO.File]::WriteAllBytes(
            (Join-Path $staleRepo 'dist\VentoPOS-v3.3.9-build90-release.apk'),
            [byte[]](7, 8, 9)
        )
        $releaseNext = Select-NextVersionSpec `
            -AppName 'VentoPOS' `
            -RepoDir $staleRepo `
            -PubspecRaw "version: 3.3.9+90`n" `
            -PreviousBuild 90 `
            -AppInfoPath (Join-Path $staleRepo 'lib\core\constants\app_info_constants.dart')
        if ($releaseNext -cne '3.3.9+91') {
            throw "RELEASE onerisi artmadi: $releaseNext; beklenen: 3.3.9+91"
        }
        $source = Join-Path $testRoot 'candidate.apk'; $published = Join-Path $testRoot 'current.apk'
        [IO.File]::WriteAllText($source, 'fixture-one'); Publish-VerifiedFile $source $published
        [IO.File]::WriteAllText($source, 'fixture-two'); Publish-VerifiedFile $source $published
        if ([IO.File]::ReadAllText($published) -cne 'fixture-two') { throw 'Atomik yayin testi basarisiz.' }
        [IO.File]::WriteAllText($source, 'fixture-three')
        $immutableRejected = $false
        try { Publish-VerifiedFile $source $published -Immutable } catch { $immutableRejected = $true }
        if (-not $immutableRejected -or [IO.File]::ReadAllText($published) -cne 'fixture-two') { throw 'Arsiv degismezligi testi basarisiz.' }
        $item = [pscustomobject]@{ App = 'Test'; VersionSpec = '1.0.1+2'; CandidateApk = $source; VersionedApk = (Join-Path $testRoot 'Test-v1.0.1-build2-release.apk'); Certificate = $expected; GitSummary = 'test fixture' }
        $package = New-UpdatePackage @($item) $testRoot
        if (-not (Test-Path -LiteralPath $package.Zip)) { throw 'Paket testi basarisiz.' }
        $missingRejected = $false
        try { $null = Get-AndroidBuildTools (Join-Path $testRoot 'missing-tools') } catch { $missingRejected = $true }
        if (-not $missingRejected) { throw 'Eksik arac testi basarisiz.' }
        Write-Pass 'Otomatik surum secimi, sertifika, build, atomik yayin, ZIP butunlugu ve eksik arac testleri gecti.'
    } finally {
        $resolved = [IO.Path]::GetFullPath($testRoot)
        if (-not $resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()), [StringComparison]::OrdinalIgnoreCase) -or -not (Split-Path -Leaf $resolved).StartsWith('vento-release-selftest-')) { throw 'Test temizleme siniri gecersiz.' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}

# ---------------------------------------------------------------------------
# PIPELINE 1: VENTOPOS (Musteri Uygulamasi)
# ---------------------------------------------------------------------------
function Invoke-VentoPosPipeline {
    Write-Section "BOLUM A: VENTOPOS (MUSTERI UYGULAMASI) SAFE RELEASE PIPELINE"
    Append-PipelineLog 'SECTION pos-pipeline'
    Push-Location $PosRoot
    try {
        $pubGetExit = Invoke-LoggedCommand -LogName 'pos-pub-get' -Command { & $FlutterBin pub get }
        if ($pubGetExit -ne 0) { Write-FailAndExit "Bagimliliklar yuklenemedi." }
        # ADIM 1: Guvenlik Kapilari
        Enter-PipelineStep 'pos-gates'
        Write-SubHeader "[VentoPOS 1/5] Yerinde Guncelleme (In-Place Upgrade) Denetimi"
        $BuildGradlePath = Join-Path $PosRoot "android\app\build.gradle.kts"
        $KeyPropsPath    = Join-Path $PosRoot "android\key.properties"
        if (-not (Test-Path $BuildGradlePath)) { Write-FailAndExit "VentoPOS android\app\build.gradle.kts bulunamadi!" }
        $BuildGradleText = [System.IO.File]::ReadAllText($BuildGradlePath, [System.Text.Encoding]::UTF8)
        if ($BuildGradleText -notmatch 'applicationId\s*=\s*"com\.ventopos\.ventopos"') {
            Write-FailAndExit "VentoPOS applicationId 'com.ventopos.ventopos' degismis!"
        }
        if (-not (Test-Path $KeyPropsPath)) {
            Write-FailAndExit "VentoPOS android\key.properties bulunamadi! Sahadaki verileri korumak icin islem durduruldu."
        }
        $KeyPropsText = [System.IO.File]::ReadAllText($KeyPropsPath, [System.Text.Encoding]::UTF8)
        $StoreFileRel = "../keystore/ventopos-release.jks"
        if ($KeyPropsText -match '(?m)^storeFile\s*=\s*(.+)$') { $StoreFileRel = $Matches[1].Trim() }
        $KsApp     = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $PosRoot "android\app") $StoreFileRel))
        $KsAndroid = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $PosRoot "android") $StoreFileRel))
        $KsDefault = Join-Path $PosRoot "android\keystore\ventopos-release.jks"
        if ((-not (Test-Path $KsApp)) -and (-not (Test-Path $KsAndroid)) -and (-not (Test-Path $KsDefault))) {
            Write-FailAndExit "VentoPOS uretim keystore dosyasi ($StoreFileRel) bulunamadi!"
        }

        $DbConnText = [System.IO.File]::ReadAllText((Join-Path $PosRoot "lib\data\database\connection\database_connection.dart"), [System.Text.Encoding]::UTF8)
        if ($DbConnText -notmatch "kVentoPosEnterpriseDbName\s*=\s*'ventopos_enterprise_db'") {
            Write-FailAndExit "VentoPOS SQLite veritabani adi ('ventopos_enterprise_db') degismis!"
        }

        $LicConstText = [System.IO.File]::ReadAllText((Join-Path $PosRoot "lib\core\license\license_constants.dart"), [System.Text.Encoding]::UTF8)
        if (($LicConstText -notmatch "deviceCodePrefix\s*=\s*'VP'") -or ($LicConstText -notmatch "activationKeyPrefix\s*=\s*'VPK1-'")) {
            Write-FailAndExit "VentoPOS Ed25519 lisans sabitleri (VP / VPK1-) degismis!"
        }

        # Kardes Keygen deposu varsa Public Key eslesmesini bastan denetle
        if ($KeygenRoot) {
            $SiblingKgConst = Join-Path $KeygenRoot "lib\core\constants\keygen_constants.dart"
            if (Test-Path $SiblingKgConst) {
                $KgTxt = [System.IO.File]::ReadAllText($SiblingKgConst, [System.Text.Encoding]::UTF8)
                if (($LicConstText -match "publicKeyBase64Url\s*=\s*'([^']+)'") -and ($KgTxt -match "expectedPublicKeyBase64Url\s*=\s*'([^']+)'")) {
                    $PosPub = ([regex]::Match($LicConstText, "publicKeyBase64Url\s*=\s*'([^']+)'")).Groups[1].Value
                    $KgPub  = ([regex]::Match($KgTxt, "expectedPublicKeyBase64Url\s*=\s*'([^']+)'")).Groups[1].Value
                    if ($PosPub -ne $KgPub) {
                        Write-FailAndExit "KRITIK: VentoPOS publicKey ($PosPub) ile Keygen expectedPublicKey ($KgPub) eslesmiyor!"
                    }
                }
            }
        }

        Write-StepLog -LogName 'pos-gates' -Content (@('result=PASS', 'checks=keystore,sqlite,ed25519,sibling_public_key') -join [Environment]::NewLine)
        Exit-PipelineStep 'pos-gates' 'PASS'

        if (-not $SkipCodegen) {
            $codegenExit = Invoke-LoggedCommand -LogName 'pos-codegen' -Command { & $DartBin run build_runner build }
            if ($codegenExit -ne 0) { Write-FailAndExit "VentoPOS build_runner basarisiz oldu!" }
        }
        Write-Pass "VentoPOS guvenlik kapilari (Keystore, SQLite, Ed25519, Codegen) dogrulandi."

        # ADIM 2: Surum Artirma ve Senkronizasyon
        Enter-PipelineStep 'pos-version'
        Write-SubHeader "[VentoPOS 2/5] Surum Artirma ve Senkronizasyon"
        $versionLog = [System.Collections.Generic.List[string]]::new()
        try {
            $PubspecPath = Join-Path $PosRoot "pubspec.yaml"
            $AppInfoPath = Join-Path $PosRoot "lib\core\constants\app_info_constants.dart"
            $PubspecRaw  = [System.IO.File]::ReadAllText($PubspecPath, [System.Text.Encoding]::UTF8)
            if ($PubspecRaw -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+(?:-test)?\+\d+)') {
                Write-FailAndExit "VentoPOS pubspec.yaml icinde version okunamadi!"
            }
            $CurFullSpec = $Matches[1]
            Save-VersionBackup $PubspecPath
            Save-VersionBackup $AppInfoPath
            $versionLog.Add("current=$CurFullSpec")
            $versionLog.Add("previous_build=$($PreviousBuilds['VentoPOS'])")
            $versionLog.Add("forced=$ForcedPosVersion")
            $versionLog.Add("build_profile=$BuildProfile")
            $TargetSpec  = Select-NextVersionSpec `
                -AppName "VentoPOS" `
                -RepoDir $PosRoot `
                -PubspecRaw $PubspecRaw `
                -ForcedSpec $ForcedPosVersion `
                -PreviousBuild $PreviousBuilds['VentoPOS'] `
                -AppInfoPath $AppInfoPath `
                -ExtraDistRoots @((Join-Path $script:UmbrellaRoot 'dist')) `
                -PreferTestLabel:$IsTestBuild
            $versionLog.Add("selected=$TargetSpec")

            Assert-UpgradeBuild $TargetSpec $PreviousBuilds['VentoPOS']
            $versionLog.Add('assert_upgrade_build=PASS')
            $SpecParts = $TargetSpec -split '\+'
            $VerName   = $SpecParts[0]
            $VerCode   = [int]$SpecParts[1]

            if ($TargetSpec -ne $CurFullSpec) {
                $PubspecUpdated = [regex]::Replace($PubspecRaw, '(?m)^version:\s*[^\r\n]+', "version: $TargetSpec", 1)
                Write-Utf8NoBom -FilePath $PubspecPath -Content $PubspecUpdated
                $versionLog.Add("pubspec_updated=$TargetSpec")
            } else {
                $versionLog.Add('pubspec_updated=unchanged')
            }
            $AppInfoRaw = [System.IO.File]::ReadAllText($AppInfoPath, [System.Text.Encoding]::UTF8)
            $AppInfoUpdated = [regex]::Replace($AppInfoRaw, "fallbackPubspecVersionSpec\s*=\s*'[^']*'", "fallbackPubspecVersionSpec = '$TargetSpec'", 1)
            if ($AppInfoUpdated -ne $AppInfoRaw) {
                Write-Utf8NoBom -FilePath $AppInfoPath -Content $AppInfoUpdated
                $versionLog.Add("app_info_updated=$TargetSpec")
            } else {
                $versionLog.Add('app_info_updated=unchanged')
            }
            $versionLog.Add('result=PASS')
            Write-StepLog -LogName 'pos-version' -Content ($versionLog -join [Environment]::NewLine)
            Exit-PipelineStep 'pos-version' 'PASS'
            Write-Pass "VentoPOS surumu senkronize edildi: $TargetSpec"
        } catch {
            $versionLog.Add('result=FAIL')
            $versionLog.Add("error=$($_.Exception.Message)")
            Write-StepLog -LogName 'pos-version' -Content ($versionLog -join [Environment]::NewLine)
            Write-StepLog -LogName 'error' -Content ($versionLog -join [Environment]::NewLine)
            Exit-PipelineStep 'pos-version' 'FAIL'
            throw
        }

        # ADIM 3: Analiz ve Testler
        Write-SubHeader "[VentoPOS 3/5] flutter analyze & flutter test"
        $analyzeExit = Invoke-LoggedCommand -LogName 'pos-analyze' -Command { & $FlutterBin analyze --no-pub }
        if ($analyzeExit -ne 0) { Write-FailAndExit "VentoPOS flutter analyze hatasi!" }
        $testExit = Invoke-LoggedCommand -LogName 'pos-test' -Command { & $FlutterBin test --no-pub }
        if ($testExit -ne 0) { Write-FailAndExit "VentoPOS flutter test hatasi!" }
        Write-Pass "VentoPOS statik analiz ve calistirilan testleri basariyla tamamlandi."

        # ADIM 4: Imzali, Obfuscated & Stripped Release APK Derleme
        Write-SubHeader "[VentoPOS 4/5] Imzali Obfuscated Release APK Derleme (--strip aktif)"
        $DistDir    = Join-Path $PosRoot "dist"
        $SymbolsDir = Join-Path $PosRoot "debug_symbols\ventopos\$TargetSpec"
        New-Item -ItemType Directory -Force -Path $DistDir | Out-Null
        New-Item -ItemType Directory -Force -Path $SymbolsDir | Out-Null

        $staleCandidate = Join-Path (Get-Location).Path 'build\app\outputs\flutter-apk\app-release.apk'
        if (Test-Path -LiteralPath $staleCandidate) { Remove-Item -LiteralPath $staleCandidate -Force }
        $apkArgs = @(
            'build', 'apk', '--release', '--no-pub', '--obfuscate',
            "--split-debug-info=$SymbolsDir",
            '--extra-gen-snapshot-options=--strip'
        ) + $PosDartDefines
        $apkExit = Invoke-LoggedCommand -LogName 'pos-apk' -Command { & $FlutterBin @apkArgs }
        if ($apkExit -ne 0) { Write-FailAndExit "VentoPOS release APK derlemesi basarisiz oldu!" }

        $BuiltApk     = Join-Path $PosRoot "build\app\outputs\flutter-apk\app-release.apk"
        $apkKind      = if ($IsTestBuild) { 'test' } else { 'release' }
        # Always version+build in the archive name so rebuilds never collide on a
        # fixed alias like VentoPOS-test.apk. Release keeps a mutable
        # VentoPOS-release.apk pointer for preflight previous-build detection.
        $VersionedApk = Join-Path $DistDir ("VentoPOS-v$VerName-build$VerCode-" + $apkKind + ".apk")
        $CanonicalApk = if ($IsTestBuild) {
            $VersionedApk
        } else {
            Join-Path $DistDir "VentoPOS-release.apk"
        }

        $ApkSizeMb   = [math]::Round((Get-Item $BuiltApk).Length / 1MB, 2)
        $CertSummary = Verify-BuiltReleaseApk -ApkPath $BuiltApk -ExpectedPackageId "com.ventopos.ventopos" -ExpectedVersionCode $VerCode -ExpectedVersionName $VerName
        Write-Pass "VentoPOS APK uretildi ve dogrulandi ($ApkSizeMb MB) - $CertSummary"

        $GitHash = (& git rev-parse --short HEAD | Out-String).Trim()
        $GitPushMsg = 'Git islemi istenmedi'

        return [PSCustomObject]@{
            RepoRoot          = $PosRoot
            App               = "VentoPOS"
            VersionSpec       = $TargetSpec
            CandidateApk      = $BuiltApk
            CanonicalApk      = $CanonicalApk
            VersionedApk      = $VersionedApk
            MirroredApk       = $null
            ArchiveImmutable  = (-not $IsTestBuild)
            SizeMb            = $ApkSizeMb
            Certificate       = $CertSummary
            GitSummary        = "Commit $GitHash | $GitPushMsg"
            DistDir           = $DistDir
        }
    } finally {
        Pop-Location
    }
}

# ---------------------------------------------------------------------------
# PIPELINE 2: VENTOPOS_KEYGEN (Yonetici Lisans Uretici)
# ---------------------------------------------------------------------------
function Invoke-VentoKeygenPipeline {
    Write-Section "BOLUM B: VENTOPOS_KEYGEN (YONETICI UYGULAMASI) SAFE RELEASE PIPELINE"
    Append-PipelineLog 'SECTION keygen-pipeline'
    Push-Location $KeygenRoot
    try {
        $pubGetExit = Invoke-LoggedCommand -LogName 'keygen-pub-get' -Command { & $FlutterBin pub get }
        if ($pubGetExit -ne 0) { Write-FailAndExit "Bagimliliklar yuklenemedi." }
        # ADIM 1: 5 Guvenlik Kapisi
        Enter-PipelineStep 'keygen-gates'
        Write-SubHeader "[Keygen 1/5] Guvenlik, Ed25519 Kripto ve Yerinde Guncelleme Denetimi"
        $BuildGradlePath = Join-Path $KeygenRoot "android\app\build.gradle.kts"
        $KeyPropsPath    = Join-Path $KeygenRoot "android\key.properties"
        if (-not (Test-Path $BuildGradlePath)) { Write-FailAndExit "Keygen Gate 1: android\app\build.gradle.kts bulunamadi!" }
        $BuildGradleText = [System.IO.File]::ReadAllText($BuildGradlePath, [System.Text.Encoding]::UTF8)
        if ($BuildGradleText -notmatch 'applicationId\s*=\s*"com\.ventopos\.ventopos_keygen"') {
            Write-FailAndExit "Keygen Gate 1: applicationId 'com.ventopos.ventopos_keygen' degistirilmis!"
        }
        if ($BuildGradleText -match 'minSdk\s*=\s*(\d+)') {
            if ([int]$Matches[1] -gt 24) { Write-FailAndExit "Keygen Gate 1: minSdk 24'un uzerine cikarilmis!" }
        }
        if (-not (Test-Path $KeyPropsPath)) {
            Write-FailAndExit "Keygen Gate 1: android\key.properties bulunamadi! Debug imzasi cihazdaki lisans gecmisini bozar!"
        }
        $KeyPropsText = [System.IO.File]::ReadAllText($KeyPropsPath, [System.Text.Encoding]::UTF8)
        $StoreFileRel = "../keystore/keygen-release.jks"
        if ($KeyPropsText -match '(?m)^storeFile\s*=\s*(.+)$') { $StoreFileRel = $Matches[1].Trim() }
        $KsApp     = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $KeygenRoot "android\app") $StoreFileRel))
        $KsAndroid = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $KeygenRoot "android") $StoreFileRel))
        $KsDefault = Join-Path $KeygenRoot "android\keystore\keygen-release.jks"
        if ((-not (Test-Path $KsApp)) -and (-not (Test-Path $KsAndroid)) -and (-not (Test-Path $KsDefault))) {
            Write-FailAndExit "Keygen Gate 1: Uretim keystore dosyasi ($StoreFileRel) bulunamadi!"
        }

        $KeygenConstPath = Join-Path $KeygenRoot "lib\core\constants\keygen_constants.dart"
        $SignerPath      = Join-Path $KeygenRoot "lib\core\crypto\ed25519_license_signer.dart"
        $SecretsJsonPath = Join-Path $KeygenRoot "secrets\keygen_signing_key.json"

        $KeygenConstText = [System.IO.File]::ReadAllText($KeygenConstPath, [System.Text.Encoding]::UTF8)
        if ($KeygenConstText -notmatch "expectedPublicKeyBase64Url\s*=\s*'([^']+)'") {
            Write-FailAndExit "Keygen Gate 2: KeygenConstants.expectedPublicKeyBase64Url okunamadi!"
        }
        $KeygenPubKey = $Matches[1]

        if (($KeygenConstText -notmatch "deviceCodePrefix\s*=\s*'VP'") -or
            ($KeygenConstText -notmatch "activationKeyPrefix\s*=\s*'VPK1-'") -or
            ($KeygenConstText -notmatch "signatureDomainTag\s*=\s*'VP-LICENSE-V1:'") -or
            ($KeygenConstText -notmatch "protocolVersion\s*=\s*1\b")) {
            Write-FailAndExit "Keygen Gate 2: Ed25519 protokol sabitleri degistirilmis!"
        }

        if ($PosRoot) {
            $SiblingVentoLic = Join-Path $PosRoot "lib\core\license\license_constants.dart"
            if (Test-Path $SiblingVentoLic) {
                $CustomerLicText = [System.IO.File]::ReadAllText($SiblingVentoLic, [System.Text.Encoding]::UTF8)
                if ($CustomerLicText -match "publicKeyBase64Url\s*=\s*'([^']+)'") {
                    if ($Matches[1] -ne $KeygenPubKey) {
                        Write-FailAndExit "Keygen Gate 2: KRITIK! Keygen expectedPublicKey ($KeygenPubKey) ile VentoPOS publicKey ($($Matches[1])) eslesmiyor!"
                    }
                    Write-Pass "Keygen Gate 2a: Kardes VentoPOS deposu ile Ed25519 Public Key (%100 eslesme) dogrulandi."
                }
            }
        }

        # Signing seeds are provisioned on the administrator device, never embedded in APKs.
        if ($KeygenConstText -match 'VP_KEYGEN_PRIVATE_SEED|compileTimePrivateSeed|defaultValue:') {
            Write-FailAndExit "Signing seeds must not be embedded in the Keygen APK."
        }

        $SignerText = [System.IO.File]::ReadAllText($SignerPath, [System.Text.Encoding]::UTF8)
        if ($SignerText -notmatch "_ed25519\.verify\(") {
            Write-FailAndExit "Keygen Gate 2: Ed25519LicenseSigner icinde zorunlu self-verification kaldirilmis!"
        }

        if (($KeygenConstText -notmatch "storedPrivateSeedPrefKey\s*=\s*'vp_keygen_private_seed_b64_v1'") -or
            ($KeygenConstText -notmatch "issuedHistoryPrefKey\s*=\s*'vp_keygen_issued_history_v1'")) {
            Write-FailAndExit "Keygen Gate 3: SharedPreferences anahtarlari degistirilmis! Gecmis lisans kayitlari kaybolur!"
        }
        $MainKtPath = Join-Path $KeygenRoot "android\app\src\main\kotlin\com\ventopos\ventopos_keygen\MainActivity.kt"
        $MainKtText = [System.IO.File]::ReadAllText($MainKtPath, [System.Text.Encoding]::UTF8)
        if (($KeygenConstText -notmatch "com\.ventopos\.ventopos_keygen/launcher") -or
            ($MainKtText -notmatch "com\.ventopos\.ventopos_keygen/launcher")) {
            Write-FailAndExit "Keygen Gate 3: Native WhatsApp MethodChannel Dart ve Kotlin arasinda senkron degil!"
        }

        $BadRuntimeFiles = @(); $BadNetworkFiles = @()
        $DartFiles = Get-ChildItem -Path (Join-Path $KeygenRoot "lib") -Recurse -Filter "*.dart"
        foreach ($df in $DartFiles) {
            $txt = [System.IO.File]::ReadAllText($df.FullName, [System.Text.Encoding]::UTF8)
            if ($txt -match '\.runtimeType\.toString\(\)') { $BadRuntimeFiles += $df.FullName.Substring($KeygenRoot.Length + 1) }
            if ($txt -match "import\s+'package:(http|dio)/" -or $txt -match '\bHttpClient\b') { $BadNetworkFiles += $df.FullName.Substring($KeygenRoot.Length + 1) }
        }
        if ($BadRuntimeFiles.Count -gt 0) { Write-FailAndExit ("Keygen Gate 4: .runtimeType.toString() bulundu: " + ($BadRuntimeFiles -join ", ")) }
        if ($BadNetworkFiles.Count -gt 0) { Write-FailAndExit ("Keygen Gate 4: Offline Keygen icinde ag istemcisi bulundu: " + ($BadNetworkFiles -join ", ")) }

        if (-not (Test-Path (Join-Path $KeygenRoot "test\keygen_onboarding_and_update_test.dart"))) {
            Write-FailAndExit "Keygen Gate 5: test\keygen_onboarding_and_update_test.dart bulunamadi!"
        }
        Write-StepLog -LogName 'keygen-gates' -Content (@('result=PASS', 'checks=keystore,ed25519,sharedprefs,offline,obfuscate,test_fixture') -join [Environment]::NewLine)
        Exit-PipelineStep 'keygen-gates' 'PASS'
        Write-Pass "Keygen 5 guvenlik kapisi (Keystore, Ed25519 Seed, SharedPrefs, Offline/Obfuscate, Test) dogrulandi."

        # ADIM 2: Surum Artirma ve Senkronizasyon
        Enter-PipelineStep 'keygen-version'
        Write-SubHeader "[Keygen 2/5] Surum Artirma ve Senkronizasyon"
        $versionLog = [System.Collections.Generic.List[string]]::new()
        try {
            $PubspecPath = Join-Path $KeygenRoot "pubspec.yaml"
            $PubspecRaw  = [System.IO.File]::ReadAllText($PubspecPath, [System.Text.Encoding]::UTF8)
            if ($PubspecRaw -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+(?:-test)?\+\d+)') {
                Write-FailAndExit "Keygen pubspec.yaml icinde version okunamadi!"
            }
            $CurFullSpec = $Matches[1]
            $KeygenConstPath = Join-Path $KeygenRoot "lib\core\constants\keygen_constants.dart"
            Save-VersionBackup $PubspecPath
            Save-VersionBackup $KeygenConstPath
            $versionLog.Add("current=$CurFullSpec")
            $versionLog.Add("previous_build=$($PreviousBuilds['VentoPOS_Keygen'])")
            $versionLog.Add("forced=$ForcedKeygenVersion")
            $TargetSpec  = Select-NextVersionSpec `
                -AppName "VentoPOS_Keygen" `
                -RepoDir $KeygenRoot `
                -PubspecRaw $PubspecRaw `
                -ForcedSpec $ForcedKeygenVersion `
                -PreviousBuild $PreviousBuilds['VentoPOS_Keygen'] `
                -AppInfoPath $KeygenConstPath `
                -ExtraDistRoots @((Join-Path $script:UmbrellaRoot 'dist'))
            $versionLog.Add("selected=$TargetSpec")

            Assert-UpgradeBuild $TargetSpec $PreviousBuilds['VentoPOS_Keygen']
            $versionLog.Add('assert_upgrade_build=PASS')
            $SpecParts        = $TargetSpec -split '\+'
            $FinalVersionName = $SpecParts[0]
            $FinalVersionCode = [int]$SpecParts[1]

            if ($TargetSpec -ne $CurFullSpec) {
                $UpdatedPubspec = [regex]::Replace($PubspecRaw, '(?m)^version:\s*[^\r\n]+', "version: $TargetSpec", 1)
                Write-Utf8NoBom -FilePath $PubspecPath -Content $UpdatedPubspec
                $versionLog.Add("pubspec_updated=$TargetSpec")
            } else {
                $versionLog.Add('pubspec_updated=unchanged')
            }

            $UpdatedKeygenConst = $KeygenConstText
            $UpdatedKeygenConst = [regex]::Replace($UpdatedKeygenConst, "static\s+const\s+String\s+appVersion\s*=\s*'[^']*';", "static const String appVersion = '$FinalVersionName';", 1)
            $UpdatedKeygenConst = [regex]::Replace($UpdatedKeygenConst, "static\s+const\s+int\s+appBuildNumber\s*=\s*\d+;", "static const int appBuildNumber = $FinalVersionCode;", 1)
            $UpdatedKeygenConst = [regex]::Replace($UpdatedKeygenConst, "static\s+const\s+String\s+appFullVersion\s*=\s*'[^']*';", "static const String appFullVersion = '$TargetSpec';", 1)
            if ($UpdatedKeygenConst -ne $KeygenConstText) {
                Write-Utf8NoBom -FilePath $KeygenConstPath -Content $UpdatedKeygenConst
                $versionLog.Add("keygen_constants_updated=$TargetSpec")
            } else {
                $versionLog.Add('keygen_constants_updated=unchanged')
            }
            $versionLog.Add('result=PASS')
            Write-StepLog -LogName 'keygen-version' -Content ($versionLog -join [Environment]::NewLine)
            Exit-PipelineStep 'keygen-version' 'PASS'
            Write-Pass "Keygen surumu ve KeygenConstants senkronize edildi: $TargetSpec"
        } catch {
            $versionLog.Add('result=FAIL')
            $versionLog.Add("error=$($_.Exception.Message)")
            Write-StepLog -LogName 'keygen-version' -Content ($versionLog -join [Environment]::NewLine)
            Write-StepLog -LogName 'error' -Content ($versionLog -join [Environment]::NewLine)
            Exit-PipelineStep 'keygen-version' 'FAIL'
            throw
        }

        # ADIM 3: Analiz ve Testler
        Write-SubHeader "[Keygen 3/5] flutter analyze & flutter test"
        $analyzeExit = Invoke-LoggedCommand -LogName 'keygen-analyze' -Command { & $FlutterBin analyze --no-pub }
        if ($analyzeExit -ne 0) { Write-FailAndExit "Keygen flutter analyze hatasi!" }
        $testExit = Invoke-LoggedCommand -LogName 'keygen-test' -Command { & $FlutterBin test --no-pub }
        if ($testExit -ne 0) { Write-FailAndExit "Keygen flutter test hatasi!" }
        Write-Pass "Keygen statik analiz ve calistirilan testleri basariyla tamamlandi."

        # ADIM 4: Imzali, Obfuscated & Stripped Release APK Derleme
        Write-SubHeader "[Keygen 4/5] Imzali Obfuscated Release APK Derleme (--strip aktif)"
        $DistDir    = Join-Path $KeygenRoot "dist"
        $SymbolsDir = Join-Path $KeygenRoot "debug_symbols\keygen\$TargetSpec"
        New-Item -ItemType Directory -Force -Path $DistDir | Out-Null
        New-Item -ItemType Directory -Force -Path $SymbolsDir | Out-Null

        $staleCandidate = Join-Path (Get-Location).Path 'build\app\outputs\flutter-apk\app-release.apk'
        if (Test-Path -LiteralPath $staleCandidate) { Remove-Item -LiteralPath $staleCandidate -Force }
        $apkExit = Invoke-LoggedCommand -LogName 'keygen-apk' -Command { & $FlutterBin build apk --release --no-pub --obfuscate "--split-debug-info=$SymbolsDir" "--extra-gen-snapshot-options=--strip" }
        if ($apkExit -ne 0) { Write-FailAndExit "VentoPOS_Keygen release APK derlemesi basarisiz oldu!" }

        $BuiltApk     = Join-Path $KeygenRoot "build\app\outputs\flutter-apk\app-release.apk"
        # Versioned archive is the unique artifact; mutable -release.apk remains
        # the preflight "latest" pointer (same pattern as VentoPOS release).
        $CanonicalApk = Join-Path $DistDir "VentoPOS_Keygen-release.apk"
        $VersionedApk = Join-Path $DistDir "VentoPOS_Keygen-v$FinalVersionName-build$FinalVersionCode-release.apk"

        # Customer/admin isolation: never mirror Keygen APK into ventoPOS\dist.
        # Keygen artifacts stay under ventoPOS_Keygen\dist and the root admin package dist\.

        $ApkSizeMb   = [math]::Round((Get-Item $BuiltApk).Length / 1MB, 2)
        $CertSummary = Verify-BuiltReleaseApk -ApkPath $BuiltApk -ExpectedPackageId "com.ventopos.ventopos_keygen" -ExpectedVersionCode $FinalVersionCode -ExpectedVersionName $FinalVersionName
        Write-Pass "Keygen APK uretildi ve dogrulandi ($ApkSizeMb MB) - $CertSummary"

        $GitHash = (& git rev-parse --short HEAD | Out-String).Trim()
        $GitPushMsg = 'Git islemi istenmedi'

        return [PSCustomObject]@{
            RepoRoot         = $KeygenRoot
            App              = "VentoPOS_Keygen"
            VersionSpec      = $TargetSpec
            CandidateApk     = $BuiltApk
            CanonicalApk     = $CanonicalApk
            VersionedApk     = $VersionedApk
            MirroredApk      = $null
            ArchiveImmutable = $true
            SizeMb           = $ApkSizeMb
            Certificate      = $CertSummary
            GitSummary       = "Commit $GitHash | $GitPushMsg"
            DistDir          = $DistDir
        }
    } finally {
        Pop-Location
    }
}

# ---------------------------------------------------------------------------
# Secilen Hedefleri Calistir ve Ortak Sonuc Raporu Uret
# ---------------------------------------------------------------------------
if (($CliTokens -contains '--version') -and $BuildPos -and $BuildKeygen) { Write-FailAndExit '--version tek hedef gerektirir; iki hedef icin ayri surum belirtin.' }
if ($SelfTest) {
    Enter-PipelineStep 'selftest'
    try {
        Invoke-ReleaseSelfTest
        Write-StepLog -LogName 'selftest' -Content 'result=PASS'
        Exit-PipelineStep 'selftest' 'PASS'
        Append-PipelineLog 'RUN_END result=PASS'
        exit 0
    } catch {
        Write-StepLog -LogName 'selftest' -Content (("result=FAIL" + [Environment]::NewLine + "error=$($_.Exception.Message)"))
        Write-StepLog -LogName 'error' -Content (("result=FAIL" + [Environment]::NewLine + "error=$($_.Exception.Message)"))
        Exit-PipelineStep 'selftest' 'FAIL'
        throw
    }
}
if (-not $VerifyOnly) {
    $mutexHasher = [Security.Cryptography.SHA256]::Create()
    try { $mutexSuffix = ([BitConverter]::ToString($mutexHasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($UmbrellaRoot.ToLowerInvariant())))).Replace('-','') } finally { $mutexHasher.Dispose() }
    $ReleaseMutex = New-Object Threading.Mutex($false, ('Local\VentoUnifiedRelease-' + $mutexSuffix))
    try { $acquired = $ReleaseMutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired = $true }
    if (-not $acquired) { Write-FailAndExit 'Bu calisma alaninda baska bir release islemi suruyor.' }
}
if ($BuildPos) {
    Enter-PipelineStep 'pos-preflight'
    try {
        Invoke-ReleasePreflight 'VentoPOS' $PosRoot 'com.ventopos.ventopos'
        Exit-PipelineStep 'pos-preflight' 'PASS'
    } catch {
        Exit-PipelineStep 'pos-preflight' 'FAIL'
        Write-FailAndExit $_.Exception.Message
    }
}
if ($BuildKeygen) {
    Enter-PipelineStep 'keygen-preflight'
    try {
        Invoke-ReleasePreflight 'VentoPOS_Keygen' $KeygenRoot 'com.ventopos.ventopos_keygen'
        Exit-PipelineStep 'keygen-preflight' 'PASS'
    } catch {
        Exit-PipelineStep 'keygen-preflight' 'FAIL'
        Write-FailAndExit $_.Exception.Message
    }
}
if ($VerifyOnly) {
    Write-Pass 'Secilen mevcut APKlar ve guvenlik kapilari dogrulandi; dosya degistirilmedi.'
    Append-PipelineLog 'RUN_END result=PASS verify-only'
    exit 0
}
$Results = @()
try {
if ($BuildPos) { $Results += (Invoke-VentoPosPipeline) }
if ($BuildKeygen) { $Results += (Invoke-VentoKeygenPipeline) }
$packageLog = New-Object System.Collections.Generic.List[string]
Enter-PipelineStep 'package'
try {
    $Package = New-UpdatePackage $Results (Join-Path $UmbrellaRoot 'dist')
    $packageLog.Add("output_root=$(Join-Path $UmbrellaRoot 'dist')")
    $packageLog.Add("package_dir=$($Package.Directory)")
    $packageLog.Add("package_zip=$($Package.Zip)")
    foreach ($result in $Results) {
        $verified = Join-Path $Package.Directory (Split-Path -Leaf $result.VersionedApk)
        $archiveImmutable = $true
        if ($result.PSObject.Properties['ArchiveImmutable']) {
            $archiveImmutable = [bool]$result.ArchiveImmutable
        }
        # Versioned path is always the unique artifact (…-vX.Y.Z-buildN-…).
        # Release archives stay immutable; TEST builds may overwrite the same
        # versioned file while iterating without bumping the build number.
        if ($archiveImmutable) {
            Publish-VerifiedFile $verified $result.VersionedApk -Immutable
        } else {
            Publish-VerifiedFile $verified $result.VersionedApk
        }
        if ($result.CanonicalApk -cne $result.VersionedApk) {
            Publish-VerifiedFile $verified $result.CanonicalApk
        }
        if ($result.MirroredApk) { Publish-VerifiedFile $verified $result.MirroredApk }
        $packageLog.Add("published=$($result.App) -> $($result.VersionedApk)")
        if ($result.CanonicalApk -cne $result.VersionedApk) {
            $packageLog.Add("latest_alias=$($result.App) -> $($result.CanonicalApk)")
        }
    }
    $packageLog.Add('result=PASS')
    Write-StepLog -LogName 'package' -Content ($packageLog -join [Environment]::NewLine)
    Exit-PipelineStep 'package' 'PASS'
} catch {
    $packageLog.Add('result=FAIL')
    $packageLog.Add("error=$($_.Exception.Message)")
    Write-StepLog -LogName 'package' -Content ($packageLog -join [Environment]::NewLine)
    Write-StepLog -LogName 'error' -Content ($packageLog -join [Environment]::NewLine)
    Exit-PipelineStep 'package' 'FAIL'
    throw
}
$script:ReleaseCommitted = $true
} finally {
    Restore-VersionBackups
}
if (-not $NoGit) {
    $gitLog = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($result in $Results) {
            $repo = if ($result.App -eq 'VentoPOS') { $PosRoot } else { $KeygenRoot }
            $addExit = Invoke-LoggedCommand -LogName ("git-" + $(if ($result.App -eq 'VentoPOS') { 'pos' } else { 'keygen' }) + '-add') -Command { & git -C $repo add -A }
            if ($addExit -ne 0) { throw 'Git staging basarisiz.' }
            $staged = @(& git -C $repo diff --cached --name-only)
            if (@($staged | Where-Object { $_ -match '(^|/)key\.properties$|\.jks$|\.keystore$|^secrets/|^dist/|^debug_symbols/|^build/|\.apk$|\.aab$' }).Count -gt 0) { throw 'Commit icinde gizli dosya veya derleme ciktisi var.' }
            if ($staged.Count -gt 0) {
                $commitExit = Invoke-LoggedCommand -LogName ("git-" + $(if ($result.App -eq 'VentoPOS') { 'pos' } else { 'keygen' }) + '-commit') -Command { & git -C $repo commit -m "chore(release): prepare $($result.App) $($result.VersionSpec)" }
                if ($commitExit -ne 0) { throw 'Git commit basarisiz.' }
            }
            if (-not $NoPush) {
                $pushExit = Invoke-LoggedCommand -LogName ("git-" + $(if ($result.App -eq 'VentoPOS') { 'pos' } else { 'keygen' }) + '-push') -Command { & git -C $repo push origin HEAD }
                if ($pushExit -ne 0) { throw 'Git push basarisiz; yerel paket korunuyor.' }
            }
            $result.GitSummary = 'Istenen Git islemi tamamlandi'
            $gitLog.Add("$($result.App): $($result.GitSummary)")
        }
        $gitLog.Add('result=PASS')
        Write-StepLog -LogName 'git' -Content ($gitLog -join [Environment]::NewLine)
    } catch {
        $gitLog.Add('result=FAIL')
        $gitLog.Add("error=$($_.Exception.Message)")
        Write-StepLog -LogName 'git' -Content ($gitLog -join [Environment]::NewLine)
        throw
    }
}
Write-Pass "Dogrulanmis guncelleme paketi: $($Package.Zip)"
foreach ($applicationPackage in $Package.ApplicationPackages) { Write-Pass "Uygulamaya ozel paket: $($applicationPackage.Zip)" }
Append-PipelineLog 'RUN_END result=PASS'

Write-Section "UNIFIED SAFE RELEASE SONUC RAPORU"
foreach ($r in $Results) {
    Write-Host "  [$($r.App)]" -ForegroundColor Yellow
    Write-Host "    * Surum & Build        : $($r.VersionSpec)" -ForegroundColor White
    Write-Host "    * Surumlu APK          : $($r.VersionedApk) ($($r.SizeMb) MB)" -ForegroundColor Cyan
    if ($r.CanonicalApk -cne $r.VersionedApk) {
        Write-Host "    * Guncel Alias         : $($r.CanonicalApk)" -ForegroundColor Cyan
    }
    if ($r.MirroredApk) {
        Write-Host "    * Merkezi Dist Kopyasi : $($r.MirroredApk)" -ForegroundColor Cyan
    }
    Write-Host "    * Imza Dogrulamasi     : $($r.Certificate)" -ForegroundColor Green
    Write-Host "    * Git Durumu           : $($r.GitSummary)" -ForegroundColor White
    Write-Host ""
}

if (-not $NoOpenDist) {
    Start-Process explorer.exe -WindowStyle Hidden -ArgumentList ('"' + $Package.Directory + '"')
}
