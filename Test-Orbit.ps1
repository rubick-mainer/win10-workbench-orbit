#Requires -Version 5.1
# No network, package manager, registry or desktop calls. Simulate Seelen in a temporary directory.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Install-Orbit.ps1') -Mode Preview | Out-Null
function Assert-Orbit($ok,$label) { if (-not $ok) { throw "FAIL: $label" } }
$root = Join-Path ([IO.Path]::GetTempPath()) "Orbit test $([guid]::NewGuid())"
$seelenRoot = Join-Path $root 'Seelen'
$settingsFile = Join-Path $seelenRoot 'settings.json'
$stateDir = Join-Path $root 'state'
[void][IO.Directory]::CreateDirectory($seelenRoot)
$script:requests = @()
$script:activated = @()
$script:restarts = 0
$script:missing = $false
$script:fail = $false
function Start-Sleep {}
function Stop-Seelen { $script:restarts++ }
function Start-OrbitHost {
    if ($script:fail) { $script:fail=$false; throw 'mock startup failure' }
}
function Get-SeelenProcess { return 'running' }
function Get-SeelenBinary { return 'mock-slu' }
function Find-Rainmeter { return 'existing-rainmeter' }
function Install-MissingApp { throw 'unnecessary package' }
function Start-Process($FilePath,$ArgumentList,[switch]$NoNewWindow,[switch]$PassThru) {
    if ($FilePath -match '^seelen-ui\.uri://download/production/([0-9a-f-]{36})$') {
        $uuid = $Matches[1]
        $item = $Orbit | Where-Object { $_.Id -eq $uuid }
        Assert-Orbit ($null -ne $item) 'known ID'
        $script:requests += $uuid
        if ($script:missing) { return }
        $file = Get-OrbitPath $item
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
        [IO.File]::WriteAllText($file,'test resource')
        return
    }
    Assert-Orbit ($FilePath -eq 'mock-slu' -and $ArgumentList -match '^resource load (widget|theme) "([^"]+)"$') 'CLI syntax'
    $kind = $Matches[1]
    $file = $Matches[2]
    $id = [IO.Path]::GetFileNameWithoutExtension($file)
    Assert-Orbit ([IO.File]::Exists($file) -and $file.EndsWith("$($kind)s$([IO.Path]::DirectorySeparatorChar)$id.slu")) 'resource path'
    $script:activated += $id
    $state = Get-OrbitSettings
    if ($kind -eq 'theme') { $state.activeThemes += $id }
    else { Add-Member -InputObject $state.byWidget -NotePropertyName $id -NotePropertyValue @{enabled=$true} -Force }
    [IO.File]::WriteAllText($settingsFile,($state | ConvertTo-Json -Depth 20))
    $proc = [pscustomobject]@{ExitCode=0}
    Add-Member -InputObject $proc -MemberType ScriptMethod -Name WaitForExit -Value { return $true }
    return $proc
}
try {
    Assert-Orbit ($Orbit.Count -eq 6 -and @($Orbit.Id | Sort-Object -Unique).Count -eq 6) 'six unique resources'
    Assert-Orbit (($Orbit.Name -join ',') -ceq 'Orbit Folders,Orbit Switcher,Orbit Pulse,Orbit Menu,Orbit Halo,Orbit Widgets') 'specific allowlist'
    Assert-Orbit (($Orbit.Kind -join ',') -ceq 'widget,theme,widget,widget,widget,widget') 'one theme'
    Assert-Orbit (@(Get-OrbitStatus | Where-Object Installed).Count -eq 0) 'empty desktop'
    $old = '{"language":"ru","activeThemes":["@default/theme","@win10-workbench/aurora-glass","@other/custom"],"byWidget":{"@seelen/task-switcher":{"enabled":false},"@seelen/wallpaper-manager":{"enabled":false}}}'
    [IO.File]::WriteAllText($settingsFile,$old)
    $script:missing=$true
    try { Invoke-OrbitInstall; throw 'unexpected success' }
    catch { Assert-Orbit ($_.Exception.Message -like 'Not downloaded*') 'timeout' }
    Assert-Orbit ([IO.File]::ReadAllText($settingsFile) -ceq $old) 'download failure keeps original'
    $script:missing=$false
    $script:fail=$true
    try { Update-OrbitHost; throw 'unexpected success' }
    catch { Assert-Orbit ($_.Exception.Message -like '*Original settings restored*') 'restart failure' }
    Assert-Orbit ([IO.File]::ReadAllText($settingsFile) -ceq $old) 'restore on failure'
    $script:requests=@()
    $script:restarts=0
    Invoke-OrbitInstall
    $cfg = Get-OrbitSettings
    Assert-Orbit ($cfg.byWidget.'@seelen/task-switcher'.enabled -and '@win10-workbench/aurora-glass' -notin $cfg.activeThemes) 'old filter removed and switcher enabled'
    Assert-Orbit ($cfg.language -eq 'ru' -and '@other/custom' -in $cfg.activeThemes -and $cfg.byWidget.'@seelen/wallpaper-manager'.enabled -eq $false) 'unrelated settings preserved'
    Assert-Orbit (@(Get-OrbitStatus | Where-Object { $_.Enabled -and $_.Installed }).Count -eq 6) 'all enabled'
    Invoke-OrbitInstall
    Assert-Orbit ($script:requests.Count -eq 6 -and $script:activated.Count -eq 6 -and $script:restarts -eq 1) 'idempotence'
    [IO.File]::Delete($settingsFile)
    Invoke-OrbitInstall
    Assert-Orbit ($script:requests.Count -eq 6 -and $script:activated.Count -eq 12) 'fresh settings, already downloaded'
    Write-Output 'PASS Orbit'
} finally { [IO.Directory]::Delete($root,$true) }
