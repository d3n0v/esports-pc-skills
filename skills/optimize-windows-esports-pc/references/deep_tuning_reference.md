# Справочник глубокого тюнинга (универсальный для Windows 10/11)

Собрано на базе проверенных в бою методик с реальными замерами ETW/LatencyMon и живыми тестами.

---

## 1. Правила раскладки `Interrupt Affinity` для разных CPU

Реестр: `HKLM\SYSTEM\CurrentControlSet\Enum\<InstanceId>\Device Parameters\Interrupt Management\Affinity Policy`
- `DevicePolicy` (`REG_DWORD`) = `4` (`IrqPolicySpecifiedProcessors`)
- `AssignmentSetOverride` (`REG_BINARY`) = 8-байтный little-endian `KAFFINITY` (`[BitConverter]::GetBytes([uint64]1 -shl $logicalCpu)`).

**Общие законы:**
1. Всегда назначай **основной аппаратный поток физического ядра** (при включённом SMT/HT — **чётные** `CPU`: `0, 2, 4, 6...`, никогда не SMT-дублёр).
2. **Освободи `Core 0` (`CPU 0, 1`)** и первые рабочие ядра от прерываний GPU, игровой мыши, сети и аудио — там живут системные таймеры, ACPI и главные потоки игр.
3. **Игровая мышь (её точный USB xHCI контроллер) и GPU никогда не должны делить одно физическое ядро** между собой или с `CPU 0`.
4. **NVMe SSD (`stornvme`) не трогать** — обычно уже стоит `Policy = 5` (multi-queue MSI-X по всем ядрам).
5. **Встроенное HDA-аудио с `MSI = 0`:** можно вынести на отдельное ядро через `Affinity Policy`, но **не включать** принудительно `MSISupported = 1` без проверки (на части кодеков Realtek/AMD вызывает треск).

**Карты раскладки по типу процессора:**

| Тип CPU | Ядра под ОС + игру (свободны от IRQ) | Audio / Клава | Сеть (Wi-Fi / LAN) | GPU (dGPU) | Мышь (USB xHCI) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **8C/16T (Single-CCX: Ryzen 6800H / 5800X3D / 7800X3D / 9800X3D)** | Core 0–3 (`CPU 0–7`) | Core 4 (`CPU 8`) | Core 5 (`CPU 10`) | Core 6 (`CPU 12`) | Core 7 (`CPU 14`) |
| **6C/12T (Ryzen 5 / Intel 6P)** | Core 0–2 (`CPU 0–5`) | Core 3 (`CPU 6`) | Core 3 (`CPU 6`) | Core 4 (`CPU 8`) | Core 5 (`CPU 10`) |
| **4C/8T** | Core 0–1 (`CPU 0–3`) | Core 2 (`CPU 4`) | Core 2 (`CPU 4`) | Core 3 (`CPU 6`) | Core 2 (`CPU 4`) |
| **AMD Dual-CCD (12C/16C: 7900X/7950X3D/9950X3D)** | Весь **CCD0** (`Core 0..5` или `0..7`) под игру | CCD1 (`Core N-4`) | CCD1 (`Core N-3`) | CCD1 (`Core N-2`) | CCD1 (`Core N-1`) |
| **Intel Hybrid (P+E, 12th–14th Gen / Core Ultra)** | Первые P-ядра (`Core 0..P-3`) | E-ядро | E-ядро (первое свободное) | Последние 2 P-ядра: `P-2` (GPU) и `P-1` (Мышь) | `P-1` (отдельное P-ядро!) |

*Проверка типа CPU:* если `NumberOfLogicalProcessors == 2 * NumberOfCores` (чистый SMT/HT без E-ядер) — чётные CPU = физические ядра. На гибридных Intel (где `Logical < 2 * Cores`) P-ядра идут парами в начале (по 2 потока на ядро), а E-ядра — по 1 потоку в конце.

---

## 2. Сетевые WHQL-драйверы и скрытые ловушки после обновления

