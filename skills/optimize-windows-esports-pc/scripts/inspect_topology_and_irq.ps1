$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Output "==================== 1. SYSTEM, BIOS, CPU, RAM, PAGEFILE, SSD ===================="
$cs   = Get-CimInstance Win32_ComputerSystem
$os   = Get-CimInstance Win32_OperatingSystem
$bios = Get-CimInstance Win32_BIOS
$cpu  = Get-CimInstance Win32_Processor
$bat  = Get-CimInstance Win32_Battery
Write-Output "Model: $($cs.Manufacturer) $($cs.Model) | FormFactor: $(if($bat){'Laptop'}else{'Desktop'})"
Write-Output "OS: $($os.Caption) | Version: $($os.Version) | Build: $($os.BuildNumber) | Boot: $($os.LastBootUpTime)"
Write-Output "BIOS: $($bios.SMBIOSBIOSVersion) | ReleaseDate: $($bios.ReleaseDate)"
Write-Output "CPU: $($cpu.Name) | Cores/Threads: $($cpu.NumberOfCores)/$($cpu.NumberOfLogicalProcessors) | MaxClock: $($cpu.MaxClockSpeed) MHz"
Write-Output "RAM Visible: $([math]::Round($os.TotalVisibleMemorySize/1MB,2)) GB | RAM Free: $([math]::Round($os.FreePhysicalMemory/1MB,2)) GB | AutoPagefile: $($cs.AutomaticManagedPagefile)"

Write-Output "--- Physical RAM ---"
Write-Output ((Get-CimInstance Win32_PhysicalMemory | Select-Object DeviceLocator, BankLabel, @{N='GB';E={[math]::Round($_.Capacity/1GB,1)}}, Speed, ConfiguredClockSpeed, Manufacturer | Format-Table -AutoSize | Out-String).TrimEnd())

Write-Output "--- Pagefile & Disks ---"
Write-Output "Registry PagingFiles: $((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management').PagingFiles -join ', ')"
Write-Output ((Get-Volume | Where-Object { $_.DriveLetter } | Select-Object DriveLetter, @{N='SizeGB';E={[math]::Round($_.Size/1GB,1)}}, @{N='FreeGB';E={[math]::Round($_.SizeRemaining/1GB,1)}}, @{N='FreePct';E={if($_.Size -gt 0){[math]::Round($_.SizeRemaining/$_.Size*100,1)}else{0}}} | Format-Table -AutoSize | Out-String).TrimEnd())

Write-Output "--- CPPC Per-CPU MaxPerfPct (detects hybrid P+E vs uniform cores, locale-independent) ---"
$ev55 = Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Processor-Power'; Id=55} -MaxEvents ($cpu.NumberOfLogicalProcessors) -ErrorAction SilentlyContinue
foreach ($e in $ev55) {
    $xml = [xml]$e.ToXml()
    $data = @{}
    foreach ($d in $xml.Event.EventData.Data) { $data[$d.Name] = $d.'#text' }
    if ($data.ContainsKey('Number') -and $data.ContainsKey('MaximumPerformancePercent')) {
        Write-Output ("  CPU {0,2} (Grp {1}): MaxPerfPct={2} | NominalFreq={3} MHz | MinPerfPct={4}" -f $data['Number'], $data['Group'], $data['MaximumPerformancePercent'], $data['NominalFrequency'], $data['MinimumPerformancePercent'])
    }
}

Write-Output "==================== 2. GPU, DISPLAY, REBAR & GRAPHICS SETTINGS ===================="
Write-Output ((Get-CimInstance Win32_VideoController | Select-Object Name, Status, DriverVersion, DriverDate, CurrentRefreshRate, CurrentHorizontalResolution, CurrentVerticalResolution | Format-List | Out-String).TrimEnd())
if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
    nvidia-smi -q | Select-String -Pattern "Product Name|Driver Version|BAR1|Total|Current Power Limit|Max Power Limit|GPU Current Temp" | Select-Object -First 14
}
Write-Output "DirectXUserGlobalSettings: $((Get-ItemProperty 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences').DirectXUserGlobalSettings)"
Write-Output "HAGS (HwSchMode): $((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers').HwSchMode) (2=ON)"
Write-Output "EnableTransparency: $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').EnableTransparency) (0=OFF)"
Write-Output "GlobalTimerResolutionRequests: $((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel').GlobalTimerResolutionRequests) (1=ON)"
Write-Output "GameMode: $((Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar').AutoGameModeEnabled) | GameDVR_Enabled: $((Get-ItemProperty 'HKCU:\System\GameConfigStore').GameDVR_Enabled)"
$dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction SilentlyContinue
Write-Output "VBS Status: $($dg.VirtualizationBasedSecurityStatus) | SecurityServicesRunning: $($dg.SecurityServicesRunning -join ',')"

Write-Output "==================== 3. POWER SCHEME & HIDDEN CPU / PCIe / USB / WI-FI ===================="
powercfg /getactivescheme
powercfg /list
foreach ($s in @(
    @("PROCTHROTTLEMIN", "SUB_PROCESSOR", "PROCTHROTTLEMIN"),
    @("PROCTHROTTLEMAX", "SUB_PROCESSOR", "PROCTHROTTLEMAX"),
    @("PERFBOOSTMODE",   "SUB_PROCESSOR", "be337238-0d82-4146-a960-4f3749d470c7"),
    @("CPMINCORES",      "SUB_PROCESSOR", "0cc5b647-c1df-4637-891a-dec35c318583"),
    @("PCIe_ASPM",       "SUB_PCIEXPRESS","ASPM"),
    @("WiFi_PowerSave",  "19cbb8fa-5279-450e-9fac-8a3d5fedd0c1", "12bbebe6-58d6-4636-95bb-3217ef867c1a"),
    @("USB_SelSuspend",  "2a737441-1930-4402-8d77-b2bebba308a3", "48e6b7a6-50f5-4782-a5d4-53bb8f07e226")
)) {
    $out = powercfg /qh SCHEME_CURRENT $s[1] $s[2] 2>&1 | Select-String -Pattern "Текущий индекс|Current AC|Current DC|0x[0-9a-fA-F]{8}$" | Select-Object -Last 2
    if ($out) { Write-Output ("  {0,-16}: {1}" -f $s[0], (($out | ForEach-Object { $_.Line.Trim() }) -join ' | ')) }
}
$ov = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes" -ErrorAction SilentlyContinue
Write-Output "Power Overlay: Active=$($ov.ActivePowerScheme) | AC=$($ov.ActiveOverlayAcPowerScheme)"

