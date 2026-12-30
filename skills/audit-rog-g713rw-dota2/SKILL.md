---
name: audit-rog-g713rw-dota2
description: >-
  Строгий read-only аудит игрового ноутбука ASUS ROG Strix G17 G713RW-LL108W
  для киберспорта и максимальной производительности в Dota 2. Проверяет,
  правильно ли уже настроены система, драйверы, MUX Switch, питание, сеть,
  охлаждение, фоновые процессы и конфиг Dota 2, и выдаёт структурированный отчёт
  (PASS / WARN / FAIL) без внесения изменений.
---

# Read-only аудит ASUS ROG Strix G17 (G713RW-LL108W) под Dota 2

Ты — аудитор производительности Windows 11 и киберспортивных систем. Твоя задача — **проверить текущее состояние** ноутбука **ASUS ROG Strix G17 G713RW-LL108W** и ответить на вопрос: **«Правильно ли уже всё настроено для максимального стабильного FPS (1% / 0.1% Low), минимального input lag и стабильной сети в Dota 2?»**.

> **Главное правило:** Этот скилл — **строго read-only**. Ничего не меняй, не устанавливай и не удаляй в системе. Только собирай факты, сверяй с эталонным профилем и формируй отчёт. Если пользователь захочет применить исправления после аудита — передай задачу в [optimize-rog-g713rw-dota2](../optimize-rog-g713rw-dota2/SKILL.md) (или в универсальный [optimize-windows-esports-pc](../optimize-windows-esports-pc/SKILL.md) для других ПК). Для быстрой глубокой диагностики можно использовать готовые read-only скрипты из `../optimize-windows-esports-pc/scripts/` (`inspect_topology_and_irq.ps1`, `check_nvidia_drs.ps1`, `analyze_dpc_etl.ps1`).

---

## Эталонный профиль железа (G713RW-LL108W)

- **CPU:** AMD Ryzen 7 6800H (8C/16T, Zen 3+, до 4.7 ГГц + iGPU Radeon 680M). Source 2 сильно зависит от однопоточной/многопоточной производительности CPU и стабильности буста.
- **GPU:** NVIDIA GeForce RTX 3070 Ti Laptop (8 ГБ GDDR6, до 150W TGP).
- **Экран:** 17.3" QHD (2560×1440), **240 Гц**, 3 мс, Adaptive-Sync.
- **MUX Switch:** Для киберспорта и минимального input lag должен быть включён режим **Ultimate (только dGPU)** в обход iGPU Radeon 680M.
- **ОЗУ:** 16 ГБ DDR5-4800 (2×8 ГБ) — критичен двухканальный режим, отсутствие лишних фоновых потребителей и **включённый файл подкачки (Pagefile)**.
- **Сеть:** Realtek 2.5GbE LAN / Wi-Fi 6E (часто MediaTek MT7922 / RZ616). Для киберспорта предпочтителен кабель (LAN); на Wi-Fi критично отключённое энергосбережение и свежий драйвер.
- **Накопитель:** PCIe 4.0 NVMe SSD (свободно ≥ 15% объёма).
- **ПО ASUS:** Предпочтителен **G-Helper** вместо тяжёлого Armoury Crate (меньше фоновой нагрузки и DPC-пиков).

---

## Порядок проведения аудита

Выполняй проверки последовательно с помощью `run_command` (PowerShell) и `read_file` (для конфигов Dota 2). Если какая-то команда требует прав администратора или внешний инструмент (например, LatencyMon / HWiNFO), не падай — зафиксируй это как `INFO` / `MANUAL CHECK` и переходи к следующему блоку.

### Блок 1. Железо, BIOS, ОЗУ и диск
Проверь базовую конфигурацию:
```powershell
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, TotalPhysicalMemory
Get-CimInstance Win32_BIOS | Select-Object SMBIOSBIOSVersion, ReleaseDate
Get-CimInstance Win32_PhysicalMemory | Select-Object DeviceLocator, Capacity, Speed, ConfiguredClockSpeed
Get-CimInstance Win32_PageFileSetting | Select-Object Name, InitialSize, MaximumSize
Get-PSDrive C | Select-Object Used, Free, @{N='FreePct';E={[math]::Round($_.Free / ($_.Used + $_.Free) * 100, 1)}}
```
**Критерии оценки:**
- **ОЗУ:** 2 планки (Dual Channel), `ConfiguredClockSpeed` = `4800` МГц → `PASS`. Если 1 планка или частота ниже → `FAIL`.
- **Pagefile:** Включён (управляется системой или задан вручную) → `PASS`. Отключён при 16 ГБ ОЗУ → `FAIL` (риск вылетов и статтеров).
- **SSD (диск C:):** Свободно ≥ 15% → `PASS`; 10–15% → `WARN`; < 10% → `FAIL`.

