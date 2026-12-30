<#
.SYNOPSIS
  Read-only "drift check": detects whether Windows Update, a driver update or an
  OEM utility silently reverted the esports tuning (interrupt affinity, network
  adapter advanced properties, power plan sub-settings, DWM/GameDVR registry,
  bcdedit timer flags, GPU/NIC driver versions).

.DESCRIPTION
  First run (or -SaveBaseline) stores a JSON snapshot of the tuned state.
  Every next run compares the live system with that snapshot and prints
  CHANGED / MISSING / NEW items. Nothing is modified on the system.
  Exit code: 0 = no drift, 1 = drift detected, 2 = baseline saved.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\check_drift.ps1 -SaveBaseline
  powershell -ExecutionPolicy Bypass -File .\check_drift.ps1
#>
param(
    [string]$BaselinePath = (Join-Path $env:USERPROFILE 'PC_Esports_Baseline.json'),
    [switch]$SaveBaseline
)

$ErrorActionPreference = 'SilentlyContinue'
$snap = [ordered]@{}

function Add-Item([string]$Key, $Value) {
    if ($null -eq $Value) { $Value = '<null>' }
    $snap[$Key] = [string]$Value
}

function Get-RegValue([string]$Path, [string]$Name) {
    $p = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
    if ($p) { return $p.$Name }
    return $null
}

# Locale-independent: the last two 0xXXXXXXXX values of `powercfg /q` are AC and DC indices
function Get-PowerAc([string]$Sub, [string]$Setting) {
    $lines = powercfg /q SCHEME_CURRENT $Sub $Setting 2>$null
    $hex = @($lines | ForEach-Object { if ($_ -match ':\s*(0x[0-9a-fA-F]{8})\s*$') { $Matches[1] } })
    if ($hex.Count -ge 2) { return [Convert]::ToInt32($hex[$hex.Count - 2], 16) }
    return $null
}

# --- 1. Driver versions (GPU + physical NICs) ---
Get-CimInstance Win32_VideoController | ForEach-Object {
    Add-Item "Driver.GPU.$($_.Name)" $_.DriverVersion
}
$nics = Get-NetAdapter -Physical | Where-Object { $_.Status -ne 'Disabled' }
foreach ($n in $nics) {
    Add-Item "Driver.NIC.$($n.InterfaceDescription)" $n.DriverVersion
}

# --- 2. NIC advanced properties + RSC ---
foreach ($n in $nics) {
    Get-NetAdapterAdvancedProperty -Name $n.Name | Where-Object { $_.RegistryKeyword } | ForEach-Object {
        Add-Item "NIC.$($n.InterfaceDescription).$($_.RegistryKeyword)" ($_.RegistryValue -join ',')
    }
    $rsc = Get-NetAdapterRsc -Name $n.Name
    if ($rsc) { Add-Item "NIC.$($n.InterfaceDescription).RSC" ("IPv4={0};IPv6={1}" -f $rsc.IPv4Enabled, $rsc.IPv6Enabled) }
    $pm = Get-NetAdapterPowerManagement -Name $n.Name
    if ($pm) { Add-Item "NIC.$($n.InterfaceDescription).AllowTurnOff" $pm.AllowComputerToTurnOffDevice }
    else     { Add-Item "NIC.$($n.InterfaceDescription).AllowTurnOff" 'n/a (run as admin)' }
}

# --- 3. Interrupt affinity / MSI on present PCI devices ---
Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'PCI\*' } | ForEach-Object {
    $base = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management"
    $pol  = Get-RegValue "$base\Affinity Policy" 'DevicePolicy'
    $mask = Get-RegValue "$base\Affinity Policy" 'AssignmentSetOverride'
    $msi  = Get-RegValue "$base\MessageSignaledInterruptProperties" 'MSISupported'
    if ($null -ne $pol -or $null -ne $mask) {
        $maskHex = if ($mask) { ($mask | ForEach-Object { $_.ToString('X2') }) -join '' } else { '<none>' }
        Add-Item "IRQ.$($_.FriendlyName) [$($_.InstanceId)]" ("Policy={0};Mask={1};MSI={2}" -f $pol, $maskHex, $msi)
    }
}

