#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Install','Preview','Status')][string]$Mode = 'Install')

$ErrorActionPreference = 'Stop'

# Explicit allowlist. Do not fetch a mutable collection or install sibling resources.
$Orbit = @(
    [pscustomobject]@{Name='Orbit Folders'; Kind='widget'; Id='ca4e2ea0-477e-457e-a8ac-d347a06cf0e6'; Page='yk4uoEd-RX6orNNHoGzw5g/orbit-folder'}
    [pscustomobject]@{Name='Orbit Switcher'; Kind='theme'; Id='00ffe808-b43e-4dbc-8fba-281d436602ac'; Page='AP_oCLQ-TbyPuigdQ2YCrA/orbit-switcher'}
    [pscustomobject]@{Name='Orbit Pulse'; Kind='widget'; Id='7afd5429-2c25-4994-a9d0-6ab588a1c4fc'; Page='ev1UKSwlSZSp0Gq1iKHE_A/orbit-pulse'}
    [pscustomobject]@{Name='Orbit Menu'; Kind='widget'; Id='9c7d717f-c631-410d-9128-d97fe428b7c3'; Page='nH1xf8YxQQ2RKNl_5Ci3ww/orbit-menu'}
    [pscustomobject]@{Name='Orbit Halo'; Kind='widget'; Id='ab8c4997-8875-4557-afb0-77371ac407e3'; Page='q4xJl4h1RVevsHc3GsQH4w/orbit-halo'}
    [pscustomobject]@{Name='Orbit Widgets'; Kind='widget'; Id='559970db-333a-40aa-af2a-9604e36e9540'; Page='VZlw2zM6QKqvKpYE426VQA/orbit-widgets'}
)

