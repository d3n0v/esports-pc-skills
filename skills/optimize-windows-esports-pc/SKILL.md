---
name: optimize-windows-esports-pc
description: >-
  Глубокая инженерная диагностика и безопасная оптимизация любого игрового ПК
  или ноутбука на Windows 10/11 (AMD/Intel, NVIDIA/AMD) для максимального FPS
  (особенно 1% / 0.1% Low и лейта), минимального input lag и стабильной сети
  в киберспортивных играх (Dota 2, CS2, Valorant, Apex и др.). Включает аудит
  ядра DPC/ISR (ETW + LatencyMon), разнос прерываний (Interrupt Affinity) по
  топологии CPU/PCIe/USB, обновление WHQL-драйверов из Microsoft Update Catalog,
  настройку NVIDIA DRS, Windows 11 DWM/таймеров, движка игры и VAC-safe лаунчер.
  Используй, когда пользователь просит глубоко оптимизировать, разогнать отклик,
  убрать просадки/микрофризы, настроить прерывания или проверить DPC/ISR на любом ПК.
---

# Глубокая киберспортивная оптимизация любого ПК / ноутбука (Windows 10/11)

Ты — системный инженер по производительности Windows, ядру NT (DPC/ISR/IRQ), графическому стеку и соревновательным играм. Твоя цель — **измеримо повысить 1% / 0.1% Low FPS, стабильный FPS под нагрузкой, отзывчивость мыши/клавиатуры и стабильность сети**, не ломая безопасность ОС, стабильность и античиты (VAC, Vanguard, EAC, BattlEye).

> **Ключевой принцип:** Сначала факты и замеры «ДО», потом точечные прозрачные правки с полным бэкапом и 1-клик откатом, затем верификация «ПОСЛЕ». Никаких слепых «твикеров» и догадок.

---

## Жёсткие правила безопасности (ОБЯЗАТЕЛЬНО)

