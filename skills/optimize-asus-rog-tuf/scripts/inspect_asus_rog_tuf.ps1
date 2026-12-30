<#
.SYNOPSIS
  Read-only platform diagnostic script for ASUS ROG (Strix, SCAR, Zephyrus, Flow)
  and ASUS TUF Gaming (A15/A16/A17, F15/F16/F17) laptops on Windows 10/11.

.DESCRIPTION
  Inspects ASUS chassis/lineup, BIOS & ASUS System Control Interface v3, battery &
  AC power state, CPU topology class (AMD Single-CCX, Dual-CCD HX/X3D, Zen5+5c,
  Intel Hybrid P+E, HX vs H), MUX / Optimus / Advanced Optimus / Radeon Advantage
  display routing, G-Helper config.json vs Armoury Crate / MyASUS / Nahimic bloat,
  Wi-Fi/LAN chip class + M.2 CNVi/PCIe upgrade compatibility, installed esports
  games & anti-cheat requirements (TPM / Secure Boot / VBS), and recent thermal /
  WHEA / Wi-Fi events. Makes zero changes to the system.
#>
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Output "==================== 1. ASUS MODEL, CHASSIS CLASS, BIOS & POWER SOURCE ===================="
$cs    = Get-CimInstance Win32_ComputerSystem
$board = Get-CimInstance Win32_BaseBoard
$bios  = Get-CimInstance Win32_BIOS
$os    = Get-CimInstance Win32_OperatingSystem
$bat   = Get-CimInstance Win32_Battery

$modelStr = "$($cs.Manufacturer) $($cs.Model) $($board.Product)".Trim()
$lineup = switch -Regex ($modelStr) {
    'SCAR|G533|G733|G634|G834'               { 'ROG Strix SCAR (Thick chassis, Factory Liquid Metal)' ; break }
    'Strix|G512|G513|G713|G614|G814'         { 'ROG Strix G (Thick chassis, Factory Liquid Metal on 2021+)' ; break }
    'Zephyrus|GA401|GA402|GA403|GA503|GU603|GU604|GU605|GX650' { 'ROG Zephyrus (Slim chassis, tighter thermal budget, check soldered RAM / OLED)' ; break }
    'Flow|GV301|GV302|GV601|GZ301'           { 'ROG Flow (Ultra-compact 2-in-1, tight SPL budget)' ; break }
    'TUF.*A1[4567]|FA506|FA507|FA607|FA617|FA706|FA707|FA401' { 'ASUS TUF Gaming A-Series (AMD platform, paste/PTM7950)' ; break }
    'TUF.*F1[567]|FX505|FX506|FX507|FX516|FX517|FX607|FX706|FX707' { 'ASUS TUF Gaming F-Series (Intel platform, paste/PTM7950)' ; break }
    'ASUS|ROG|TUF'                           { 'ASUS Laptop (Generic ROG/TUF/VivoBook)' ; break }
    default                                  { 'Non-ASUS / Desktop (use optimize-windows-esports-pc for generic PC)' }
}

Write-Output "Detected System : $modelStr"
Write-Output "ASUS Lineup     : $lineup"
Write-Output "OS              : $($os.Caption) | Build $($os.BuildNumber) ($(if([int]$os.BuildNumber -ge 22000){'Windows 11'}else{'Windows 10'}))"
Write-Output "BIOS            : $($bios.SMBIOSBIOSVersion) | Date: $($bios.ReleaseDate)"
if ($bat) {
    $acOnline = ($bat.BatteryStatus -notin @(1, 4, 5)) # 1 = Discharging
    Write-Output "Battery Status  : Charge=$($bat.EstimatedChargeRemaining)% | StatusCode=$($bat.BatteryStatus) | OnAC=$acOnline"
} else {
    Write-Output "Battery Status  : No battery reported (Desktop or battery disconnected)"
}

$sci = Get-PnpDevice -PresentOnly | Where-Object { $_.FriendlyName -match 'ASUS System Control Interface' -or $_.InstanceId -match 'ACPI\\ASUS' }
foreach ($s in $sci) {
    $drv = Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceID -eq $s.InstanceId } | Select-Object -First 1
    Write-Output "ASUS SCI Driver : $($s.FriendlyName) | Status=$($s.Status) | Ver=$($drv.DriverVersion)"
}