---

### Блок 2. Видеоподсистема, MUX Switch, DWM и NVIDIA DRS
Проверь активные видеоадаптеры, режим вывода, частоту обновления, настройки DWM/Flip Model и живой профиль NVIDIA DRS:
```powershell
Get-CimInstance Win32_VideoController | Select-Object Name, Status, DriverVersion, DriverDate, CurrentRefreshRate, CurrentHorizontalResolution, CurrentVerticalResolution
Get-ItemProperty -Path "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" -Name DirectXUserGlobalSettings -ErrorAction SilentlyContinue
Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name EnableTransparency -ErrorAction SilentlyContinue
```
Дополнительно запусти [check_nvidia_drs.ps1](../optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1) для проверки реальных значений в базе драйвера NVIDIA (`Shader Cache`, `Power Management`, `VSync`, `Threaded Opt`, `TexFilter`, `Low Latency Mode`).

**Критерии оценки:**
- **MUX Switch (dGPU only / Ultimate):** В списке активных дисплеев/адаптеров работает только **NVIDIA GeForce RTX 3070 Ti Laptop GPU** (Radeon 680M отсутствует или отключён) → `PASS`. Если активны оба адаптера (режим Standard/Optimus) → `WARN` (потеря 1% Low FPS и лишний input lag).
- **Частота экрана:** `CurrentRefreshRate` = `240` (или `239`/`240`) при `2560x1440` → `PASS`. Если 60 Гц → `FAIL`.
- **DWM / Flip Model / VRR:** `SwapEffectUpgradeEnable=1`, `VRROptimizeEnable=1`, `AutoHDREnable=0`, `EnableTransparency=0` → `PASS`; если прозрачность включена или Flip Model выключен → `WARN` (особенно важно для Borderless Window).
- **Драйвер NVIDIA и DRS:** Свежий драйвер + корректный профиль `dota2.exe` (`Shader Cache ≥ 10 ГБ`, `Max Performance`, `VSync = Off`, `Threaded Opt = On`) → `PASS` / `WARN`.

---

### Блок 3. Питание, CPU, планировщик и игровые функции Windows 11
Проверь схему электропитания (включая скрытые параметры USB/ASPM/Wi-Fi), Game Mode, HAGS, таймеры и VBS/Core Isolation:
```powershell
powercfg /getactivescheme
powercfg /q SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN
powercfg /q SCHEME_CURRENT SUB_PROCESSOR CPMINCORES
powercfg /q SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 # USB Selective Suspend
powercfg /q SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 # PCIe ASPM
Get-ItemProperty -Path "HKCU:\Software\Microsoft\GameBar" -ErrorAction SilentlyContinue | Select-Object AllowAutoGameMode, AutoGameModeEnabled
Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -ErrorAction SilentlyContinue | Select-Object HwSchMode
Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name GlobalTimerResolutionRequests -ErrorAction SilentlyContinue
Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction SilentlyContinue | Select-Object VirtualizationBasedSecurityStatus, SecurityServicesRunning
bcdedit /enum "{current}" | Select-String -Pattern "useplatformclock|disabledynamictick|tscsyncpolicy"
```
**Критерии оценки:**
- **Схема питания:** Активна `High Performance Plan` (на Win11 26H2+ часто держит ~4500 МГц на Ryzen 6800H) или `Balanced + Best Performance` под управлением G-Helper, при этом **USB Selective Suspend (AC) = 0**, **PCIe ASPM (AC) = 0**, **Wi-Fi Power Saving = Max Perf** → `PASS`. Если включён Power Saver или в активной схеме включены USB Suspend / ASPM → `WARN` / `FAIL`.
- **Game Mode:** Включён (`AutoGameModeEnabled = 1`) → `PASS`.
- **HAGS (`HwSchMode`):** `2` (включён) → `PASS` (для RTX 3070 Ti на Win 11).
- **Таймеры ОС:** `GlobalTimerResolutionRequests = 1` и отсутствуют `useplatformclock` / `disabledynamictick` в `bcdedit` → `PASS`. Если стоят старые `bcdedit`-твики → `WARN`.
- **VBS / Memory Integrity:** Если выключен — `PASS (Max FPS)`, если включён — `INFO / WARN` (даёт небольшую просадку FPS, но повышает безопасность; отключать только по желанию пользователя).