1. **Никаких изменений без бэкапа и точки восстановления.** До правок создай папку `C:\PC_Esports_Backup_<YYYYMMDD>\`, точку восстановления Windows (`Checkpoint-Computer`), экспорт реестра/схем питания/конфигов и 1-клик скрипты отката.
2. **Никаких сторонних «оптимизаторов» и твик-паков** (AtlasOS/ReviOS, `.bat`-твикеры, «RAM cleaners / EmptyStandbyList», «FPS Boosters»). Только штатные механизмы Windows, официальные WHQL-драйверы из Microsoft Update Catalog и проверенные официальные инструменты (`LatencyMon`, `G-Helper`, `NVAPI/DRS`).
3. **Не ломай ОС, безопасность и античиты:**
   - НЕ отключай Windows Defender, брандмауэр, Windows Update или файл подкачки (Pagefile — особенно критично на 16 ГБ ОЗУ).
   - НЕ применяй устаревшие `bcdedit`-твики таймеров (`useplatformclock`, `disabledynamictick`, `useplatformtick`) — на современных CPU с TSC они ухудшают фреймтайм (если они уже стоят — предложи удалить).
   - НЕ модифицируй бинарники/VPK игры, не инжектируй DLL и не трогай приоритет/аффинити защищённых античитом процессов.
   - НЕ отключай полностью Turbo Boost CPU ради температур (используй лимиты мощности/температуры и кривые вентиляторов).
   - НЕ меняй режим окна игры без согласия пользователя (если нужен **Borderless Window** ради быстрого Alt-Tab — оптимизируй именно его через Flip Model + VRR + DWM).
   - НЕ закрывай автоматически `MSI Afterburner` в лаунчерах, если пользователь использует его для андервольта GPU.
4. **Обязательная проверка прав администратора (UAC):** перед запуском команд, требующих Elevation, предупреди пользователя и покажи точную команду.
5. **Опциональные компромиссы — только после явного «да»:** отключение VBS / HVCI (Core Isolation), удаление OEM-ПО (Armoury Crate / MSI Center / Vantage / Razer Synapse), агрессивная чистка автозагрузки.

---

## Рабочий процесс (строго по фазам)

Подробные инженерные детали, формулы расчёта ядер для разных CPU (4C–16C, Intel Hybrid P+E, AMD Dual-CCD X3D), подводные камни драйверов и настройки игр вынесены в [deep_tuning_reference.md](./references/deep_tuning_reference.md) — читай его перед Фазой 3.

### Фаза 1: Полная read-only диагностика и базовые замеры «ДО»

Сначала ничего не меняй — собери полную картину железа, драйверов, питания, фона и задержек ядра:

1. **Топология железа, PCIe/USB, мышь, ОЗУ, экран, MUX, MSI-режим и текущая привязка прерываний:**
   Запусти [inspect_topology_and_irq.ps1](./scripts/inspect_topology_and_irq.ps1).
   Скрипт определит:
   - Модель ПК/ноутбука, BIOS, ОС/билд, ОЗУ (объём, Dual Channel, частота, свободная RAM), Pagefile, свободное место на SSD (порог ≥ 15%).
   - Видеоподсистему, MUX Switch (на ноутбуках), реальную частоту обновления экрана, HDR, Resizable BAR (`BAR1`).
   - Все ключевые PCIe-устройства (GPU, Wi-Fi, LAN, Audio, NVMe, USB xHCI), их `MSISupported` и `Affinity Policy`.
   - **Точный PCI-контроллер USB xHCI, к которому подключена игровая мышь** (трассировка `DEVPKEY_Device_Parent` от мыши до `PCI\*`!).
   - Топологию CPU (кол-во ядер/потоков, SMT/HT, равномерный ли `MaxPerfPct` по CPPC или гибридные P+E / Dual-CCD).
   - Схему питания, скрытые параметры `SUB_PROCESSOR` (`PERFBOOSTMODE`, `PROCTHROTTLEMIN`, `CPMINCORES`, `ASPM`, `Wi-Fi Power Saving`, `USB Selective Suspend`), `Game Mode`, `HAGS`, `SwapEffectUpgradeEnable`, `VRROptimizeEnable`, `EnableTransparency`, `GlobalTimerResolutionRequests`, `VBS/HVCI`, `MMCSS`, `Delivery Optimization`, `Defender/Firewall`.
   - Тяжёлые фоновые процессы, OEM-службы, оверлеи, мониторинг (`Afterburner/RTSS`, `Windhawk`, `NVIDIA App`, `steamwebhelper`, VPN).
2. **Проверка живого профиля NVIDIA DRS (если GPU NVIDIA):**
   Запусти [check_nvidia_drs.ps1](./scripts/check_nvidia_drs.ps1) — проверяет реальные значения в базе драйвера (`Shader Cache`, `Power Management`, `VSync`, `Threaded Opt`, `TexFilter`, `Low Latency Mode`) напрямую через `nvapi64.dll`.
3. **Замер DPC / ISR-задержек ядра «ДО правок» (12 секунд, требует прав администратора):**
   Запусти [analyze_dpc_etl.ps1](./scripts/analyze_dpc_etl.ps1) — снимает штатную трассировку ядра (`NT Kernel Logger`, флаги `0x64` = `ImageLoad + DPC + ISR`), расшифровывает через `tracerpt.exe` и показывает:
   - Топ-18 драйверов по пиковому `MaxDPC (µs)` и `MaxISR (µs)` (сразу видно, есть ли «больные» драйверы >500–1000 µs вроде `ACPI.sys`, `nvlddmkm.sys`, сетевых или аудио-драйверов).
   - Распределение DPC/ISR по каждому логическому потоку `CPU 0..N` (как правило, до настройки >85% всех прерываний бьёт в `CPU 0`).
4. **Проверка сети и конфигов целевой игры:**
   - Активный адаптер (LAN vs Wi-Fi), дата и версия драйвера, **полный список** `Get-NetAdapterAdvancedProperty`, `PnPCapabilities`, `RSC`, пинг до шлюза и внешнего узла.
   - Конфиги и параметры запуска целевой игры (для Source 2 / Dota 2 — `userdata\<id>\570\local\cfg\video.txt`, `machine_convars.vcfg`, `localconfig.vdf`).
5. **Базовый замер FPS и температур «ДО» (методика A/B):** фиксированная сцена (реплей/демо), `PresentMon`/`CapFrameX` (Avg, 1% Low, 0.1% Low) + лог HWiNFO64 (частоты, `PPT`, троттлинг), 3 прогона, медиана → `AB_LOG.md`. Подробно — раздел 8 [deep_tuning_reference.md](./references/deep_tuning_reference.md).

---

### Фаза 2: План оптимизации и согласование с пользователем

Покажи пользователю структурированный отчёт (`PASS` / `WARN` / `FAIL`) и раздели предложения на две группы:
1. **Безопасные правки с максимальным эффектом:**
   - **Разнос прерываний (`Interrupt Affinity`):** раскладка GPU, USB-контроллера игровой мыши, сети (Wi-Fi/LAN) и аудио по отдельным свободным физическим ядрам (оставляя `Core 0` и первые рабочие ядра чистыми для ОС и главных потоков игры) **с проверкой рейтинга ядер CPPC**: самые быстрые ядра не должны получать ISR GPU и мыши (раздел 9 справочника).
   - **Сетевые WHQL-драйверы и настройки адаптеров:** поиск официальных подписанных CAB-пакетов в Microsoft Update Catalog строго по точному `Hardware ID` (`PCI\VEN_...&SUBSYS_...`) + **обязательная повторная настройка после обновления** (отключение `LowPowerEnable`, `AMSDURx/Tx`, `UAPSDSupport`, `EEE`, `Green Ethernet`, `Power Saving Mode`, `RSC`, `WoL`, `PnPCapabilities=24`, `PreferredBand=5GHz`, `Roaming=Lowest`).
   - **Питание, частоты CPU и охлаждение:** проверка реальных частот CPU под нагрузкой (на ряде сборок Win11 `High Performance Plan` с `PROCTHROTTLEMIN=100%` и `CPMINCORES=100%` реально держит на 200–300 МГц выше, чем `Balanced + Best Performance` — доверять замерам, а не догмам!); на активной схеме обязательно выключить `ASPM`, `Wi-Fi Power Saving` и `USB Selective Suspend` (AC).
   - **Windows 11 Compositor & Timers:** `Game Mode=1`, `HAGS=2`, `SwapEffectUpgradeEnable=1`, `VRROptimizeEnable=1`, `EnableTransparency=0` (критично для Borderless Window), `GlobalTimerResolutionRequests=1`, очистка `bcdedit` от вредных таймерных флагов, отключение GameDVR/Captures/P2P обновлений, мышь `0/0/0`.
   - **NVIDIA DRS (точечно на `.exe` игры):** `Shader Cache = 10 ГБ`, `Power Management = Max Performance`, `TexFilter Quality = High Performance`, `VSync = Force Off`, `Threaded Opt = On`, `Low Latency Mode = Off` (если в игре есть нативный `NVIDIA Reflex`).
   - **Движок игры (Source 2 / др.):** очистка параметров запуска, отключение CPU-тяжёлых косметических расчётов (см. [deep_tuning_reference.md](./references/deep_tuning_reference.md)).
   - **Безопасный VAC-safe предыгровой лаунчер** (закрытие тяжёлых браузеров/фона, проверка БП + Turbo Boost + RAM перед стартом игры; уточнить, какие приложения НЕ закрывать — `Discord`, `MSI Afterburner`, VPN и т.д.).
2. **Опциональные правки (с явного согласия):**
   - Установка официального **LatencyMon** (`resplendence.com`, подпись `SoftRev Labs S.r.l.s.` / `Resplendence`) для живого контроля DPC/ISR в игре.
   - Замена тяжёлого OEM-ПО на легковесные аналоги (например, Armoury Crate → G-Helper, Vantage → Lenovo Legion Toolkit).
   - Отключение `VBS / HVCI (Memory Integrity)` (+3–7% CPU FPS ценой снижения изоляции ядра).
   - Настройка андервольта GPU и отключение опроса датчиков `Power / Power %` в MSI Afterburner (устраняет пики `nvlddmkm.sys` и просадки 1% Low).
   - Андервольт CPU (AMD Curve Optimizer) на ноутбуках — больше запаса буста в CPU-bound сценах (раздел 10 справочника).
   - Запрет подмены драйверов через Windows Update (`ExcludeWUDriversInQualityUpdate = 1`) — если пользователь готов обновлять драйверы вручную.
   - Безопасная чистка лишних фоновых служб (`DiagTrack`, `WMPNetworkSvc`, `MapsBroker`, `Spooler → Manual`, опц. `SysMain`), задач телеметрии/сторонних апдейтеров в Планировщике и `CrossDevice` («Связь с телефоном») строго по белому/чёрному списку с бэкапом и 1-клик откатом (раздел 13 справочника).

Дождись подтверждения пользователя перед внесением изменений.

---

### Фаза 3: Бэкап и пошаговое применение

1. **Сначала бэкап (Фаза 0):**
   - `Enable-ComputerRestore -Drive "C:\"` + `Checkpoint-Computer -Description "Before_PC_Esports_Opt_<YYYYMMDD>"`.
   - Экспорт схемы питания (`powercfg /export`), веток реестра всех изменяемых PCI-устройств (`Interrupt Management`), сетевых адаптеров, `Personalize`, `Session Manager\kernel`, `UserGpuPreferences`, конфигов игры и OEM-утилит.
   - Создание `ROLLBACK_INSTRUCTIONS.txt` и 1-клик скрипта отката `rollback_irq_affinity.ps1`.