Write-Output "`n==================== 2. CPU ARCHITECTURE CLASS & RAM / VRAM BALANCE ===================="
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$cName = $cpu.Name.Trim()
$cores = [int]$cpu.NumberOfCores
$threads = [int]$cpu.NumberOfLogicalProcessors

$cpuClass = if ($cName -match 'AMD|Ryzen') {
    if ($cName -match 'X3D') { 'AMD Dragon Range Dual-CCD 3D V-Cache (Keep CCD0 clean, Game Mode ON mandatory!)' }
    elseif ($cName -match '7845HX|7940HX|7945HX|9955HX' -or $cores -ge 12 -and $cName -match 'HX\b' -and $cName -notmatch 'AI') { 'AMD Dragon Range Dual-CCD HX (Keep CCD0 clean, pin IRQs to CCD1)' }
    elseif ($cName -match 'AI 9|HX 370|365') { 'AMD Zen 5 + Zen 5c Hybrid (Keep first 4 Zen5 cores clean, pin IRQs to Zen5c)' }
    else { 'AMD Ryzen Mobile Single-CCX (Check Curve Optimizer support & CPPC order)' }
} elseif ($cName -match 'Intel') {
    $unlocked = if ($cName -match 'HX\b|HK\b') { 'HX/HK (Check BIOS/UV support & 0x12B+ microcode)' } else { 'H/P/U (UV locked - tune PL1/PL2)' }
    if ($threads -lt ($cores * 2) -and $cName -notmatch 'Ultra [579] 2') { "Intel Hybrid P+E ($unlocked; Audio/NIC -> E-cores, GPU/Mouse -> last P-cores)" }
    elseif ($cName -match 'Ultra [579] 2') { "Intel Core Ultra Series 2 P+E without HT ($unlocked)" }
    else { "Intel Uniform Cores ($unlocked)" }
} else { 'Unknown CPU' }

Write-Output "CPU             : $cName ($cores C / $threads T)"
Write-Output "CPU Tuning Class: $cpuClass"

$dimms = @(Get-CimInstance Win32_PhysicalMemory)
$totalRamGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
$freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
$formFactors = ($dimms | ForEach-Object { $_.FormFactor } | Select-Object -Unique) -join ',' # 12=SODIMM, 13=RowOfChips(soldered)
$solderedHint = if ($dimms.ForEach({$_.FormFactor}) -contains 13 -or ($dimms | Where-Object { $_.DeviceLocator -match 'Onboard|Row' })) { 'Yes (partially or fully soldered)' } else { 'SO-DIMM slots (or SMBIOS generic)' }
Write-Output "RAM             : $totalRamGB GB total ($freeRamGB GB free now) | Modules=$($dimms.Count) | Speeds=$(($dimms.ConfiguredClockSpeed | Select-Object -Unique) -join '/') MHz | Soldered=$solderedHint"

Write-Output "`n==================== 3. GPU, MUX / OPTIMUS MODE & PANEL ===================="
$gpus = @(Get-CimInstance Win32_VideoController)
foreach ($g in $gpus) {
    $vramGB = if ($g.AdapterRAM -gt 0) { [math]::Round($g.AdapterRAM / 1GB, 1) } else { 'n/a (check nvidia-smi)' }
    Write-Output "GPU             : $($g.Name) | Status=$($g.Status) | Drv=$($g.DriverVersion) | Mode=$($g.CurrentHorizontalResolution)x$($g.CurrentVerticalResolution)@$($g.CurrentRefreshRate)Hz"
}
$hasIGPU = [bool]($gpus | Where-Object { $_.Name -match 'Intel.*Graphics|Intel.*Arc|AMD Radeon\(TM\) Graphics|Radeon [678]\d0M' -and $_.Status -eq 'OK' })
$hasNV   = [bool]($gpus | Where-Object { $_.Name -match 'NVIDIA' -and $_.Status -eq 'OK' })
$hasAMDd = [bool]($gpus | Where-Object { $_.Name -match 'Radeon RX' -and $_.Status -eq 'OK' })