### Как безопасно искать и проверять драйверы
1. Прочитай точный `MatchingDeviceId` в `HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\00xx` (например, `PCI\VEN_14C3&DEV_0616&SUBSYS_E0CD105B` или `PCI\VEN_10EC&DEV_8125&SUBSYS_208F1043&REV_05`).
2. Ищи пакет строго на **Microsoft Update Catalog** (`catalog.update.microsoft.com`) по этому `Hardware ID`.
3. После скачивания `.cab` и распаковки через `expand.exe -F:*`:
   - Убедись в `.inf`: есть `NTamd64` (не ARM64), точное совпадение `SUBSYS`/`REV`, актуальный `DriverVer`.
   - Убедись в подписи: `Get-AuthenticodeSignature` на `.cat` = `Valid` (`Microsoft Windows Hardware Compatibility Publisher`).
4. Устанавливай через `pnputil /add-driver <path.inf> /install`.

### Обязательная проверка ПОСЛЕ установки сетевого драйвера!
Обновление драйвера почти всегда **сбрасывает** `Get-NetAdapterAdvancedProperty` и может **добавить новые параметры энергосбережения по умолчанию**!

- **Wi-Fi (MediaTek MT7921/MT7922/RZ616, Intel AX/BE, Realtek):**
  - `LowPowerEnable` (`Power Saving`) → **`0` (`Disabled`)** *(критично! В новых MediaTek `3.6.x` включён `Auto=1` по умолчанию → вызывает потери входящих UDP-пакетов 10–30%!)*
  - `AMSDURx` / `AMSDUTx` → **`0` (`Disabled`)** *(при включённом A-MSDU на 160 МГц с сигналом слабее -50 dBm помеха дропает пачками входящие пакеты).*
  - `UAPSDSupport` / `MIMO Power Save` → **`Disabled` / `No SMPS`**.
  - `RoamIndicateTh` (`Roaming Aggressiveness`) → **`Lowest`** (если роутер один; часто сбрасывается драйвером в `Med-High`).
  - `PreferredBand` → **`Prefer 5GHz`** (или 6GHz).
  - `TxPowerLevel` → **`Highest`**.
  - `DisableARPOffload`, `DisableWakeOnMagic`, `DisableWakeOnPattern` → **`Disabled`**.
  - `Disable-NetAdapterRsc -Name "<Wi-Fi>" -IPv4 -IPv6`.
  - В реестре класса адаптера: `PnPCapabilities` (`REG_DWORD`) = **`24`** (`0x18` = отключить разрешение на выключение устройства для экономии энергии).
- **Ethernet (Realtek 2.5GbE / Intel I225/I226):**
  - `*EEE` (`Energy-Efficient Ethernet`) → **`0`**
  - `AdvancedEEE` → **`0`**
  - `EnableGreenEthernet` (`Green Ethernet`) → **`0`** *(часто забывают выключить отдельно от `*EEE`!)*
  - `PowerSavingMode` (`Power Saving Mode`) → **`0`** *(тоже отдельная настройка от `*EEE`!)*
  - `*WakeOnMagicPacket`, `*WakeOnPattern`, `*PMARPOffload`, `*PMNSOffload` → **`0`**
  - `PnPCapabilities` = **`24`**, `Disable-NetAdapterRsc` (если поддерживается).
- **Всегда перепроверять на АКТИВНОЙ схеме питания:** `Wi-Fi Power Saving = 0` (`Максимальная производительность`), `PCIe ASPM = 0` (`Откл.`), `USB Selective Suspend (AC) = 0` (`Запрещено`).

---

## 3. Windows 11 Compositor (Borderless Window), Таймеры и Питание

- **Для режима «Окно без рамки» (Borderless Window):**
  - `HKCU:\Software\Microsoft\DirectX\UserGpuPreferences\DirectXUserGlobalSettings`:
    `AutoHDREnable=0;SwapEffectUpgradeEnable=1;VRROptimizeEnable=1;` (Flip Model + VRR/Adaptive-Sync).
  - `HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize\EnableTransparency = 0` (убирает Acrylic/Mica-блюр DWM позади окна игры).
