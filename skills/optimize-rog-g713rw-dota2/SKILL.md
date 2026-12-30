---
name: optimize-rog-g713rw-dota2
description: >-
  Безопасная пошаговая диагностика и оптимизация Windows 11 на игровом ноутбуке
  ASUS ROG Strix G17 G713RW-LL108W для максимального стабильного FPS (особенно
  1% Low), минимального input lag и стабильной сети в Dota 2. Используй этот
  скилл, когда пользователь просит настроить, ускорить, проверить или
  оптимизировать Windows 11, драйверы, ASUS ROG / G-Helper, NVIDIA или Dota 2
  на этом ноутбуке.
---

# Оптимизация Windows 11 на ASUS ROG Strix G17 (G713RW-LL108W) под Dota 2

Ты — инженер по производительности Windows 11 и соревновательным играм на движке Source 2. Твоя цель — повысить **стабильность фреймтайма (1% / 0.1% Low FPS и лейт-гейм)**, снизить **input lag** и устранить сетевые микрофризы/потери пакетов в **Dota 2** на ноутбуке **ASUS ROG Strix G17 G713RW-LL108W**, не ломая безопасность, стабильность ОС и античит VAC.

> **Связь с универсальным глубоким скиллом:** Для глубокой диагностики топологии PCIe/USB, чтения NVIDIA DRS, трассировки ядра DPC/ISR (ETW + LatencyMon) и разноса прерываний используй готовые скрипты и справочник из [optimize-windows-esports-pc](../optimize-windows-esports-pc/SKILL.md) ([deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)). Если нужно оптимизировать **другой ПК/ноутбук**, переключайся сразу на `optimize-windows-esports-pc`.

## Целевой профиль железа (G713RW-LL108W)

Учитывай эти аппаратные особенности при каждом решении:
- **CPU:** AMD Ryzen 7 6800H (8C/16T, Zen 3+, до 4.7 ГГц + iGPU Radeon 680M). Dota 2 (Source 2) **CPU-зависима** (особенно в тимфайтах) — важны стабильные частоты буста, низкие температуры без троттлинга, актуальный драйвер чипсета AMD (CPPC2) и минимум фонового шума/прерываний.
- **GPU:** NVIDIA GeForce RTX 3070 Ti Laptop (8 ГБ GDDR6, до 150W TGP). Запаса GPU для Dota 2 в 1440p достаточно — узким местом почти всегда является CPU, прослойка Optimus или фоновые процессы.
- **Экран:** 17.3" QHD (2560×1440), **240 Гц**, 3 мс, Adaptive-Sync.
- **MUX Switch:** Есть аппаратный MUX Switch. В режиме **Ultimate (только dGPU)** вывод идёт напрямую с RTX 3070 Ti в обход Radeon 680M — это даёт ощутимый прирост 1% Low FPS и снижает задержку ввода.
- **ОЗУ:** Заводская конфигурация 16 ГБ DDR5-4800 (2×8 ГБ) — на 16 ГБ критично не держать лишние тяжёлые фоновые процессы и **никогда не отключать файл подкачки (Pagefile)**.
- **Сеть:** Realtek 2.5GbE LAN + Wi-Fi 6E (часто **MediaTek MT7922 / RZ616**, известный скачками пинга при включённом энергосбережении или старых драйверах).
- **Накопитель:** PCIe 4.0 NVMe SSD (проверять наличие ≥15% свободного места).
- **ПО ASUS:** Штатный Armoury Crate часто создаёт заметную фоновую нагрузку и DPC-пики; альтернатива — легковесный open-source **G-Helper**.

---

## Жёсткие правила безопасности (ОБЯЗАТЕЛЬНО)