# Trace active monitor parent GPU so laptops keeping iGPU enumerated in Ultimate mode are detected accurately
$panelParents = @()
Get-PnpDevice -Class Monitor -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'OK' } | ForEach-Object {
    $pId = (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction SilentlyContinue).Data
    if ($pId) {
        $pDev = Get-PnpDevice -InstanceId $pId -ErrorAction SilentlyContinue
        if ($pDev) {
            $panelParents += $pDev.FriendlyName
            Write-Output "Display Route   : $($_.FriendlyName) -> $($pDev.FriendlyName)"
        }
    }
}
$panelOnDGPU = [bool]($panelParents | Where-Object { $_ -match 'NVIDIA|Radeon RX' })
$panelOnIGPU = [bool]($panelParents | Where-Object { $_ -match 'Intel.*Graphics|Intel.*Arc|AMD Radeon\(TM\) Graphics|Radeon [678]\d0M' })

$muxState = if (($hasNV -and -not $hasIGPU) -or ($hasNV -and $panelOnDGPU -and -not $panelOnIGPU)) { 'dGPU-Only (MUX Ultimate / NVIDIA GPU Only active) -> OPTIMAL' }
            elseif (($hasAMDd -and -not $hasIGPU) -or ($hasAMDd -and $panelOnDGPU -and -not $panelOnIGPU)) { 'dGPU-Only (AMD SmartAccess Graphics / MUX Ultimate active) -> OPTIMAL' }
            elseif (($hasNV -or $hasAMDd) -and ($hasIGPU -or $panelOnIGPU)) { 'Hybrid / Optimus active (internal panel routed via iGPU - switch to Ultimate/dGPU-Only for max 1% Low FPS, or keep Standard/Optimized if using internal AMD FreeSync Premium on 2022 ROG panels)' }
            else { 'iGPU-Only / Eco Mode active (dGPU disabled or asleep!)' }
Write-Output "MUX / Routing   : $muxState"
if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
    $nvsmi = nvidia-smi --query-gpu=name,memory.total,power.limit,power.max_limit,temperature.gpu,pstate --format=csv,noheader 2>$null
    if ($nvsmi) { Write-Output "nvidia-smi      : $nvsmi" }
}

Write-Output "`n==================== 4. ASUS SOFTWARE STACK: G-HELPER vs ARMOURY CRATE & BLOAT ===================="
$ghProc = Get-Process -Name 'GHelper' -ErrorAction SilentlyContinue
$ghCfgPath = Join-Path $env:APPDATA 'GHelper\config.json'
$acAppx = Get-AppxPackage -Name '*ArmouryCrate*' -ErrorAction SilentlyContinue
$acDir  = (Test-Path 'C:\Program Files\ASUS\ARMOURY CRATE Service') -or (Test-Path 'C:\Program Files (x86)\ASUS\ArmouryDevice')
# Ignore disabled ArmouryCrateControlInterface hardware driver stub when G-Helper is cleanly installed
$acSvc  = Get-Service -Name 'ArmouryCrate*' -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -ne 'ArmouryCrateControlInterface' -or $_.Status -eq 'Running' -or $_.StartType -ne 'Disabled'
}
$acInstalled = [bool]($acAppx -or $acDir -or $acSvc)