- **Системный таймер Windows 11 (22H2–26H2):**
  - `HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel\GlobalTimerResolutionRequests = 1` (вступает в силу после перезагрузки; стабилизирует 0.5–1 мс таймер для фреймтайма).
  - Проверить `bcdedit /enum "{current}"` — **не должно быть** `useplatformclock`, `disabledynamictick`, `useplatformtick`, `tscsyncpolicy`.
- **Питание CPU (`Balanced + Best Performance` vs `High Performance Plan`):**
  - По умолчанию для современных AMD/Intel на Win11 начинают с `Balanced + Best Performance` overlay.
  - **Но всегда проверяй фактические частоты CPU в игре!** На некоторых билдах Windows 11 (`26H2` / `26300`) и ноутбучных Ryzen (например, 6800H) `Balanced` с `PROCTHROTTLEMIN = 5%` держит частоты под частичной нагрузкой ниже на 200–300 МГц, чем `High Performance Plan` (`PROCTHROTTLEMIN = 100%`, `CPMINCORES = 100%`). Если `High Performance Plan` реально даёт выше частоты при нормальных температурах — оставляй его и обязательно выключи на нём `ASPM`, `Wi-Fi Power Saving` и `USB Selective Suspend` (AC).
- **MMCSS и сеть ОС:**
  - *Примечание:* это **низкоприоритетные** правки. Ветка `Tasks\Games` влияет только на процессы, которые сами регистрируются в MMCSS как «Games» (большинство игр, включая Source 2, этого не делают), а `NetworkThrottlingIndex` на современных сборках практически не влияет на игровой UDP-трафик. Применять по желанию, не обещать прироста FPS.
  - `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile`: `NetworkThrottlingIndex = 0xffffffff`, `SystemResponsiveness = 10`.
  - `...\Tasks\Games`: `GPU Priority = 8`, `Priority = 6`, `Scheduling Category = High`, `SFIO Priority = High`.
  - `Delivery Optimization`: `DODownloadMode = 0` (P2P-раздача обновлений ВЫКЛ).
  - `Fast Startup`: `HiberbootEnabled = 0` (чистая инициализация драйверов и PCIe при включении).

---

## 4. NVIDIA DRS, MSI Afterburner и Конфликты Утилит

- **Профиль NVIDIA DRS (применять точечно на профиль игры, не глобально!):**
  - Global `Shader Cache Size` (`0x00AC8497`): `10240 MB` (`0x2800`) или Unlimited.
  - Профиль игры:
    - `Power Management Mode` (`0x1057EB71`): `0x00000001` (Prefer Maximum Performance)
    - `Vertical Sync` (`0x00A879CF`): `0x08416747` (Force Off)
    - `Threaded Optimization` (`0x20C1221E`): `0x00000001` (On)
    - `Texture Filtering - Quality` (`0x00CE2691`): `0x00000014` (High Performance — автоматически включает оптимизации трилинейной/анизотропной фильтрации)
    - `Low Latency Mode` (`0x007BA09E`): `0x00000000` (Off, когда в игре включён нативный NVIDIA Reflex).
- **MSI Afterburner + RTSS:**
  - Опрос датчиков **`Power` / `Power %`** в MSI Afterburner на NVIDIA RTX 30/40-й серии вызывает регулярные пики DPC в `nvlddmkm.sys` (1–2+ мс) и просадки 1% Low FPS. Рекомендуй отключить галочки `Power` в *Настройки → Мониторинг* и увеличить период опроса до `2000–5000 мс` — кривая андервольта при этом работает без изменений.
  - Если на ноутбуке используется **G-Helper** (или Armoury Crate) вместе с андервольтом в **MSI Afterburner**, обнули оффсеты `Core / Memory` в G-Helper (`0 / 0`), чтобы при переключении профилей G-Helper не сбрасывал кривую андервольта Afterburner.