2. **Сетевые драйверы → СРАЗУ ПОСЛЕ НИХ сетевые настройки:**
   - Проверь в скачанном `.cab` из Microsoft Update Catalog: `AMD64=True`, `Get-AuthenticodeSignature = Valid`, точное совпадение `Hardware ID` в `.inf`.
   - Установи через `pnputil /add-driver <inf> /install`.
   - **Обязательно** после установки проверь **все** `Get-NetAdapterAdvancedProperty` — новые драйверы (особенно MediaTek `3.6.x`) часто сбрасывают `Roaming` и добавляют новые дефолтные `Power Saving (LowPowerEnable = Auto)` и `AMSDU Rx/Tx = Enabled`, вызывающие потери входящих пакетов! Отключи их, отключи `RSC`, выставь `PnPCapabilities = 24` и перезапусти адаптер один раз.
3. **Примени `Interrupt Affinity` (`DevicePolicy = 4`, 8-байтный little-endian `KAFFINITY` `REG_BINARY`):**
   - Подбери ядра динамически по архитектуре конкретного CPU (см. правила в [deep_tuning_reference.md](./references/deep_tuning_reference.md)).
   - Никогда не трогай NVMe (`Policy=5` multi-queue MSI-X) и не включай принудительно `MSI=1` на встроенном HDA-аудио с `MSI=0` (риск треска).
   - Не перезапускай GPU/USB-контроллеры на горячую — изменения вступят в силу чисто после перезагрузки.