function Find-Rainmeter {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $running = @(Get-Process -Name Rainmeter -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $session })
    if ($running.Count) {
        if ($running.Count -gt 1 -or -not $running[0].Path) {
            throw 'Close extra or elevated Rainmeter instances and retry.'
        }
        return $running[0].Path
    }

    $registered = [Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Rainmeter', '', $null)
    foreach ($folder in @($registered, "$env:ProgramW6432\Rainmeter", "$env:ProgramFiles\Rainmeter", "${env:ProgramFiles(x86)}\Rainmeter")) {
        if (-not $folder -or -not [IO.Path]::IsPathRooted($folder) -or $folder.StartsWith('\')) { continue }
        $candidate = Join-Path $folder 'Rainmeter.exe'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
}

function Get-SeelenProcess([string]$Name = 'seelen-ui') {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    Get-Process -Name $Name -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }
}
function Get-SeelenBinary([string]$Name) {
    $running = Get-SeelenProcess | Select-Object -First 1
    $dirs = @()
    if ($running.Path -and $running.Path -notmatch '[\\/]WindowsApps[\\/]') {
        $dirs += Split-Path -Parent $running.Path
    }
    foreach ($base in @($env:ProgramW6432, $env:ProgramFiles, $env:LOCALAPPDATA)) {
        if ($base) { $dirs += Join-Path $base 'Seelen/Seelen UI' }
    }
    foreach ($dir in $dirs) {
        $path = Join-Path $dir $Name
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
    $command = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    if ($env:LOCALAPPDATA) {
        $alias = Join-Path $env:LOCALAPPDATA "Microsoft/WindowsApps/$Name"
        if (Test-Path -LiteralPath $alias -PathType Leaf) { return $alias }
    }
}
function Request-SeelenExit([string]$Tool, [string]$Action) {
    $bin = Get-SeelenBinary $Tool
    if (-not $bin) { throw "Cannot find $Tool. Exit Seelen UI from its menu and retry." }
    $proc = Start-Process -FilePath $bin -ArgumentList $Action -NoNewWindow -PassThru
    if (-not $proc.WaitForExit(10000) -or $proc.ExitCode -ne 0) {
        throw "$Tool $Action failed. Use Seelen UI 2.8.11+ or exit from its menu. No force kill performed."
    }
}
function Stop-Seelen {
    # Never kill the GUI: the watchdog sees that as a crash. Allow the service to
    # restore the native taskbar and wallpaper before touching any profile file.
    $asked = $false
    $serviceAsked = $false
    for ($i=0; $i -lt 40; $i++) {
        $ui = Get-SeelenProcess
        $service = Get-SeelenProcess 'slu-service'
        if (-not $ui -and -not $service) {
            Start-Sleep -Milliseconds 1200
            if (-not (Get-SeelenProcess) -and -not (Get-SeelenProcess 'slu-service')) { return }
        } elseif ($ui -and -not $asked) {
            Request-SeelenExit 'slu.exe' 'quit'
            $asked = $true
        } elseif ($service -and $i -ge 18 -and -not $serviceAsked) {
            Request-SeelenExit 'slu-service.exe' 'stop'
            $serviceAsked = $true
            $asked = $false
        }
        Start-Sleep -Milliseconds 350
    }
    throw 'Seelen UI or its service is still running. No live configuration files will be overwritten.'
}
function Start-Seelen {
    $app = Get-SeelenBinary 'seelen-ui.exe'
    if ($app -and $app -notmatch '[\\/]WindowsApps[\\/]') {
        Start-Process -FilePath $app
    } else {
        $entry = Get-StartApps | Where-Object { $_.AppID -like 'Seelen.SeelenUI_*!*' -and $_.Name -eq 'Seelen UI' } | Select-Object -First 1
        if (-not $entry) { throw 'Seelen UI is not installed. Launch Seelen UI once and retry.' }
        Start-Process explorer.exe -ArgumentList "shell:AppsFolder\$($entry.AppID)"
    }
}

function Find-WorkingWinGet {
    $candidate = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    foreach ($file in @($candidate.Source, (Join-Path $env:LOCALAPPDATA 'Microsoft/WindowsApps/winget.exe'))) {
        if (-not $file -or -not (Test-Path -LiteralPath $file -PathType Leaf)) { continue }
        try {
            $version = & $file --version 2>$null
            if ($LASTEXITCODE -eq 0 -and $version) { return $file }
        } catch { continue }
    }
}
function Install-MissingApp([ValidateSet('Seelen.SeelenUI','Rainmeter.Rainmeter')][string]$Id) {
    $client = Find-WorkingWinGet
    if (-not $client) {
        throw "WinGet unavailable. Install $Id manually and rerun. No system repair attempted."
    }
    & $client install --id $Id --exact --source winget --no-upgrade | Out-Host
    $code = '0x{0:X8}' -f $LASTEXITCODE
    if ($code -notin @('0x00000000','0x8A15002B','0x8A150061','0x8A15010D')) {
        throw "WinGet failed for $Id ($code)."
    }
}

function Initialize-Apps {
    if (-not (Get-SeelenProcess) -and -not (Get-SeelenBinary 'seelen-ui.exe') -and
        -not (Get-AppxPackage -Name Seelen.SeelenUI -ErrorAction SilentlyContinue)) {
        Install-MissingApp 'Seelen.SeelenUI'
    }
    $rain = Find-Rainmeter
    if (-not $rain) {
        Install-MissingApp 'Rainmeter.Rainmeter'
        $rain = Find-Rainmeter
        if (-not $rain) { throw 'Start Rainmeter once and rerun.' }
    }
    if (-not (Get-SeelenProcess 'Rainmeter')) { Start-Process -FilePath $rain }
    Start-OrbitHost
}
function Start-OrbitHost {
    if (-not (Get-SeelenProcess)) { Start-Seelen }
    for ($i=0; $i -lt 60; $i++) {
        if ((Get-SeelenProcess) -and (Get-SeelenBinary 'slu.exe')) {
            Start-Sleep -Seconds 2
            return
        }
        Start-Sleep -Seconds 1
    }
    throw 'Finish Seelen UI setup. Check that slu.exe is available, then rerun.'
}

function Get-OrbitSettings {
    if (-not [IO.File]::Exists($settingsFile)) {
        return [pscustomobject]@{activeThemes=@('@default/theme'); byWidget=[pscustomobject]@{}}
    }
    $options = @{ErrorAction='Stop'}
    if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) { $options.DateKind = 'String' }
    # Seelen briefly locks and rewrites this file after a resource is enabled.
    for ($i=0; $i -lt 6; $i++) {
        try {
            $cfg = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($settingsFile)) @options
            if ($null -ne $cfg) { break }
        } catch { if ($i -eq 5) { throw } }
        Start-Sleep -Milliseconds 250
    }
    if ($cfg -isnot [pscustomobject] -or $null -eq $cfg.activeThemes -or $null -eq $cfg.byWidget) {
        throw 'Unexpected Seelen settings. Open Seelen UI settings, save and retry.'
    }
    return $cfg
}
function Get-OrbitPath($Item) {
    return Join-Path $seelenRoot ('{0}s/{1}.slu' -f $Item.Kind, $Item.Id)
}
function Test-OrbitFile($Item) {
    $file = [IO.FileInfo]::new((Get-OrbitPath $Item))
    return ($file.Exists -and $file.Length -gt 8)
}
function Test-OrbitEnabled($Item,$Config) {
    if ($Item.Kind -eq 'theme') { return ($Item.Id -in $Config.activeThemes) }
    return ($Config.byWidget.($Item.Id).enabled -eq $true)
}
function Get-OrbitStatus {
    $current = $null
    if ([IO.File]::Exists($settingsFile)) { $current = Get-OrbitSettings }
    foreach ($item in $Orbit) {
        [pscustomobject]@{
            Name=$item.Name
            Installed=(Test-OrbitFile $item)
            Enabled=(Test-OrbitEnabled $item $current)
        }
    }
}

function Request-OrbitResource($Item) {
    # Use Seelen's registered protocol. Seelen handles the session and the download.
    $uri = 'seelen-ui.uri://download/production/' + $Item.Id
    Start-Process -FilePath $uri
}
function Install-OrbitFile($Item) {
    if (Test-OrbitFile $Item) { return }
    Write-Host "Downloading $($Item.Name) via Seelen UI..."
    $page = "https://seelen.io/resources/$($Item.Page)"
    try { Request-OrbitResource $Item }
    catch { throw "Cannot open the Seelen protocol. Install $($Item.Name) from $page and retry. $_" }
    for ($i=0; $i -lt 90; $i++) {
        Start-Sleep -Seconds 1
        if (Test-OrbitFile $Item) {
            Start-Sleep -Milliseconds 800
            return
        }
    }
    throw "Not downloaded: $($Item.Name). Check Seelen sign-in and network. Retry or use $page"
}
function Enable-OrbitItem($Item) {
    if (-not (Test-OrbitFile $Item)) { throw "Missing resource: $($Item.Name)" }
    if (Test-OrbitEnabled $Item (Get-OrbitSettings)) { return }
    $cli = Get-SeelenBinary 'slu.exe'
    $path = Get-OrbitPath $Item
    $proc = Start-Process -FilePath $cli -ArgumentList ('resource load {0} "{1}"' -f $Item.Kind,$path) -NoNewWindow -PassThru
    if (-not $proc.WaitForExit(30000) -or $proc.ExitCode -ne 0) {
        throw "Could not load $($Item.Name). Check Seelen UI and the downloaded file: $path"
    }
    for ($i=0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 500
        if (Test-OrbitEnabled $Item (Get-OrbitSettings)) { return }
    }
    throw "Activation not confirmed for $($Item.Name). Check the Seelen UI dialog and rerun."
}

function Save-OrbitSnapshot {
    $backup = Join-Path $stateDir ("before-orbit-" + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($backup)
    foreach ($rel in @('settings.json','data/seelen-weg/state.yml','data/seelen-fancy-toolbar/state.yml')) {
        $path = Join-Path $seelenRoot $rel
        if ([IO.File]::Exists($path)) {
            $to = Join-Path $backup $rel
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.File]::Copy($path,$to)
        }
    }
    Write-Host "Seelen snapshot: $backup"
}
function Update-OrbitHost {
    $oldTheme = '@win10-workbench/aurora-glass'
    $cfg = Get-OrbitSettings
    if ($oldTheme -notin $cfg.activeThemes -and $cfg.byWidget.'@seelen/task-switcher'.enabled -ne $false) { return }
    # Aurora's pins-only filter would hide Orbit Menu. Preserve all unrelated settings.
    Stop-Seelen
    $pending = Join-Path $seelenRoot ([IO.Path]::GetRandomFileName())
    $backup = Join-Path $seelenRoot ([IO.Path]::GetRandomFileName())
    $replaced = $false
    try {
        $cfg = Get-OrbitSettings
        $cfg.activeThemes = @($cfg.activeThemes | Where-Object { $_ -ne $oldTheme })
        if (-not $cfg.activeThemes.Count) { $cfg.activeThemes = @('@default/theme') }
        if ($cfg.byWidget.'@seelen/task-switcher'.enabled -eq $false) {
            $cfg.byWidget.'@seelen/task-switcher'.enabled = $true
        }
        $json = ConvertTo-Json -InputObject $cfg -Depth 100 -WarningAction Stop
        [IO.File]::WriteAllText($pending,$json,[Text.UTF8Encoding]::new($false))
        [IO.File]::Replace($pending,$settingsFile,$backup)
        $replaced = $true
        Start-OrbitHost
        $check = Get-OrbitSettings
        if ($oldTheme -in $check.activeThemes -or $check.byWidget.'@seelen/task-switcher'.enabled -eq $false) {
            throw 'Seelen did not retain the changes.'
        }
        [IO.File]::Delete($backup)
    } catch {
        $reason = $_.Exception.Message
        if ($replaced) {
            Stop-Seelen
            [IO.File]::Copy($backup,$settingsFile,$true)
            [IO.File]::Delete($backup)
        }
        Start-OrbitHost
        throw "Profile change failed. Original settings restored. $reason"
    } finally { [IO.File]::Delete($pending) }
}

function Invoke-OrbitInstall {
    Initialize-Apps
    [void](Get-OrbitSettings)
    Save-OrbitSnapshot
    Write-Host 'Sign in inside Seelen UI if requested. Review any permission prompts. Downloaded items are enabled automatically.'
    foreach ($item in $Orbit) { Install-OrbitFile $item }
    Update-OrbitHost
    foreach ($item in $Orbit) {
        Write-Host "Checking $($item.Name)..."
        Enable-OrbitItem $item
    }
    $status = @(Get-OrbitStatus)
    $status | Format-Table -AutoSize | Out-Host
    if (@($status | Where-Object { -not $_.Installed -or -not $_.Enabled }).Count) {
        throw 'Incomplete setup. Check Seelen UI and rerun.'
    }
    Write-Host '6/6 Orbit resources installed and enabled in settings. Open Orbit Menu to review permissions.'
}

if ($Mode -eq 'Preview') {
    Write-Output 'Install missing apps only: Seelen.SeelenUI, Rainmeter.Rainmeter. Preserve Rainmeter skins.'
    Write-Output 'Back up Seelen settings. Disable Aurora Glass if active. Enable the built-in task switcher if disabled.'
    foreach ($item in $Orbit) { Write-Output ("{0} ({1}) https://seelen.io/resources/{2}" -f $item.Name,$item.Kind,$item.Page) }
    return
}
if ($env:OS -ne 'Windows_NT') { throw 'Windows is required.' }
$seelenRoot = Join-Path $env:APPDATA 'com.seelen.seelen-ui'
$settingsFile = Join-Path $seelenRoot 'settings.json'
if ($Mode -eq 'Status') { Get-OrbitStatus; return }
if (-not $PSCmdlet.ShouldProcess('Current Windows user','Install Rainmeter, Seelen UI and six Orbit resources')) { return }
$stateDir = Join-Path $env:LOCALAPPDATA 'Win10Workbench-Orbit'
[void][IO.Directory]::CreateDirectory($stateDir)
$lock = [IO.File]::Open((Join-Path $stateDir 'install.lock'),'OpenOrCreate','ReadWrite','None')
try { Invoke-OrbitInstall } finally { $lock.Dispose() }