Write-Output "G-Helper Running      : $([bool]$ghProc) | ConfigExists: $(Test-Path $ghCfgPath)"
Write-Output "Armoury Crate Present : $acInstalled"
if ($acInstalled) {
    Write-Output "  [RECOMMENDATION] Armoury Crate detected -> Proactively offer uninstalling via official ASUS Armoury Crate Uninstall Tool and installing G-Helper (always give user the option to decline and keep Armoury Crate)."
}
if (Test-Path $ghCfgPath) {
    try {
        $ghCfg = Get-Content $ghCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $keys = @('performance_1','performance_0','gpu_mode','charge_limit','overdrive','aura_mode','cpu_uv','igpu_uv','gpu_core','gpu_memory','auto_apply_power','limit_total','limit_slow','limit_fast','cpu_temp')
        $summary = foreach ($k in $keys) {
            $v = $ghCfg.$k
            if ($null -ne $v) { "$k=$v" }
        }
        Write-Output "G-Helper Config : $($summary -join ' | ')"
        if ($ghCfg.aura_mode -match 'AUDIO|Music|3') {
            Write-Output "  [WARN] G-Helper aura_mode appears set to Audio/Music - check for constant WASAPI audio loopback!"
        }
        $ab = Get-Process -Name 'MSIAfterburner' -ErrorAction SilentlyContinue
        if ($ab -and (($ghCfg.gpu_core -and [int]$ghCfg.gpu_core -ne 0) -or ($ghCfg.gpu_memory -and [int]$ghCfg.gpu_memory -ne 0))) {
            Write-Output "  [WARN] MSI Afterburner is running AND G-Helper has non-zero GPU offsets (gpu_core/gpu_memory) -> profile switch will reset Afterburner VF curve!"
        }
    } catch {
        Write-Output "G-Helper Config : Failed to parse JSON"
    }
}

$asusSvcs = Get-Service | Where-Object { $_.Name -match 'Armoury|ASUS|^ROG|LightingService|Aura|Nahimic|Sonic|A-Volute|MyASUS|AcPowerNotification' }
if ($asusSvcs) {
    Write-Output "--- ASUS / Audio Services ---"
    $asusSvcs | Select-Object Name, Status, StartType | Format-Table -AutoSize | Out-String | ForEach-Object { $_.TrimEnd() } | Write-Output
}

Write-Output "`n==================== 5. WI-FI / ETHERNET CHIPSET & UPGRADE COMPATIBILITY ===================="
$physNics = Get-NetAdapter -Physical
foreach ($n in $physNics) {
    $desc = $n.InterfaceDescription
    $advice = switch -Regex ($desc) {
        'MT7921|MT7922|MT7925|RZ608|RZ616' { 'MediaTek Wi-Fi: MUST disable LowPowerEnable, AMSDURx/Tx, UAPSDSupport, RSC, set RoamIndicateTh=Lowest & PnPCapabilities=24 after every driver update!' ; break }
        'RTL8852|RTL8822|Realtek.*Wi-Fi|Realtek.*802\.11' { 'Realtek Wi-Fi (common on TUF): prone to ping spikes - update WHQL CAB & disable PowerSavingMode/LeisurePs, Roaming, RSC, PnPCapabilities=24!' ; break }
        'Intel.*Wi-Fi|AX200|AX201|AX210|AX211|BE200' { 'Intel Wi-Fi: disable Packet Coalescing, Throughput Booster, U-APSD, set MIMO Power Save=No SMPS, Roaming=Lowest.' ; break }
        'Realtek.*2\.5GbE|Realtek.*Gaming|Realtek.*PCIe GbE' { 'Realtek Ethernet: disable *EEE, AdvancedEEE, EnableGreenEthernet, PowerSavingMode, WakeOn*, PnPCapabilities=24.' ; break }
        default { 'Standard NIC - check power saving & RSC.' }
    }
    Write-Output "NIC [$($n.Status)] : $($n.Name) | $desc | Drv $($n.DriverVersion) ($($n.DriverDate))"
    Write-Output "  -> $advice"
}
if ($cName -match 'AMD|Ryzen') {
    Write-Output "M.2 Wi-Fi Note  : AMD platform -> DO NOT use Intel CNVi cards (AX201/AX211/BE201). Safe upgrade is standard PCIe M.2 2230 Intel AX210."
}

Write-Output "`n==================== 6. INSTALLED ESPORTS GAMES & ANTI-CHEAT SECURITY STATE ===================="
$sb = try { Confirm-SecureBootUEFI } catch { 'Unknown/Non-Admin' }
$dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard
$tpm = Get-CimInstance -Namespace root\cimv2\Security\MicrosoftTpm -ClassName Win32_Tpm
Write-Output "Security State  : SecureBoot=$sb | TPM_Present=$([bool]$tpm) | VBS_Status=$($dg.VirtualizationBasedSecurityStatus) | RunningServices=$($dg.SecurityServicesRunning -join ',')"