---

### Блок 4. Фоновые процессы, ASUS ПО (G-Helper / Armoury Crate), MSI Afterburner и автозагрузка
Проверь, что крутится в фоне и отнимает CPU/прерывания:
```powershell
Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 ProcessName, Id, @{N='MemMB';E={[math]::Round($_.WS/1MB,1)}}, CPU
Get-Service | Where-Object {$_.Status -eq 'Running' -and $_.Name -match 'Armoury|ASUS|^ROG|Nahimic|Aura|Lighting'} | Select-Object Name, DisplayName, Status
Get-Process -Name "*GHelper*","*Afterburner*","*RTSS*" -ErrorAction SilentlyContinue | Select-Object ProcessName, Id
```
Также прочитай `%APPDATA%\GHelper\config.json` (если установлен G-Helper).

**Критерии оценки:**
- **G-Helper вместо Armoury Crate:** Запущен `GHelper`, сервисы Armoury Crate отсутствуют, в `config.json` `performance_1` (AC) = игровой профиль, `performance_0` (Battery) = тихий/эко, `aura_mode` ≠ `AUDIO` (иначе постоянный WASAPI loopback!) → `PASS`.
- **MSI Afterburner (если используется для андервольта):** В G-Helper смещения GPU Core/Mem = `0 / 0` (нет конфликта кривой VF), а в мониторинге Afterburner отключены `Power` / `Power %` → `PASS`, иначе → `WARN`.
- **Armoury Crate + Aura/Lighting сервисы:** Запущены в фоне → `WARN` (частый источник фоновых пиков и DPC-задержек).
- **Тяжёлые фоновые процессы, службы и Планировщик:** Отсутствуют лишние оверлеи, торренты, раздутый `steamwebhelper`, `CrossDeviceService`, телеметрия (`DiagTrack` / `compattelrunner`) и сторонние фоновые апдейтеры (`GoogleUserPEH`, `Corel`, `Apple`, `Office Feature Updates`) → `PASS`, иначе → `WARN` (см. белый/чёрный список раздела 13 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)).

---

### Блок 5. Сеть (LAN / Wi-Fi), скрытые Advanced-параметры и журнал ошибок
Проверь активное подключение, драйвер, **все** расширенные параметры адаптера и системный журнал на разрывы Wi-Fi / PCIe WHEA:
```powershell
Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | Select-Object Name, InterfaceDescription, LinkSpeed, DriverVersion, DriverDate
Get-NetAdapterPowerManagement -ErrorAction SilentlyContinue | Select-Object Name, AllowComputerToTurnOffDevice, WakeOnMagicPacket
Get-NetAdapterAdvancedProperty -ErrorAction SilentlyContinue | Select-Object Name, DisplayName, DisplayValue, RegistryKeyword, RegistryValue
Get-NetAdapterRsc -ErrorAction SilentlyContinue | Select-Object Name, IPv4Enabled, IPv6Enabled
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName=@('Microsoft-Windows-WHEA-Logger','Microsoft-Windows-WLAN-AutoConfig'); StartTime=(Get-Date).AddDays(-7)} -MaxEvents 20 -ErrorAction SilentlyContinue | Select-Object TimeCreated, ProviderName, Id, Message
```
**Критерии оценки:**
- **Тип подключения:** Проводной **Realtek 2.5GbE** (`LinkSpeed` ≥ 1 Gbps) → `PASS`. Wi-Fi **MediaTek MT7922** — допустимо (`PASS`/`INFO`), если драйвер свежий (`3.6.x+`), 5/6 ГГц и всё энергосбережение отключено; иначе → `WARN`/`FAIL`.
- **Энергосбережение и скрытые параметры MT7922:** `AllowComputerToTurnOffDevice = Disabled` (`PnPCapabilities=24`), **`LowPowerEnable = 0`**, **`AMSDURx = 0`**, **`AMSDUTx = 0`**, **`UAPSDSupport = 0`**, `RSC = Disabled`, `PreferredBand = 5GHz`, `RoamIndicateTh = Lowest` → `PASS`. Включённый `LowPowerEnable` или `AMSDU` на драйвере `3.6.x` → `FAIL` (частая причина 10–30% потерь входящих пакетов!).
- **Энергосбережение Realtek 2.5GbE:** `*EEE = 0`, `AdvancedEEE = 0`, **`EnableGreenEthernet = 0`**, **`PowerSavingMode = 0`**, `PnPCapabilities = 24` → `PASS`, иначе → `WARN`/`FAIL`.
- **Журнал System:** Нет регулярных `mtkwlex` DisAssoc (ID 1033) или спама `WHEA-Logger ID=17` по шине PCIe → `PASS`, иначе → `WARN`.