# --- 4. Power plan ---
$active = (powercfg /getactivescheme) -replace '.*([0-9a-fA-F-]{36}).*', '$1'
Add-Item 'Power.ActiveScheme' $active
Add-Item 'Power.AC.USBSelectiveSuspend' (Get-PowerAc '2a737441-1930-4402-8d77-b2bebba308a3' '48e6b7a6-50f5-4782-a5d4-53bb8f07e226')
Add-Item 'Power.AC.PCIeASPM'            (Get-PowerAc '501a4d13-42af-4429-9fd1-a8218c268e20' 'ee12f906-d277-404b-b6da-e5fa1a576df5')
Add-Item 'Power.AC.WiFiPowerSaving'     (Get-PowerAc '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' '12bbebe6-58d6-4636-95bb-3217ef867c1a')
Add-Item 'Power.AC.ProcThrottleMin'     (Get-PowerAc 'SUB_PROCESSOR' 'PROCTHROTTLEMIN')
Add-Item 'Power.AC.CpMinCores'          (Get-PowerAc 'SUB_PROCESSOR' 'CPMINCORES')
Add-Item 'Power.AC.PerfBoostMode'       (Get-PowerAc 'SUB_PROCESSOR' 'PERFBOOSTMODE')

# --- 5. Windows graphics / DWM / input registry ---
Add-Item 'Reg.GameDVR_Enabled'        (Get-RegValue 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled')
Add-Item 'Reg.AppCaptureEnabled'      (Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled')
Add-Item 'Reg.AutoGameModeEnabled'    (Get-RegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled')
Add-Item 'Reg.HwSchMode'              (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode')
Add-Item 'Reg.EnableTransparency'     (Get-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency')
Add-Item 'Reg.DirectXUserGlobal'      (Get-RegValue 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings')
Add-Item 'Reg.GlobalTimerResolution'  (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests')
Add-Item 'Reg.HiberbootEnabled'       (Get-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled')
Add-Item 'Reg.MouseSpeed'             (Get-RegValue 'HKCU:\Control Panel\Mouse' 'MouseSpeed')
Add-Item 'Reg.ExcludeWUDrivers'       (Get-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate')

# --- 6. VBS / HVCI ---
$dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard
Add-Item 'Security.VBSStatus' $dg.VirtualizationBasedSecurityStatus

# --- 7. bcdedit timer flags (needs admin; reported as n/a otherwise) ---
$bcd = bcdedit /enum '{current}' 2>$null
if ($LASTEXITCODE -eq 0 -and $bcd) {
    $bad = @($bcd | Select-String -Pattern 'useplatformclock|disabledynamictick|useplatformtick|tscsyncpolicy' | ForEach-Object { ($_.Line -split '\s+')[0] })
    Add-Item 'Boot.TimerFlags' $(if ($bad.Count) { $bad -join ',' } else { 'clean' })
} else {
    Add-Item 'Boot.TimerFlags' 'n/a (run as admin)'
}

# --- Save or compare ---
if ($SaveBaseline -or -not (Test-Path $BaselinePath)) {
    $obj = [ordered]@{ Created = (Get-Date).ToString('s'); Computer = $env:COMPUTERNAME; Items = $snap }
    $obj | ConvertTo-Json -Depth 4 | Set-Content -Path $BaselinePath -Encoding UTF8
    Write-Output "Baseline saved: $BaselinePath ($($snap.Count) items)"
    exit 2
}

$base = Get-Content -Path $BaselinePath -Raw -Encoding UTF8 | ConvertFrom-Json
$old = @{}
$base.Items.PSObject.Properties | ForEach-Object { $old[$_.Name] = [string]$_.Value }

$changed = @(); $missing = @(); $new = @()
foreach ($k in $old.Keys) {
    if (-not $snap.Contains($k)) { $missing += $k }
    elseif ($snap[$k] -ne $old[$k]) { $changed += [pscustomobject]@{ Item = $k; Baseline = $old[$k]; Now = $snap[$k] } }
}
foreach ($k in $snap.Keys) { if (-not $old.ContainsKey($k)) { $new += $k } }

Write-Output "=== Drift check vs baseline from $($base.Created) ($BaselinePath) ==="
# Items that only report admin rights are not real drift
$changed = @($changed | Where-Object { $_.Now -notlike 'n/a*' -and $_.Baseline -notlike 'n/a*' })

if ($changed.Count) {
    Write-Output "`n[CHANGED] $($changed.Count)"
    $changed | Sort-Object Item | Format-Table -AutoSize -Wrap | Out-String -Width 250 | Write-Output
}
if ($missing.Count) { Write-Output "`n[MISSING] $($missing.Count) (device/driver removed or setting reset)"; $missing | Sort-Object | ForEach-Object { "  $_" } }
if ($new.Count)     { Write-Output "`n[NEW] $($new.Count) (new driver added new defaults - review power-saving ones!)"; $new | Sort-Object | ForEach-Object { "  $_" } }

if (-not ($changed.Count + $missing.Count + $new.Count)) {
    Write-Output 'PASS: no drift, tuning is intact.'
    exit 0
}
Write-Output "`nWARN: drift detected. Re-apply only the reverted items, then refresh the baseline with -SaveBaseline."
exit 1