---

## 5. Специфика движка Source 2 (Dota 2 / CS2)

- **Параметры запуска Steam:** чистые (`-dx11 -novid -nojoy`), **без** `-high` и `-threads` (ломают планировщик Source 2). Для Dota 2 в лейте можно сравнить `-dx11` (с Reflex) против `-vulkan` в одном реплее 45-й минуты.
- **CPU-разгружающие convars (`userdata\<id>\570\local\cfg\machine_convars.vcfg` для Dota 2):**
  - `fps_max "0"` (убирает джиттер встроенного ограничителя, если охлаждение позволяет; при `NVIDIA Reflex + Boost` GPU не уходит в переполненную очередь).
  - `dota_hide_frontpage_video "true"` (выключает 3D/видео-анимацию главного меню).
  - `enable_boneflex "false"` (выключает CPU-просчёт костей мимики/ткани).
  - `cl_ragdoll_limit "0"` (убирает CPU-спайки физики тел в тимфайтах).
  - `cl_joystick_enabled "false"`, `panorama_joystick_enabled "false"`.
  - `engine_low_latency_sleep_after_client_tick "true"` (ровнее фреймтайм и ниже input lag).
  - **Не трогать** `r_dota_render_occluded_npcs` (влияет на геймплейную видимость).
- **Steam клиент:** *Библиотека → Режим низкой производительности = ВКЛ + Отключить контент сообщества = ВКЛ*; *Интерфейс → Аппаратное ускорение веб-представлений = ВЫКЛ*; *Steam Overlay = ВЫКЛ* (если не нужен).

---

## 6. Чтение и интерпретация отчёта LatencyMon

После прогона **LatencyMon** (`C:\Program Files\LatencyMon\LatMon.Report.*`) смотри 4 ключевые вещи:
1. **`Highest / Average measured interrupt to process latency`:** отличный уровень — пик `< 300–500 µs`, среднее `< 15 µs`.
2. **`Highest ISR execution time`:** отлично `< 50–100 µs`, `0` ISR выше `250 µs`.
3. **`PER CPU DATA`:** проверь, что `CPU 0` и первые ядра под игру разгружены (`ISR count = 0` на игровых потоках!), а прерывания GPU, мыши, Wi-Fi и аудио честно сидят на назначенных чётных ядрах.
4. **Редкие пики `nvlddmkm.sys` (`1000–1800 µs`):** 5–10 пиков за 2–3 минуты запуска/перемотки реплея из 250 000+ DPC (`< 0.005%`) — норма при смене P-state GPU. Главное, чтобы они оставались **изолированными на выделенном ядре GPU** и не пробивали `Interrupt to process latency` на `CPU 0`.

---

## 7. Заметка по ноутбукам ASUS ROG / AMD DDR5 (чёрный экран на POST)

Если на ноутбуке с DDR5 + MUX Ultimate после перезагрузки/выключения случается чёрный экран без подсветки (до логотипа BIOS), проверь `System` Event Log (`Kernel-General ID 12/13`, `Kernel-Boot ID 20/238`, `WHEA-Logger ID 17`):
- Если `last shutdown's success status = true` и между выключением и стартом нет событий загрузки Windows — это зависание EC/BIOS на POST или цикл **DDR5 Memory Training** (40–90 сек после 40-секундного сброса EC).
- После 40-секундного сброса EC проверь, что MUX, 240 Гц, частота ОЗУ и время Windows в порядке.

---

## 8. Методика замеров A/B (чтобы знать, что именно дало прирост)