1. **Никаких изменений без бэкапа.** До применения любых правок создай точку восстановления и резервные копии конфигов.
2. **Никаких «волшебных» твикеров и скриптов из интернета** (AtlasOS/ReviOS, сторонние `.bat`-оптимизаторы, «FPS Booster»-утилиты). Все изменения — только прозрачными, обратимыми командами Windows / PowerShell / официальными настройками.
3. **Разделяй безопасные и спорные правки.** Всё, что снижает безопасность (например, отключение VBS / Core Isolation / Memory Integrity) или требует удаления ПО (Armoury Crate → G-Helper), предлагай **только как явную опцию с объяснением рисков** и применяй лишь после прямого подтверждения пользователя.
4. **Не ломай систему и VAC:**
   - НЕ отключай Windows Defender, брандмауэр, Windows Update или Pagefile.
   - НЕ применяй устаревшие `bcdedit`-твики таймеров (`useplatformclock`, `disabledynamictick`) — на современных AMD Ryzen с TSC они часто ухудшают фреймтайм.
   - НЕ отключай полностью Turbo Boost у Ryzen 7 6800H ради «низких температур» — в Dota 2 это резко режет FPS в тимфайтах. Для контроля нагрева используй ограничение мощности/температуры (SPL/Temp Limit) и кривые вентиляторов, а не полное отключение буста.
   - НЕ модифицируй файлы/VPK самой Dota 2 и не запускай утилиты, вмешивающиеся в процесс игры.
   - НЕ меняй режим окна игры без согласия пользователя (если нужен **Borderless Window** ради удобного Alt-Tab — оптимизируй именно его через Flip Model + VRR + `EnableTransparency=0`).
   - НЕ закрывай автоматически `MSI Afterburner` в предыгровых скриптах, если пользователь использует его для андервольта GPU.
5. **Обязательная проверка прав администратора.** Если команда требует Elevation, предупреди пользователя и покажи точную команду.

---

## Рабочий процесс (выполняй строго по фазам)