Write-Output "==================== 4. PCI DEVICES, MSI MODE & INTERRUPT AFFINITY ===================="
$targets = Get-PnpDevice -PresentOnly | Where-Object {
    $_.InstanceId -like 'PCI\*' -and (
        $_.Class -in @('Display','Net','USB','MEDIA','System','SCSIAdapter') -and (
            $_.FriendlyName -match 'NVIDIA|Radeon|Intel.*Arc|MediaTek|MT79|RZ6|Realtek|Intel.*Wi-Fi|Intel.*Ethernet|Killer|xHCI|USB.*Host|USB.*3\.|Audio|HD Audio|High Definition Audio|NVMe|NVM Express'
        )
    )
} | Sort-Object Class, FriendlyName

foreach ($d in $targets) {
    $base = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters\Interrupt Management"
    $msi  = Get-ItemProperty "$base\MessageSignaledInterruptProperties" -ErrorAction SilentlyContinue
    $aff  = Get-ItemProperty "$base\Affinity Policy" -ErrorAction SilentlyContinue
    $ovr  = if ($aff.AssignmentSetOverride) { ($aff.AssignmentSetOverride | ForEach-Object { $_.ToString('X2') }) -join '-' } else { '' }
    Write-Output ("[{0}] {1}" -f $d.Class, $d.FriendlyName)
    Write-Output ("    ID: {0}" -f $d.InstanceId)
    Write-Output ("    MSI={0} | MaxMsg={1} | Policy={2} | Priority={3} | Override={4}" -f $msi.MSISupported, $msi.MessageNumberLimit, $aff.DevicePolicy, $aff.DevicePriority, $ovr)
}

Write-Output "==================== 5. TRACE GAMING MOUSE -> EXACT PCI USB xHCI CONTROLLER ===================="
$mice = Get-PnpDevice -Class Mouse -PresentOnly | Where-Object { $_.Status -eq 'OK' }
foreach ($m in $mice) {
    Write-Output "Mouse: $($m.FriendlyName) | ID=$($m.InstanceId)"
    $curId = $m.InstanceId
    for ($hop = 0; $hop -lt 6; $hop++) {
        $parent = (Get-PnpDeviceProperty -InstanceId $curId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction SilentlyContinue).Data
        if (-not $parent) { break }
        $pDev = Get-PnpDevice -InstanceId $parent -ErrorAction SilentlyContinue
        Write-Output "  ^ Parent[$hop]: $($pDev.FriendlyName) | $parent"
        $curId = $parent
        if ($parent -like 'PCI\*') { break }
    }
}

Write-Output "==================== 6. NETWORK ADAPTERS, HARDWARE IDs & ALL ADVANCED PROPS ===================="
Write-Output ((Get-NetAdapter | Select-Object Name, InterfaceDescription, Status, LinkSpeed, DriverVersion, DriverDate | Format-Table -AutoSize -Wrap | Out-String).TrimEnd())
Write-Output ((Get-NetAdapterRsc | Format-Table -AutoSize | Out-String).TrimEnd())
Get-ChildItem "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}" | ForEach-Object {
    $p = Get-ItemProperty $_.PSPath
    if ($p.MatchingDeviceId -like 'PCI\*') {
        Write-Output "NIC $($_.PSChildName): $($p.DriverDesc) | Ver=$($p.DriverVersion) | Date=$($p.DriverDate) | PnPCap=$($p.PnPCapabilities) | HWID=$($p.MatchingDeviceId)"
    }
}
foreach ($ad in (Get-NetAdapter | Where-Object { $_.HardwareInterface -eq $true })) {
    Write-Output "--- Advanced Props: $($ad.Name) [$($ad.Status)] ---"
    $props = Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue
    if ($props) {
        Write-Output (($props | Select-Object DisplayName, DisplayValue, RegistryKeyword, RegistryValue | Format-Table -AutoSize | Out-String).TrimEnd())
    }
}

Write-Output "==================== 7. TOP RAM / CPU PROCESSES & OEM SERVICES ===================="
Write-Output ((Get-Process | Sort-Object WS -Descending | Select-Object -First 15 ProcessName, Id, @{N='MemMB';E={[math]::Round($_.WS/1MB,1)}}, @{N='CPU_s';E={[math]::Round($_.CPU,1)}} | Format-Table -AutoSize | Out-String).TrimEnd())
$oemSvc = Get-Service | Where-Object { $_.Status -eq 'Running' -and $_.Name -match 'Armoury|ASUS|^ROG|Nahimic|Aura|Lighting|MSI|Lenovo|Vantage|Razer|Synapse|LGHUB|Overwolf|Afterburner|Windhawk' }
if ($oemSvc) {
    Write-Output (($oemSvc | Select-Object Name, DisplayName, Status, StartType | Format-Table -AutoSize | Out-String).TrimEnd())
} else {
    Write-Output "No heavy OEM / RGB / overlay services running."
}