- **Сценарий:** один и тот же реплей / демо, один тик, одна камера, 60–90 секунд тяжёлой сцены (для Dota 2 — тимфайт на 40+ минуте; для CS2 — бенчмарк-карта или демо).
- **Инструменты:** `PresentMon` (CLI, `--process_name dota2.exe --timed 90`), `CapFrameX` или NVIDIA FrameView → Avg FPS, **1% Low, 0.1% Low**, frametime-график. Параллельно **HWiNFO64** с логом в CSV: частоты по ядрам, `CPU PPT`, `Thermal Throttling (HTC)`, `PROCHOT`, температуры CPU/GPU, `GPU Performance Limiters`.
- **Правила:**
  1. Ноутбук от родного БП, прогрет (5+ минут нагрузки), одинаковый набор фоновых программ.
  2. Минимум 3 прогона на состояние, берётся медиана. Если разница меньше разброса между прогонами — эффекта нет.
  3. Крупные блоки применяются и замеряются по очереди: `MUX/дисплей` → `питание + андервольт` → `Interrupt Affinity` → `convars/настройки игры` → `сеть`.
  4. Результаты записываются в `AB_LOG.md` в папке бэкапа:

| Шаг | Avg FPS | 1% Low | 0.1% Low | CPU °C / МГц | GPU °C | Вывод |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Исходное состояние | | | | | | |
| + MUX Ultimate | | | | | | |
| + Питание / андервольт | | | | | | |
| + Interrupt Affinity | | | | | | |
| + Convars | | | | | | |

---

## 9. Interrupt Affinity с учётом рейтинга ядер CPPC (preferred cores)

- На AMD Ryzen (и Intel с Turbo Boost Max 3.0) прошивка передаёт Windows рейтинг ядер (CPPC2). Планировщик ставит самые тяжёлые потоки игры на лучшие ядра, **а не обязательно на `Core 0..3`**.
- **Как узнать порядок:** HWiNFO64 → сводка CPU → `Core Performance Order` (или отметки «звёздочка»/«точка» в AMD Ryzen Master на десктопах). Дополнительно — во время реплея посмотреть в HWiNFO/Process Explorer, какие ядра реально загружены сильнее всего.
- **Правило:** топ-2 ядра по CPPC должны оставаться свободными от ISR GPU и мыши. Если табличная карта из раздела 1 назначает устройство на такое ядро — поменяй его местами с самым медленным ядром из «игровой» группы (не `Core 0`). Правила «только чётные CPU» и «GPU и мышь на разных физических ядрах» при этом сохраняются.
- Рейтинг CPPC может меняться после обновления BIOS/AGESA — после прошивки перепроверяй раскладку.

---

## 10. Андервольт CPU/GPU на ноутбуках (только с явного согласия)

На ноутбуках CPU и GPU делят одну систему охлаждения, поэтому в CPU-bound играх (Dota 2, CS2) андервольт — один из самых заметных рычагов для стабильных частот в лейте.

- **AMD Ryzen Mobile (6000+):** Curve Optimizer all-core через G-Helper (ASUS) или инструменты производителя. Старт `-10`, шаг `-5`, типично стабильно `-15…-25` (сильно зависит от экземпляра).
- **Intel 12th–14th Gen Mobile:** на большинстве ноутбуков андервольт заблокирован (Plundervolt mitigation) — вместо него использовать лимиты PL1/PL2 и кривые вентиляторов.
- **NVIDIA GPU:** кривая VF в MSI Afterburner (`Ctrl+F`), фиксация частоты на точке напряжения (для RTX 3070 Ti Laptop ориентир `~1665–1680 МГц @ 800 мВ` для тихого/киберспортивного Профиля 1 и `~1830–1875 МГц @ 868–900 мВ` для GPU-упорного Turbo Профиля 2).
  - **2 частые ошибки при рисовании кривой VF:** (1) не задирай левую часть (`700–760 мВ`) на `+200+ МГц` выше стока — поднимай всю стоковую кривую целиком через `Shift`, иначе возможны вылеты драйвера в лёгкой нагрузке/Alt-Tab; (2) проверь правый хвост на **`1075–1081 мВ`** — если там остался подъём хотя бы на `+15 МГц` выше полки, GPU Boost будет прыгать с `800 мВ` сразу на `1081 мВ`, полностью ломая андервольт!