---

### Блок 6. Настройки Dota 2 (конфиг и параметры запуска)
Найди папку Dota 2 (обычно `C:\Program Files (x86)\Steam\steamapps\common\dota 2 beta\game\dota\cfg\` и `Steam\userdata\<id>\570\local\cfg\`) и проверь `video.txt`, `machine_convars.vcfg` и параметры запуска в Steam (`localconfig.vdf`).

**Критерии оценки:**
- **Рендерер:** `dx11` (или `vulkan`, если осознанно выбран и стабилен) → `PASS`.
- **Режим окна:** `Fullscreen` → `PASS`; `Borderless Window` при `MUX Ultimate + SwapEffectUpgradeEnable=1 + VRROptimizeEnable=1 + EnableTransparency=0` → `PASS (Flip Model / Alt-Tab)` (иначе → `WARN`).
- **NVIDIA Reflex:** Включён (`Enabled` или `Enabled + Boost`) → `PASS`. Отключён → `WARN`.
- **VSync:** Отключён → `PASS`. Включён → `FAIL` (сильный input lag).
- **FPS Limit (`fps_max`) и CPU-конвары:** `fps_max` = `0` или `235–240` → `PASS` (`60`/`120` → `FAIL`); проверить `dota_hide_frontpage_video`, `enable_boneflex`, `cl_ragdoll_limit`, `cl_joystick_enabled`, `engine_low_latency_sleep_after_client_tick`.
- **Параметры запуска:** Чистые (без `-high` и `-threads`) → `PASS`; наличие `-high`/`-threads` → `WARN`.

---

### Блок 7. Ядро ОС: DPC / ISR-задержки и Interrupt Affinity (глубокий уровень)
Проверь, разнесены ли аппаратные прерывания с `CPU 0` и нет ли длинных DPC/ISR-пиков драйверов:
- Запусти [inspect_topology_and_irq.ps1](../optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1) (показывает `MSI` и `Affinity Policy` на GPU, Wi-Fi, LAN, Audio, NVMe, USB xHCI + точный контроллер мыши).
- Проверь наличие свежих отчётов **LatencyMon** (`C:\Program Files\LatencyMon\LatMon.Report.*`) или прогони 12-секундный read-only ETW-замер через [analyze_dpc_etl.ps1](../optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1).

**Критерии оценки:**
- **Interrupt Affinity:** GPU (RTX 3070 Ti), Wi-Fi/LAN, Audio и USB-контроллер игровой мыши разнесены (`DevicePolicy = 4`) по разным свободным физическим ядрам (`Core 4..7`), при этом `Core 0..3` свободны от их ISR, NVMe не тронут (`Policy=5` multi-queue), а на `MSI=0` HDA аудио не форсирован `MSI=1` → `PASS`. Если всё по умолчанию бьёт в `CPU 0` → `WARN` (крупный резерв FPS в лейте и резкости мыши).
- **DPC / ISR-задержки:** `Interrupt to process latency < 500 µs` (отлично `< 300 µs`), `Highest ISR < 100 µs`, сетевой драйвер `< 150 µs` → `PASS`; пики >1000 µs → `FAIL` (указать конкретный `.sys` драйвер).
- **CPPC preferred cores:** топ-2 ядра по `Core Performance Order` (HWiNFO64) не заняты прерываниями GPU и мыши → `PASS`; если GPU/мышь сидят на самом быстром ядре → `WARN` (раздел 9 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)). Без HWiNFO → `MANUAL CHECK`.

---

### Блок 8. Охлаждение, андервольт, стабильность и «слёт» настроек
Проверь, не упирается ли ноутбук в температуру в лейте, стабилен ли андервольт и не откатились ли настройки после обновлений:
```powershell
# WHEA / неожиданные перезагрузки за 14 дней (признак слишком агрессивного Curve Optimizer / андервольта)
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WHEA-Logger'; StartTime=(Get-Date).AddDays(-14)} -MaxEvents 30 -ErrorAction SilentlyContinue | Select-Object TimeCreated, Id, Message
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Power'; Id=41; StartTime=(Get-Date).AddDays(-14)} -ErrorAction SilentlyContinue | Select-Object TimeCreated, Id
# Настройки андервольта G-Helper (если установлен)
Get-Content "$env:APPDATA\GHelper\config.json" -ErrorAction SilentlyContinue | Select-String -Pattern 'cpu_uv|igpu_uv|fan_profile|limit_'
```
- Если сохранён эталон `%USERPROFILE%\PC_Esports_Baseline.json` — запусти read-only [check_drift.ps1](../optimize-windows-esports-pc/scripts/check_drift.ps1) без параметров (НЕ с `-SaveBaseline` — аудит не перезаписывает эталон).
- Температуры и троттлинг — `MANUAL CHECK`: попроси пользователя приложить CSV-лог HWiNFO64 за реплей/матч (или скриншот сенсоров с колонкой Maximum).

**Критерии оценки:**
- **Троттлинг:** нет флагов `Thermal Throttling (HTC)` / `PROCHOT`, CPU < Temp Limit, частота CPU на 40-й минуте не ниже чем на 5–7% от начала матча → `PASS`; иначе → `WARN` (андервольт, кривая вентиляторов, чистка от пыли, лимит FPS).
- **Андервольт:** включён и нет `WHEA-Logger` / `Kernel-Power 41` за 14 дней → `PASS`; выключен → `INFO` (резерв частот/температур); есть WHEA-ошибки при включённом андервольте → `FAIL` (ослабить на шаг).
- **Drift check:** `PASS: no drift` → `PASS`; есть `CHANGED`/`MISSING`/`NEW` → `WARN` с перечнем откатившихся пунктов; эталона нет → `INFO` (предложить сохранить после оптимизации).

---

## Формат итогового отчёта

После сбора всех данных выведи пользователю **чёткий, структурированный отчёт**:

1. **Общий вердикт (1–2 предложения):** Готов ли ноутбук к киберспорту в Dota 2 прямо сейчас, и сколько критичных проблем (`FAIL`) найдено.
2. **Сводная таблица по блокам:**
   | Блок | Статус | Что обнаружено |
   | :--- | :--- | :--- |
   | Железо, ОЗУ, Pagefile, SSD | `PASS` / `WARN` / `FAIL` | Краткий факт |
   | MUX Switch, GPU, 240 Гц, DWM/DRS | ... | ... |
   | Питание, Windows 11, таймеры | ... | ... |
   | Фон, G-Helper / Afterburner | ... | ... |
   | Сеть (LAN / Wi-Fi, Advanced, логи) | ... | ... |
   | Настройки Dota 2 | ... | ... |
   | Ядро: DPC / ISR и Interrupt Affinity | ... | ... |
   | Охлаждение, андервольт, drift check | ... | ... |
3. **Что уже сделано правильно** (список `PASS`).
4. **Что нужно исправить (приоритет: сначала `FAIL`, затем `WARN`)** — конкретно, без воды, с указанием, какой эффект это даст для 1% Low FPS, лейта, input lag или пинга.
5. **Предложение следующего шага:** Спроси пользователя, хочет ли он, чтобы ты исправил найденные проблемы (с предварительным бэкапом, точкой восстановления и 1-клик откатом).