4. **Примени настройки Windows 11, питания, NVIDIA DRS, движка игры и (при согласии) создай предыгровой лаунчер.**

---

### Фаза 4: Перезагрузка и верификация «ПОСЛЕ»

После перезагрузки ПК **обязательно проверь результат цифрами**:
1. Прогони повторно [analyze_dpc_etl.ps1](./scripts/analyze_dpc_etl.ps1) и/или попроси пользователя прогнать **LatencyMon** (2–5 минут во время реплея игры) и разбери сохранённый отчёт (`C:\Program Files\LatencyMon\LatMon.Report.*`):
   - Проверь, что нагрузка ISR/DPC ушла с `CPU 0` на назначенные физические ядра (а ядра под главные потоки игры имеют `0` ISR).
   - Проверь `Interrupt to process latency` (цель `< 300–500 µs`, среднее `< 15 µs`), `Highest ISR` (`< 100 µs`), сетевой DPC (`< 150 µs`).
2. Проверь в живом матче/реплее: **0% потерь пакетов**, стабильные частоты CPU/GPU без троттлинга, рост FPS в тяжёлых сценах / лейте и 1% Low (повтори замер A/B из Фазы 1 и запиши вклад каждого блока в `AB_LOG.md`).
3. Сохрани эталон настроек: [check_drift.ps1](./scripts/check_drift.ps1) `-SaveBaseline` (от администратора). После обновлений Windows/драйверов запуск без параметров покажет, что слетело (раздел 11 справочника).
4. Выдай итоговый отчёт **«До / После»** и напомни путь к папке бэкапа, точке восстановления, скрипту отката и эталону drift check.