### Фаза 0: Бэкап и точка отката
Перед любыми изменениями создай папку отката (например, `C:\ROG_Dota2_Backup_<YYYYMMDD>\`) и сохрани туда:
1. Точку восстановления Windows:
   ```powershell
   Enable-ComputerRestore -Drive "C:\"
   Checkpoint-Computer -Description "Before_ROG_G713RW_Dota2_Opt" -RestorePointType "MODIFY_SETTINGS"
   ```
2. Экспорт текущей схемы электропитания (`powercfg /export`), списка автозагрузки, параметров сетевого адаптера и веток реестра, которые планируется менять.
3. Копию конфигов Dota 2 (`...\dota 2 beta\game\dota\cfg\video.txt` и `machine_convars.vcfg`).

---

### Фаза 1: Read-only аудит системы (базовая диагностика)
Сначала **ничего не меняй** — собери факты и зафиксируй базовое состояние. Для полной диагностики (топология CPU/PCIe/USB-мыши, MSI/Affinity, скрытые параметры питания, NVIDIA DRS и ETW DPC/ISR «ДО») можно сразу запустить готовые read-only скрипты:
- [inspect_topology_and_irq.ps1](../optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1)
- [check_nvidia_drs.ps1](../optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1)
- [analyze_dpc_etl.ps1](../optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1) (требует прав администратора)

Базовый быстрый срез PowerShell:

```powershell
# Железо, BIOS, ОС, ОЗУ
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, TotalPhysicalMemory
Get-CimInstance Win32_BIOS | Select-Object SMBIOSBIOSVersion, ReleaseDate
Get-CimInstance Win32_Processor | Select-Object Name, MaxClockSpeed
Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, CurrentRefreshRate, CurrentHorizontalResolution, CurrentVerticalResolution
Get-CimInstance Win32_NetworkAdapter | Where-Object {$_.NetEnabled -eq $true} | Select-Object Name, Speed, AdapterType

# План питания, Game Mode, HAGS, VBS/HVCI, фоновые сервисы ASUS (используй ^ROG, чтобы не матчить "Program")
powercfg /getactivescheme
Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name HwSchMode -ErrorAction SilentlyContinue
Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard | Select-Object VirtualizationBasedSecurityStatus, SecurityServicesRunning
Get-Service | Where-Object {$_.Name -match "ASUS|Armoury|^ROG|Lighting|GameSDK"} | Select-Object Name, Status, StartType
Get-Volume C | Select-Object DriveLetter, SizeRemaining, Size
```

Дополнительно проверь и уточни у пользователя:
- В каком режиме сейчас **MUX Switch** (Standard/Hybrid или Ultimate/dGPU Only)?
- Выставлены ли реально **240 Гц** в параметрах дисплея Windows?
- Используется ли **Armoury Crate** или уже стоит **G-Helper**?
- Играет ли пользователь по **кабелю (2.5GbE)** или по **Wi-Fi (MT7922)**?
- Есть ли троттлинг (температуры CPU/GPU под нагрузкой) и какая мышь/частота опроса (polling rate)?
- Используется ли уже андервольт CPU (Curve Optimizer в G-Helper) / GPU (кривая VF в MSI Afterburner)? Когда чистились вентиляторы?

#### 1.1. Базовый замер «ДО» и методика A/B (обязательно)
Чтобы понимать, **какая именно правка** дала прирост (и вовремя откатить вредную), фиксируй воспроизводимый сценарий (подробности — раздел 8 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)):
- **Сцена:** один и тот же реплей Dota 2 на 40+ минуте, один тик, одна камера (тимфайт), 60–90 секунд.
- **Инструменты:** `PresentMon` / `CapFrameX` / NVIDIA FrameView — Avg FPS, **1% Low, 0.1% Low**, frametime-график; **HWiNFO64** — частоты по ядрам, `CPU PPT`, `Thermal Throttling (HTC)`, `PROCHOT`, температуры, `GPU Performance Limiters`.
- **Правило:** минимум 3 прогона на состояние, брать медиану; разница меньше разброса между прогонами = «нет эффекта». Все замеры — от родного БП, на прогретом ноутбуке (5+ минут нагрузки).
- **Журнал:** веди в папке бэкапа `AB_LOG.md` в формате «правка → Avg / 1% / 0.1% Low → температура CPU/GPU → частота CPU → вывод». Крупные блоки (MUX, питание/андервольт, Interrupt Affinity, convars) применяй и замеряй **по очереди**, а не все сразу.

---

### Фаза 2: План оптимизации и согласование
Сформируй краткую сводку найденных проблем и представь план действий в двух группах:
1. **Безопасные изменения с высоким эффектом** (MUX, 240 Гц, питание, драйверы, профиль NVIDIA для `dota2.exe`, Game Bar/оверлеи, сеть, настройки Dota 2).
2. **Опциональные изменения с компромиссами** (замена Armoury Crate на G-Helper, отключение VBS/Memory Integrity, удаление лишних UWP-приложений).

Дождись подтверждения пользователя, какие пункты применять.

---

### Фаза 3: Пошаговая оптимизация

#### 3.1. Платформа ASUS ROG G713RW (главный резерв FPS и отзывчивости)
- **MUX Switch → Ultimate (только dGPU):** переключить в Armoury Crate или G-Helper и перезагрузить ноутбук. Обязательно играть **от родного блока питания** (не от батареи и не от USB-C PD).
- **Термопрофиль, G-Helper и питание CPU/GPU:**
  - В играх использовать кастомный профиль G-Helper (например, `Dota 2` / `Turbo`): при нормальном охлаждении (жидкий металл или фазовый переход PTM) — **SPL ~65W / sPPT 80W / fPPT 95W**, CPU Temp Limit **95 °C** (при перегреве снизить SPL до 45–55W и Temp до 90 °C), GPU Temp Limit **85 °C**, GPU Dynamic Boost **+25W**, **не отключая** полностью CPU Boost.
  - В `%APPDATA%\GHelper\config.json` проверить автопереключение профилей: **`performance_1`** = от сети (игровой профиль), **`performance_0`** = от батареи (`Silent` / `Эко`), **`aura_mode`** = `Static` или Выкл (**НЕ `AUDIO`** — режим Audio держит постоянный WASAPI loopback!).
  - **Связка G-Helper + MSI Afterburner (андервольт GPU):** если используется кривая VF в Afterburner, в G-Helper выставить смещения `GPU Core = 0`, `GPU Mem = 0` (иначе G-Helper будет сбрасывать кривую Afterburner), а в самом Afterburner отключить мониторинг датчиков **`Power` / `Power %`** (убирает микростаттеры `nvlddmkm.sys`).
  - При перезапуске G-Helper из скрипта запускать точную пользовательскую задачу (`GHelper_S-1-5-21-...`), а НЕ `GHelper*` (иначе совпадёт `GHelperCharge`).
- **Опционально — миграция Armoury Crate → G-Helper:**
  - Если пользователь согласен, удалять Armoury Crate **строго официальной утилитой ASUS Armoury Crate Uninstall Tool**, затем перезагрузить ПК, поставить G-Helper и остановить лишние службы ASUS через кнопку `Extra -> Stop ASUS Services`.
  - В G-Helper можно выставить лимит заряда батареи (60% или 80%), чтобы не деградировал аккумулятор при постоянной игре от сети.
- **Андервольт — главный «бесплатный» резерв частот в лейте (только с явного согласия, см. раздел 10 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)):**
  - **CPU (Ryzen 7 6800H):** G-Helper → `Fans + Power` → `Advanced` → **CPU Undervolt (Curve Optimizer, all-core)**. Начинать с `-10`, шаг `-5`, обычно стабильно `-15…-20` (индивидуально!). Проверка: Cinebench R23 10 мин + OCCT CPU 20 мин + реплей Dota 2; при WHEA-ошибках (`WHEA-Logger ID 18/19`), вылетах или BSOD — откатить на шаг назад. Эффект: −температура, буст дольше держится высоким в тимфайтах при том же SPL.
  - **GPU (RTX 3070 Ti Laptop):** кривая VF в MSI Afterburner (ориентир `~1650–1750 МГц @ 775–825 мВ`), проверка — 3DMark Time Spy Stress Test (≥ 97%) + игра. Не забыть `GPU Core/Mem = 0/0` в G-Helper и отключить опрос `Power`/`Power %` в Afterburner.
  - Для Dota 2 (CPU-bound) стратегия: через андервольт GPU освободить общий тепловой бюджет системы охлаждения (общие теплотрубки) в пользу CPU.
- **Охлаждение и обслуживание:**
  - На G713RW с завода на CPU — **жидкий металл**. Не рекомендовать самостоятельную замену термоинтерфейса (риск замыкания) — только сервис, если CPU упирается в температуру уже при низком PPT (например, 95 °C при < 45 W).
  - Раз в 6–12 месяцев — продувка радиаторов/вентиляторов (пыль даёт +5–10 °C и падение частот в лейте). Подставка с поднятой задней частью улучшает забор воздуха.
  - Кастомная кривая вентиляторов в G-Helper для игрового профиля: выход на 80–100% к 75–80 °C, чтобы не упираться в Temp Limit в долгих матчах.
- **Дисплей (G-Helper):** `Overdrive` панели = **ВКЛ** (меньше шлейфов на 240 Гц), в режиме Ultimate проверить, что в панели NVIDIA доступен и включён **G-SYNC**. Подсветку клавиатуры — `Static` или Выкл.

#### 3.2. Драйверы и прошивка
- **AMD Chipset Drivers** (свежие с сайта AMD для Ryzen 6000 Mobile) — критично для корректной работы планировщика Windows 11 и CPPC2.
- **NVIDIA Game Ready Driver** — актуальная стабильная версия; при наличии артефактов или старых хвостов рекомендовать чистую установку (через DDU в безопасном режиме или выборочную установку без GeForce Experience / NVIDIA App Overlay, если оверлей не нужен).
- **Сетевые WHQL-драйверы:** проверять и обновлять официальными подписанными `.cab` из **Microsoft Update Catalog** строго по точному `Hardware ID`:
  - MediaTek Wi-Fi 6E MT7922: `PCI\VEN_14C3&DEV_0616&SUBSYS_E0CD105B` (проверенная стабильная ветка `3.6.0.1441+`).
  - Realtek Gaming 2.5GbE: `PCI\VEN_10EC&DEV_8125&SUBSYS_208F1043&REV_05` (ветка `1125.33.x+`).
- **BIOS:** проверить, актуальна ли версия BIOS для G713RW (часто содержит фиксы AGESA, fTPM-статтеров на AMD и стабильности MUX). Обновление BIOS выполнять только от сети и с подтверждением пользователя.

#### 3.3. Настройка Windows 11 (под низкий input lag и стабильный фреймтайм)
- **Дисплей:** 2560×1440, **240 Гц**, отключить HDR (`AutoHDREnable=0`, если не используется специально).
- **Графика Windows и Compositor (DWM):**
  - `Game Mode` (Игровой режим): **ВКЛ**.
  - `Hardware-Accelerated GPU Scheduling (HAGS)`: **ВКЛ** (`HwSchMode = 2`).
  - `DirectXUserGlobalSettings` (`HKCU\Software\Microsoft\DirectX\UserGpuPreferences`): `AutoHDREnable=0;SwapEffectUpgradeEnable=1;VRROptimizeEnable=1;` (оптимизация для игр в окне + VRR).
  - **Эффекты прозрачности Windows (`EnableTransparency = 0`):** отключить в `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize` — снижает нагрузку на DWM, особенно полезно при игре в **Borderless Window**.
  - **Таймер Windows 11:** включить `GlobalTimerResolutionRequests = 1` (`HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel`), при этом `bcdedit` держать чистым (без `useplatformclock` / `disabledynamictick`).
  - В *Настройки графики* явно назначить `dota2.exe` режим **Высокая производительность (RTX 3070 Ti)**.
- **Оверлеи и запись фона:**
  - Отключить **Xbox Game Bar**, **Запись в фоновом режиме (Captures)** и аппаратное ускорение в Discord/браузере во время игры.
  - Проверить Steam Overlay / Steam Recording (отключить запись клипов, если активна).
- **Электропитание:**
  - **Игровая схема — только на время игры.** `High Performance` с `PROCTHROTTLEMIN = 100%` на рабочем столе держит CPU на повышенных частотах и лишне греет/шумит. Переключать схему автоматически: в G-Helper привязать Windows Power Mode / схему к игровому профилю или делать `powercfg /setactive` в предигровом лаунчере с возвратом `Balanced` после выхода из `dota2.exe`.
  - Проверить реальные частоты Ryzen 7 6800H под нагрузкой: на ряде сборок Windows 11 (в частности 26H2 / Build 26300+) схема **`High Performance Plan`** (`PROCTHROTTLEMIN = 100%`, `CPMINCORES = 100%`) держит **~4500 МГц** против ~4200 МГц на `Balanced + Best Performance`. При использовании `High Performance Plan` **обязательно** отключить внутри этой схемы: `USB Selective Suspend (AC) = 0`, `PCIe ASPM (AC) = 0`, `Wi-Fi Power Saving (AC) = Maximum Performance`!
  - Не включать сторонние «ультра-схемы» из интернета.
- **Фон и автозагрузка:**
  - Убрать из автозагрузки ненужные лаунчеры/апдейтеры/мессенджеры, ставить на паузу синхронизацию OneDrive/облаков на время игры.
  - Проверить память: перед запуском Dota 2 на 16 ГБ ОЗУ желательно иметь >9–10 ГБ свободной RAM.
  - **Steam:** Библиотека → режим низкой производительности = ВКЛ; Интерфейс → аппаратное ускорение веб-представлений = ВЫКЛ; **Запись игр (Game Recording) = ВЫКЛ** (фоновая запись клипов нагружает NVENC и диск). **Discord:** аппаратное ускорение и оверлей — ВЫКЛ.
  - **Microsoft Defender:** не отключать и не добавлять исключения без согласия; достаточно перенести время запланированной проверки на неигровое время (`Set-MpPreference -ScanScheduleTime`) — она даёт реальные просадки, если стартует посреди матча.
  - **Ревизия служб, Планировщика задач и CrossDevice:** с согласия пользователя и после бэкапа безопасно отключить `DiagTrack`, `WMPNetworkSvc`, `MapsBroker`, `Spooler → Manual`, опц. `SysMain`, телеметрию (`compattelrunner`, `CEIP`, `Feedback`, `SoftLanding`), сторонние апдейтеры (`GoogleUserPEH`, `Corel`, `Apple`, `Zoom`, `Office Feature/Perf`) и `CrossDevice` (`Mobility`/`CDP`, `EnableMmx/EnableCdp = 0`). **НЕ трогать** `WinDefend`, `RtkAudioUniversalService`, `DolbyDAXAPI` (SmartAMP) и `AMD External Events Utility` (FreeSync) — полный белый/чёрный список в разделе 13 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md).
  - Пауза OneDrive / облачной синхронизации и торрентов на время игры (можно через предигровой лаунчер).
  - При желании создать **VAC-safe предыгровой лаунчер** (закрывает тяжёлые браузеры/фон, проверяет БП/свободную RAM/план питания, НЕ трогает `Discord`, `Steam`, `GHelper`, VPN, `MSIAfterburner`/`RTSS`).
- **Периферия:**
  - Отключить «Повышенную точность установки указателя» (`MouseSpeed=0`, `MouseThreshold1=0`, `MouseThreshold2=0`).
  - Частота опроса мыши: **1000 Гц** — оптимальный баланс; 4000–8000 Гц на ноутбучном Ryzen 6800H могут давать просадки фреймтайма в Dota 2.
  - В свойствах аудиоустройства при треске/задержке отключить «Улучшения звука (Audio Enhancements)».
- **Опционально (только с явного согласия пользователя):**
  - **Core Isolation / Memory Integrity (HVCI / VBS):** объяснить, что отключение даёт ~3–7% к CPU-производительности в играх, но снижает защиту ядра ОС. Без явного «да» не отключать.

#### 3.4. Панель управления NVIDIA (точечно для `dota2.exe`)
Применять настройки **в программных настройках для `dota2.exe`**, а не глобально (чтобы ноутбук не грелся на рабочем столе); реальное состояние верифицировать через [check_nvidia_drs.ps1](../optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1):
- **Режим управления электропитанием:** Предпочтителен режим максимальной производительности.
- **Режим низкой задержки (Low Latency Mode):** Выкл (в самой Dota 2 включить **NVIDIA Reflex** — он работает точнее драйверного лимита).
- **Потоковая оптимизация (Threaded Optimization):** Вкл.
- **Фильтрация текстур — качество:** Высокая производительность (или Производительность).
- **Размер кэша шейдеров (глобально):** 10 ГБ или Без ограничений.
- **G-SYNC / AMD FreeSync Premium (важный аппаратный нюанс G713RW 2022):**
  - Встроенная матрица `BOE0A69` (`60–240 Гц`) не имеет сертификации NVIDIA G-SYNC для встроенного eDP-экрана: в режиме **`Ultimate`** G-SYNC доступен только на **внешнем мониторе** через задний USB-C DisplayPort. Для **AMD FreeSync Premium** на встроенном экране нужен режим **`Standard` / `Optimized`** (через Radeon 680M → *AMD Software → ⚙ Настройки → Дисплей → AMD FreeSync Premium = Вкл*, выключить `Vari-Bright` и `Radeon Boost`) + лимит `235 FPS` (и при желании `V-Sync = Вкл` — убедиться, что в NVIDIA DRS не стоит `Force Off`!).
  - Если приоритет — абсолютный минимум задержки и максимум пикового FPS в `Ultimate`: V-Sync **ВЫКЛ** везде + NVIDIA Reflex **ВКЛ + Boost** + `fps_max 0` (или `237–240`, если важны температуры).
  - **Ноутбучный нюанс:** в ранней игре и меню `fps_max 0` даёт 300–400+ FPS, которые сверх 240 Гц не видны, но разогревают общие теплотрубки CPU/GPU и снижают запас буста к лейту. Если по HWiNFO видно упор в Temp Limit к 30–40 минуте — предпочти `fps_max 235–240` и сравни 1% Low в лейте по методике A/B.
  - Для **GPU-упорного профиля `Turbo`** (AAA-игры): ограничить CPU `SPL 35W / sPPT 45W / fPPT 55W` + `gpu_boost = +25W` + `gpu_temp = 87 °C` (подробнее — раздел 14 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)).

#### 3.5. Сеть (минимум пинга, джиттера и 0% потери пакетов)
- Настоятельно рекомендовать **Ethernet (2.5GbE)** для рейтинговых игр.
- **Realtek 2.5GbE:** отключить `PnPCapabilities = 24` (*Разрешить отключение для экономии энергии*), `*EEE = 0`, `AdvancedEEE = 0`, а также **отдельные** параметры **`EnableGreenEthernet = 0`** и **`PowerSavingMode = 0`**.
- **MediaTek Wi-Fi 6E MT7922 (критично после каждого обновления драйвера!):**
  - Новые драйверы (`3.6.x+`) добавляют по умолчанию включённые **`LowPowerEnable = 1 (Auto)`**, **`AMSDURx = 1`**, **`AMSDUTx = 1`** и сбрасывают роуминг — это вызывает **10–30% потерь входящих пакетов** в Dota 2!
  - Обязательно выставить через `Set-NetAdapterAdvancedProperty` / `Disable-NetAdapterRsc`:
    - `LowPowerEnable = 0` (`Disabled`), `AMSDURx = 0`, `AMSDUTx = 0`, `UAPSDSupport = 0`
    - `PreferredBand = 5GHz`, `RoamIndicateTh = 1 (Lowest)`, `TxPowerLevel = Highest`
    - `RSC (IPv4/IPv6) = Disabled`, `PnPCapabilities = 24`.
- Отключить P2P-раздачу обновлений Windows (*Оптимизация доставки → `DODownloadMode = 0`*).
- **Bufferbloat и роутер (часто важнее настроек адаптера):** попроси пользователя пройти тест bufferbloat (Waveform Bufferbloat Test). Оценка ниже `A` или рост пинга под загрузкой > 30 мс → рекомендовать включить на роутере **SQM / Smart Queue / Adaptive QoS** (fq_codel / cake). Для Wi-Fi — отдельный 5/6 ГГц SSID, канал 80 МГц без DFS-перескоков, роутер в прямой видимости.
- **Опционально (железо):** если игра только по Wi-Fi и MT7922 продолжает давать скачки пинга/потери после всех настроек — замена модуля M.2 2230 на **Intel AX210** (или BE200 при поддержке платформой) стабильно решает проблему драйверов MediaTek. Выполняет пользователь или сервис.

#### 3.6. Настройки Dota 2 (Source 2)
- **Параметры запуска Steam** — держать чистыми (НЕ добавлять `-high` и `-threads`, т.к. они ломают планировщик Source 2 и могут вызывать статтеры звука/сети):
  - Базовый чистый набор: `-dx11 -novid` (проверить также `-vulkan` бенчмарком, но на RTX 3070 Ti + Reflex обычно стабильнее DX11).
  - `-map dota` — ускоряет первую загрузку матча, но держит карту в ОЗУ (использовать, если нет дефицита из 16 ГБ RAM).
- **Внутриигровые настройки видео и `machine_convars.vcfg`:**
  - Режим отображения: **Окно без рамки (Borderless Window)** — при `MUX Ultimate + SwapEffectUpgradeEnable=1 + VRROptimizeEnable=1 + EnableTransparency=0` работает в режиме Flip Model с минимальной задержкой и моментальным Alt-Tab (либо **Exclusive Fullscreen**, если пользователь предпочитает его).
  - API рендера: **Direct3D 11**, **NVIDIA Reflex:** Вкл (или Вкл + Ускорение), **VSync:** Выкл.
  - Проверенные VAC-safe `machine_convars.vcfg` (разгрузка CPU в лейте и меню):
    - `fps_max 0` (или `235` под G-SYNC), `dota_hide_frontpage_video true`, `enable_boneflex false`, `cl_ragdoll_limit 0`, `cl_joystick_enabled false`, `panorama_joystick_enabled false`, `engine_low_latency_sleep_after_client_tick true`.
  - **Текстуры:** Высокое (8 ГБ VRAM легко хватает); **Эффекты:** Среднее/Высокое; **Тени:** Среднее или Выкл; **Compute Shaders:** ВКЛ; отключить AO, ветер/анимацию деревьев, траву, качественную воду, зеркальные отражения, FSR.
- **Сеть в Dota 2:** Качество сети = **Высокое** (при 0% потерь пакетов).

#### 3.7. Глубокий тюнинг ядра: аудит DPC/ISR и разнос прерываний (Interrupt Affinity)
По умолчанию Windows вешает >85–99% прерываний видеокарты, Wi-Fi, аудио и USB на **`CPU 0`** — туда же, куда часто попадают главные потоки игры. На **Ryzen 7 6800H (8C/16T, single-CCX)** проверенная схема разноса даёт **до ×2 прирост в лейте Dota 2** и заметно более чёткий отклик мыши/кнопок:
1. **Замер «ДО»:** прогнать [analyze_dpc_etl.ps1](../optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1) и (опционально) официальный **LatencyMon** (`resplendence.com`, подпись `SoftRev Labs S.r.l.s.`).
2. **Определить точный USB xHCI-контроллер игровой мыши** через [inspect_topology_and_irq.ps1](../optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1) (обычно на G713RW это `DEV_161E`, клавиатура/периферия — `DEV_161D`, но порт зависит от того, куда воткнут донгл/кабель!).
3. **Сверить раскладку с рейтингом ядер CPPC (preferred cores):** планировщик Windows ставит главные потоки игры на самые быстрые ядра по рейтингу CPPC, а не обязательно на `Core 0..3`. Посмотри порядок ядер в HWiNFO64 (`Core Performance Order` / `CPPC` в сводке CPU). Если одно из топ-2 ядер попадает на `Core 4..7` — **не вешай на него GPU и мышь**, поменяй его местами с самым медленным ядром из `Core 0..3` (но не `Core 0`). Итоговую раскладку зафиксируй в `AB_LOG.md`.
4. **Создать 1-клик скрипт отката (`rollback_irq_affinity.ps1`)** и разнести `DevicePolicy = 4` (`REG_DWORD`) + 8-байтный little-endian `AssignmentSetOverride` (`REG_BINARY`) по физическим ядрам, оставляя **`Core 0..3` (`CPU 0..7`)** свободными под ОС и главные потоки Source 2:
   - **`Core 4` (`CPU 8`, маска `0x0100`):** Аудио (`VEN_1022&DEV_15E3` / `VEN_10DE&DEV_228B`) + xHCI клавиатуры/хабов (`DEV_161D`).
   - **`Core 5` (`CPU 10`, маска `0x0400`):** Wi-Fi MT7922 (`DEV_0616`) + Realtek 2.5GbE (`DEV_8125`).
   - **`Core 6` (`CPU 12`, маска `0x1000`):** NVIDIA RTX 3070 Ti (`DEV_24A0`).
   - **`Core 7` (`CPU 14`, маска `0x4000`):** xHCI-контроллер игровой мыши (`DEV_161E` или найденный динамически).
5. **Запреты:** НИКОГДА не трогать NVMe (`Policy=5` multi-queue MSI-X) и не включать принудительно `MSISupported=1` на встроенном Realtek/AMD HDA аудио с `MSI=0` (риск треска). Не рестартить GPU/USB на горячую — перезагрузить ноутбук.
6. **После каждого обновления драйвера GPU/чипсета** проверь, что ключи `Affinity Policy` на месте: чистая установка (DDU) или смена `InstanceId` устройства их стирает (см. раздел 3.8).
7. **Заметка про особенность G713RW (EC / DDR5 POST):** на платформе ROG G713RW иногда случается зависание POST до загрузки Windows («чёрный экран без подсветки» при тренировке DDR5 / сбое EC) — лечится 40-секундным удержанием кнопки питания с отключённой зарядкой (EC Reset); применённые настройки реестра при этом сохраняются.

#### 3.8. Защита от «слёта» настроек (drift check)
Windows Update, обновления драйверов NVIDIA/MediaTek/Realtek и утилиты ASUS могут молча откатить часть настроек (сетевые `AdvancedProperty`, `Affinity Policy`, параметры схемы питания):
1. После финальной верификации (Фаза 4) сохрани эталон: [check_drift.ps1](../optimize-windows-esports-pc/scripts/check_drift.ps1) `-SaveBaseline` (по умолчанию `%USERPROFILE%\PC_Esports_Baseline.json`; запуск от администратора, чтобы попал и `bcdedit`).
2. После каждого крупного обновления Windows / драйвера запускай `check_drift.ps1` без параметров: он read-only и покажет `CHANGED / MISSING / NEW` (новые параметры драйвера с энергосбережением попадут в `NEW`). Повторно применяй только откатившиеся пункты, затем обнови эталон.
3. По желанию пользователя — задача планировщика на вход в систему (только чтение + уведомление, без автоисправления).
4. **Опционально (только с явного согласия):** запретить Windows Update подменять проверенные драйверы — политика `ExcludeWUDriversInQualityUpdate = 1` (`HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`). Сам Windows Update и обновления безопасности продолжают работать; драйверы после этого обновляются вручную (NVIDIA, AMD Chipset, MS Update Catalog). Обязательно добавь отмену в скрипт отката.

#### 3.9. Апгрейды железа (рекомендации, не действия агента)
- **ОЗУ 2×16 ГБ DDR5-4800 SO-DIMM** вместо 2×8 ГБ: в лейте Dota 2 + Discord + браузер 16 ГБ уже впритык (уход в файл подкачки = фризы). Пара одинаковых модулей (dual rank даёт небольшой бонус в CPU-bound сценах). После замены — ожидаемая долгая тренировка памяти на POST (см. п.7 раздела 3.7).
- **Wi-Fi:** Intel AX210 вместо MT7922 (см. 3.5).
- **NVMe:** при < 15% свободного места — второй SSD во второй M.2 слот под игры.

---

### Фаза 4: Верификация и итоговый отчёт
После применения настроек и перезагрузки:
1. Повторно запусти диагностику (MUX = dGPU, 240 Гц, свободная RAM, активный план питания, службы ASUS, NVIDIA DRS через `check_nvidia_drs.ps1`, сетевые `AdvancedProperty`).
2. Проверь разнос прерываний: прогони [analyze_dpc_etl.ps1](../optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1) и/или попроси пользователя провести 2–5-минутный замер в **LatencyMon** во время просмотра тяжёлого реплея на 40+ минуте (цель: `CPU 0` свободен от ISR, `Interrupt to process latency < 300–500 µs`, `Highest ISR < 100 µs`, Wi-Fi DPC `< 150 µs`, 0% потерь пакетов).
3. Повтори замер по методике A/B (раздел 1.1) и проверь в HWiNFO64, что в лейте нет флагов `Thermal Throttling` / `PROCHOT`, а частота CPU не проседает к 40-й минуте. При андервольте — проверь журнал System на `WHEA-Logger` за период тестов.
4. Сохрани эталон для drift check: `check_drift.ps1 -SaveBaseline` (см. 3.8).
5. Выдай финальный отчёт в формате:
   - **Что изменено** (список конкретных параметров).
   - **До / После** (RAM в простое, DPC/ISR по ядрам, частота экрана/MUX/CPU, FPS в лейте и 1% Low, потери пакетов, температуры).
   - **Вклад каждого блока** из `AB_LOG.md` (MUX / питание и андервольт / Interrupt Affinity / convars / сеть), чтобы пользователь знал, что именно дало прирост.
   - **Как откатить** (путь к папке бэкапа, скрипту `rollback_irq_affinity.ps1` и имя точки восстановления Windows) и **как проверять слёт настроек** (`check_drift.ps1`).