- **Проверка стабильности:** CPU — Cinebench R23 (10 мин) + OCCT CPU (20 мин) + простой/лёгкая нагрузка (нестабильность CO часто всплывает именно в простое); GPU — 3DMark Time Spy Stress Test (≥ 97%). Журнал System: никаких `WHEA-Logger ID 18/19`, `Kernel-Power 41`.
- **Откат:** при любых вылетах/BSOD/WHEA — шаг назад; зафиксировать финальные значения в `AB_LOG.md`.

---

## 11. Защита от «слёта» настроек после обновлений (drift check)

- [check_drift.ps1](../scripts/check_drift.ps1) — read-only. Первый запуск (или `-SaveBaseline`) сохраняет эталон в `%USERPROFILE%\PC_Esports_Baseline.json`: версии драйверов GPU/NIC, все `AdvancedProperty` + RSC + PnP-энергосбережение адаптеров, `Affinity Policy`/MSI на PCI-устройствах, ключевые параметры активной схемы питания, реестр DWM/GameDVR/HAGS/таймеров/мыши, VBS и `bcdedit`-флаги.
- Повторный запуск сравнивает с эталоном и выводит `CHANGED` / `MISSING` / `NEW`. Код выхода: `0` — всё на месте, `1` — есть расхождения, `2` — эталон сохранён.
- Типичные находки после обновлений: новый драйвер Wi-Fi добавил `LowPowerEnable`/`AMSDU*` (`NEW`), сбросил `RoamIndicateTh` (`CHANGED`), чистая установка GPU стёрла `Affinity Policy` (`MISSING`), крупное обновление Windows вернуло значения схемы питания.
- Опционально (с согласия): `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\ExcludeWUDriversInQualityUpdate = 1` — Windows Update перестаёт подменять драйверы (обновления безопасности продолжают приходить). Драйверы после этого обновляются вручную; отмена — в скрипт отката.

---

## 12. Bufferbloat и роутер

- Джиттер и «резиновый» пинг часто возникают не в ПК, а в очередях роутера/провайдера, когда кто-то в сети качает или смотрит видео.
- Тест: Waveform Bufferbloat Test (или аналог). Оценка ниже `A` или прирост задержки под нагрузкой > 30 мс → включить на роутере SQM / Smart Queue / Adaptive QoS (`fq_codel` / `cake`) с лимитом ~90% от реальной скорости канала.
- Это делает пользователь в интерфейсе роутера; агент только рекомендует и помогает интерпретировать результат.

---

## 13. Безопасная ревизия служб, Планировщика задач и фонового ПО

80% лишнего фона на Windows 10/11 создают **не системные службы ОС**, а сторонние апдейтеры, телеметрия и «Связь с телефоном». Любую чистку делать **строго после бэкапа исходных состояний** (`Services_Before.json`, `Tasks_Before.json`, `.reg`) и с генерацией 1-клик скрипта отката (`rollback_services_tasks.ps1`).

- **Безопасно отключать (с согласия пользователя, если функции не нужны):**
  - **Службы:** `DiagTrack` (телеметрия), `WMPNetworkSvc` (DLNA Windows Media Player), `MapsBroker` (оффлайн-карты) → `Disabled`; `Spooler` (если нет принтера) → `Manual`; опционально `SysMain` (Superfetch, на 16 ГБ ОЗУ + NVMe — проверять A/B).
  - **Задачи телеметрии Windows в Планировщике:** `Application Experience\Microsoft Compatibility Appraiser*` + `MareBackup` (`compattelrunner.exe`), `Customer Experience Improvement Program\Consolidator` + `UsbCeip`, `Feedback\Siuf\DmClient*`, `Maps\MapsToastTask`, рекламные задачи `\SoftLanding\*`.
  - **Сторонние апдейтеры и метрики в Планировщике:** `GoogleUserPEH\RunPlatformExperienceHelper_*` (запускается даже при разблокировке экрана `OnUnlock`!), `CorelUpdateHelper*`, `AppleSoftwareUpdate`, `ZoomUpdateTask*`, `Office Performance Monitor` / `Office Feature Updates*` (Word/Excel продолжают работать), `NvDriverUpdateCheckDaily` / `NVIDIA App SelfUpdate` (если включён `ExcludeWUDrivers=1` и драйверы обновляются вручную).
  - **CrossDevice / «Связь с телефоном» (~150–200 МБ RAM в фоне):** если телефон не привязан к ПК — `HKCU\Software\Microsoft\Windows\CurrentVersion\Mobility` (`CrossDeviceEnabled=0`, `OptedIn=0`, `PhoneLinkEnabled=0`), `HKCU\Software\Microsoft\Windows\CurrentVersion\CDP` (`CdpSessionUserAuthzPolicy=0`, `RomeSdkChannelUserAuthzPolicy=0`, `EnableRemoteLaunchToast=0`) и политика `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` (`EnableMmx=0`, `EnableCdp=0`).