$foundGames = New-Object System.Collections.Generic.List[string]
# Steam games via registry + libraryfolders.vdf
$steamPath = (Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamPath
if (-not $steamPath) { $steamPath = 'C:\Program Files (x86)\Steam' }
$steamMap = @{
    '570'     = 'Dota 2 (Source 2, VAC)'
    '730'     = 'Counter-Strike 2 (Source 2, VAC / check FACEIT AC)'
    '1172470' = 'Apex Legends (Source 1 Mod, EAC)'
    '578080'  = 'PUBG: BATTLEGROUNDS (UE4, BattlEye/Zakynthos)'
    '1422450' = 'Deadlock (Source 2, VAC)'
    '2073850' = 'THE FINALS (UE5, EAC)'
    '2767030' = 'Marvel Rivals (UE5)'
    '2357570' = 'Overwatch 2 (Steam)'
    '359550'  = 'Rainbow Six Siege (BattlEye)'
    '1938090' = 'Call of Duty / Warzone (Steam, RICOCHET)'
}
$vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
if (Test-Path $vdf) {
    $vdfText = Get-Content $vdf -Raw
    foreach ($appid in $steamMap.Keys) {
        if ($vdfText -match "`"$appid`"\s+`"\d+`"") { $foundGames.Add($steamMap[$appid]) }
    }
}
# Riot Vanguard / Valorant / FACEIT AC
if ((Test-Path 'C:\Riot Games\VALORANT') -or (Get-Service -Name 'vgc' -ErrorAction SilentlyContinue)) {
    $foundGames.Add('VALORANT / Riot Vanguard (WARNING: Do NOT disable TPM/SecureBoot; Vanguard often requires VBS/HVCI/IOMMU ON!)')
}
if (Test-Path 'C:\Riot Games\League of Legends') { $foundGames.Add('League of Legends (Riot Vanguard)') }
if ((Get-Service -Name 'FACEIT*' -ErrorAction SilentlyContinue) -or (Test-Path 'C:\Program Files\FACEIT AC')) {
    $foundGames.Add('FACEIT Anti-Cheat (WARNING: Keep TPM 2.0, Secure Boot & VBS/HVCI compliant with FACEIT requirements!)')
}
if (Test-Path 'C:\Program Files\Epic Games\Fortnite') { $foundGames.Add('Fortnite (UE5, EAC/BattlEye)') }

if ($foundGames.Count -gt 0) {
    Write-Output "Detected Esports Games / Anti-Cheats:"
    $foundGames | ForEach-Object { Write-Output "  * $_" }
} else {
    Write-Output "Detected Esports Games: None auto-detected in default paths (ask user target game)."
}

Write-Output "`n==================== 7. RECENT THERMAL / WHEA / POWER / WI-FI EVENTS (14 DAYS) ===================="
$since = (Get-Date).AddDays(-14)
$whea  = @(Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WHEA-Logger'; StartTime=$since})
$kp41  = @(Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Power'; Id=41; StartTime=$since})
$fwLim = @(Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Processor-Power'; Id=37; StartTime=$since})
$wlan  = @(Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WLAN-AutoConfig'; Id=4003,8002,8003; StartTime=$since})
Write-Output "Events (last 14d): WHEA_Errors=$($whea.Count) | UnexpectedShutdown_KP41=$($kp41.Count) | FirmwareCPUThrottle_ID37=$($fwLim.Count) | WiFi_Drops=$($wlan.Count)"
if ($whea.Count -gt 0) {
    Write-Output "  [WARN] WHEA hardware errors present -> check CPU/GPU undervolt (Curve Optimizer / VF) or PCIe ASPM!"
}
if ($fwLim.Count -gt 0) {
    Write-Output "  [WARN] Kernel-Processor-Power ID 37 present -> EC/firmware capped CPU frequency (check AC adapter wattage, USB-C PD vs barrel plug, or VRM overheating)!"
}