- **ЖЁСТКИЙ ЧЁРНЫЙ СПИСОК — НЕ ОТКЛЮЧАТЬ:**
  - Безопасность и сеть: `WinDefend`, `MDCoreSvc`, `WdNisSvc`, `mpssvc` (Firewall), `BFE`, `wuauserv`, `WlanSvc`, `EventLog`, `PlugPlay`.
  - Видео и звук: `NVDisplay.ContainerLocalSystem`, `RtkAudioUniversalService`, `DolbyDAXAPI` (на ASUS часто завязан на SmartAMP динамиков), `AMD External Events Utility` (нужен для работы **AMD FreeSync**!), `AmdPpkgSvc`.
  - Пользовательское ПО и античиты: `GHelper`, `MSIAfterburner`, `PC_Esports_DriftCheck`, VPN/`zapret`, `Xbox/GamingServices` (если нужен Store/Game Pass).

---

## 14. Комфортный баланс: FreeSync/VRR, GPU-упорный Turbo и единый звук

- **Встроенный AMD FreeSync Premium на ноутбуках ASUS ROG 2022 (напр. G713RW):** матрица не имеет аппаратного G-SYNC, поэтому в режиме `Ultimate` VRR на встроенном экране не работает. Если приоритет — максимальная визуальная плавность, а не последние 5–10% пикового FPS: переключить GPU Mode в `Standard` (или `Optimized` для автоусыпления dGPU от батареи) → включить **`AMD FreeSync Premium`** в *AMD Software → ⚙ Настройки → Дисплей* (выключить `Vari-Bright` и `Radeon Boost`) + ограничить кадры на `~235 FPS` (ниже 240 Гц) с `NVIDIA Reflex` (при желании `V-Sync = Вкл` — учесть, что в NVIDIA DRS профиль игры не должен иметь `Force Off`!).
- **GPU-упорный профиль `Turbo` на ноутбуке с общими теплотрубками:** неограниченный `SPL 150W` на CPU отбирает у дискретной RTX `+25W Dynamic Boost` и перегревает СО. Для тяжёлых AAA-игр ограничить CPU на **`SPL 35–40 W / sPPT 45–50 W / fPPT 55–60 W`**, `gpu_boost = +25 W` (максимум), `gpu_temp = 87 °C`, кулер GPU на `100%` к `82 °C` и `gpu_core/gpu_memory = 0/0` (чтобы не сбрасывать кривую андервольта MSI Afterburner).
- **Единый формат звука (`48000 Гц`):** свести все активные устройства воспроизведения и записи на `48000 Гц` (родной стандарт игр и Discord — ноль ресемплинга). На проводных наушниках `24 бит / 48000 Гц`; на встроенных динамиках с SmartAMP, микрофонных массивах и Bluetooth-гарнитурах сначала проверять поддержку `24-bit` через WASAPI (`IAudioClient::IsFormatSupported`) и не форсировать 24-бит туда, где драйвер жёстко поддерживает только `16 бит / 48000 Гц`.

