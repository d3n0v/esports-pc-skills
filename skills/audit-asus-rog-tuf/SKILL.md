---
name: audit-asus-rog-tuf
description: >-
  Строгий read-only аудит любого игрового ноутбука ASUS ROG (Strix, SCAR,
  Zephyrus, Flow) и ASUS TUF Gaming (A14/A15/A16/A17, F15/F16/F17) на Windows 10
  или Windows 11 для киберспорта (Dota 2, CS2, VALORANT, Apex Legends, Fortnite,
  PUBG, Warzone, Overwatch 2 и др.). Проверяет шасси, ОЗУ/SSD, MUX / Optimus /
  Advantage, экран, питание, G-Helper vs Armoury Crate, сеть (MediaTek / Realtek /
  Intel), конфиги установленных игр, DPC/ISR + Interrupt Affinity (с учётом CPPC),
  охлаждение/андервольт и drift check, выдавая отчёт PASS / WARN / FAIL без
  внесения изменений.
---

# Read-only киберспортивный аудит ноутбуков ASUS ROG и ASUS TUF Gaming (Windows 10/11)

Ты — аудитор производительности ноутбуков **ASUS ROG / TUF Gaming** и соревновательных киберспортивных систем. Твоя задача — **проверить текущее состояние ноутбука строго в режиме чтения** и ответить на вопрос: **«Настроен ли этот ноутбук ASUS на максимум стабильного FPS (1% / 0.1% Low), минимальный input lag и стабильную сеть без потерь пакетов?»**

> **Главное правило:** Этот скилл — **строго read-only**. Ничего не меняй в реестре, схемах питания, файлах игр и службах, не перезаписывай эталон `check_drift.ps1`. Только собирай факты, сверяй с инженерной матрицей [asus_rog_tuf_matrix.md](../optimize-asus-rog-tuf/references/asus_rog_tuf_matrix.md) и [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md) и формируй отчёт `PASS / WARN / FAIL`.
> Если после аудита пользователь захочет применить исправления — передай выполнение в [optimize-asus-rog-tuf](../optimize-asus-rog-tuf/SKILL.md) (и **обязательно предложи заменить Armoury Crate на G-Helper с возможностью отказаться**, если установлен Armoury Crate).

---

## Порядок проведения аудита (8 блоков)

Используй готовые read-only скрипты, чтобы собрать максимум фактов за минимум вызовов:
1. [inspect_asus_rog_tuf.ps1](../optimize-asus-rog-tuf/scripts/inspect_asus_rog_tuf.ps1) — платформа ASUS, шасси, MUX/экран, G-Helper vs Armoury Crate, чип сети, установленные игры/античиты, события `WHEA` / троттлинга.
2. [inspect_topology_and_irq.ps1](../optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1) — ОЗУ/диски, скрытые параметры схемы питания, `MSI / Affinity Policy`, точный `USB xHCI` мыши и все `AdvancedProperty` сетевых адаптеров.
3. [check_nvidia_drs.ps1](../optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1) — если в ноутбуке дискретная видеокарта NVIDIA.
4. [analyze_dpc_etl.ps1](../optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1) — 12-секундный замер `DPC/ISR` ядра (если есть права администратора; без прав пометь как `MANUAL CHECK` или проверь свежие `C:\Program Files\LatencyMon\LatMon.Report.*`).
5. [check_drift.ps1](../optimize-windows-esports-pc/scripts/check_drift.ps1) (запускать **БЕЗ** `-SaveBaseline`!) — если существует `%USERPROFILE%\PC_Esports_Baseline.json`.

---

### Блок 1. Шасси ASUS, BIOS, питание от БП, ОЗУ, Pagefile и SSD
**Критерии оценки:**
- **Питание:** Ноутбук работает от комплектного БП (`OnAC = True`), нет событий `Kernel-Processor-Power ID 37` (ограничение частот прошивкой из-за слабого БП / USB-C PD) → `PASS`, иначе → `WARN` / `FAIL`.
- **ОЗУ:** Двухканальный режим (`2` модуля SO-DIMM или распаянный двухканальный/четырёхканальный LPDDR5/LPDDR5X на Zephyrus/Flow), штатная частота, объём ≥ 16 ГБ (для современных игр + фона 32 ГБ — идеал; на распаянных 16 ГБ критичен запас свободной памяти > 9 ГБ перед игрой) → `PASS`; одноканал или ≤ 8 ГБ → `FAIL`.
- **Pagefile:** Включён → `PASS`; отключён при ≤ 16 ГБ ОЗУ → `FAIL`.
- **NVMe SSD:** Свободно ≥ 15% → `PASS`; 10–15% → `WARN`; < 10% → `FAIL`.

### Блок 2. Вывод графики (MUX / Advanced Optimus / Optimus / Advantage), экран, DWM и драйвер GPU
**Критерии оценки:**
- **Режим MUX / GPU:**
  - На моделях ROG/TUF 2022+ активен `dGPU-Only (Ultimate / NVIDIA GPU Only / SmartAccess dGPU)` → `PASS`; активен `Hybrid / Optimus` → `WARN` (потеря 1% Low FPS и лишний input lag).
  - На `MUX-less` моделях 2020–2021 на встроенном экране `Hybrid` — аппаратная норма (`INFO`: подсказать обход Optimus через прямой порт `USB-C DP / HDMI` на внешний монитор).
  - Активен `Eco / iGPU-Only` → `FAIL` для игр.
- **Экран:** Выставлена максимальная нативная частота матрицы (`144 / 165 / 240 / 300 / 360 Гц`), на IPS включён `Overdrive` в G-Helper, на Mini-LED выключен `Multi-Zone` для соревновательных игр → `PASS`; `60 Гц` → `FAIL`.
- **Композитор ОС и профиль GPU:** На Win11 включены `SwapEffectUpgradeEnable=1`, `VRROptimizeEnable=1`, `EnableTransparency=0`, `HAGS=2` (для RTX 30/40/50); корректный профиль игры в NVIDIA DRS (`Shader Cache ≥ 10 ГБ`, `Max Performance`, `VSync Off`, `Low Latency Off` при нативном Reflex) или AMD Adrenalin (`Anti-Lag ON`, `Chill/AFMF OFF`) → `PASS` / `WARN`.

### Блок 3. Схема питания, Windows 10/11, таймеры и античит-совместимость VBS
**Критерии оценки:**
- **Схема питания (AC):** `USB Selective Suspend = 0`, `PCIe ASPM = 0`, `Wi-Fi Power Saving = Max Performance`, `Game Mode = 1` (**особенно строго `FAIL` при выключенном Game Mode на `Ryzen 9 7945HX3D / 9955HX3D`!**) → `PASS`, иначе → `WARN` / `FAIL`.
- **Таймеры и ОС:** Отсутствуют `useplatformclock` / `disabledynamictick` в `bcdedit`; на Windows 11 включён `GlobalTimerResolutionRequests = 1`; отключён фоновый захват `GameDVR_Enabled = 0`; ускорение мыши `0/0/0` → `PASS`, иначе → `WARN`.
- **VBS / HVCI и античиты:** Если обнаружены **VALORANT (`Riot Vanguard`)** или **FACEIT AC** — включённые `TPM 2.0 + Secure Boot + VBS/HVCI` считать **`PASS (Anti-Cheat Required)`** и предупредить не выключать их! Если таких античитов нет — включённый VBS отметить как `INFO` (небольшой резерв CPU FPS по желанию пользователя).

### Блок 4. Экосистема ASUS: G-Helper vs Armoury Crate, аудио-службы и фон
**Критерии оценки:**
- **G-Helper вместо Armoury Crate:** Работает `GHelper.exe` + драйвер `ASUS System Control Interface v3 = OK`, службы `Armoury Crate / Aura / MyASUS` остановлены/удалены, в `config.json`: `aura_mode ≠ AUDIO`, `charge_limit = 60–80`, при запущенном `MSI Afterburner` оффсеты `gpu_core/gpu_memory = 0/0` → `PASS`.
- **Обнаружен Armoury Crate:** Статус **`WARN`** — в отчёте **обязательно предложи** безопасное удаление через официальный `Armoury Crate Uninstall Tool` и переход на **G-Helper** (с правом пользователя отказаться и оставить Armoury Crate).
- **Службы `Nahimic / Sonic Studio / Sonic Radar`, сторонние апдейтеры и тяжёлый фон:** Запущены лишние оверлеи, запись клипов Steam, `NahimicService`, `CrossDeviceService`, телеметрия (`DiagTrack` / `compattelrunner`) или апдейтеры (`GoogleUserPEH`, `Corel`, `Apple`, `Office Feature Updates`) → `WARN` (см. белый/чёрный список раздела 13 [deep_tuning_reference.md](../optimize-windows-esports-pc/references/deep_tuning_reference.md)).

### Блок 5. Сеть (MediaTek / Realtek / Intel Wi-Fi и Ethernet)
**Критерии оценки:**
- Сверь все `AdvancedProperty`, `RSC` и `PnPCapabilities` активного чипа со списком раздела 5 [asus_rog_tuf_matrix.md](../optimize-asus-rog-tuf/references/asus_rog_tuf_matrix.md):
  - На **MediaTek (`MT7921/7922/7925`)** включённый `LowPowerEnable` или `AMSDURx/Tx` → `FAIL` (риск 10–30% потерь пакетов).
  - На **Realtek Wi-Fi (`RTL8852*/8822*`, типично для TUF)** включённый `PowerSavingMode / LeisurePs` или агрессивный роуминг → `FAIL` (периодические спайки пинга до 200–300 мс).
  - На **Intel Wi-Fi (`AX200–BE200`)** включённые `Packet Coalescing` / `Throughput Booster` / `U-APSD` → `WARN`.
  - На **Realtek / Intel Ethernet** включённые `*EEE`, `Green Ethernet`, `PowerSavingMode` → `WARN`.
- Нет отвалов WLAN и ошибок `WHEA-Logger` в журнале `System` → `PASS`. (Для AMD ноутбуков при проблемах с Wi-Fi напомни правило апгрейда: подходит PCIe `Intel AX210`, а **не** CNVi `AX201/AX211`).

### Блок 6. Конфигурация установленных киберспортивных игр
Проверь конфиги и параметры запуска игр, которые нашёл `inspect_asus_rog_tuf.ps1` (сверяйся с разделом 7 [asus_rog_tuf_matrix.md](../optimize-asus-rog-tuf/references/asus_rog_tuf_matrix.md)):
- Чистые параметры запуска (без `-high` и `-threads` в Source / Source 2), `VSync = Off` в игре, `NVIDIA Reflex = On / Boost` (или `AMD Anti-Lag 2`), адекватный бюджет текстур под объём VRAM ноутбука (`4 / 6 / 8+ ГБ`), `RawInputBuffer = ON` в VALORANT, верный `RendererWorkerCount` по физическим P-ядрам в CoD/Warzone → `PASS` / `WARN` / `FAIL`.

### Блок 7. Ядро ОС: DPC / ISR и Interrupt Affinity по архитектуре CPU
**Критерии оценки:**
- Прерывания `dGPU`, точного `USB xHCI` мыши, `Wi-Fi/LAN` и `Audio` уведены с `CPU 0` (`DevicePolicy = 4`) на правильные ядра под конкретный CPU ноутбука (`Single-CCX`, `Zen 5c` на Strix Point, `CCD1` на Dragon Range HX/X3D, `E-ядра + последние P-ядра` на Intel Hybrid) с учётом топ-2 ядер `CPPC`, `NVMe` не тронут (`Policy = 5`), на HDA-аудио с `MSI=0` не форсирован `MSI=1` → `PASS`; всё висит на `CPU 0` → `WARN`.
- Пики `DPC/ISR`: `Interrupt to process latency < 500 µs`, `Highest ISR < 100 µs`, нет драйверов > 1000 µs → `PASS` / `FAIL`.

### Блок 8. Охлаждение, стабильность андервольта и контроль слёта (`drift check`)
**Критерии оценки:**
- За 14 дней `WHEA_Errors = 0` и `Kernel-Power 41 = 0` → `PASS` (если есть `WHEA` при активном андервольте `cpu_uv` / VF — `FAIL`, ослабить андервольт).
- Наличие CSV/скриншота HWiNFO64 без `Thermal Throttling / PROCHOT` → `PASS` (без HWiNFO — `MANUAL CHECK`; учесть тип термоинтерфейса шасси: жидкий металл на ROG vs паста/PTM7950 на TUF).
- `check_drift.ps1`: `PASS: no drift` → `PASS`; найдены расхождения → `WARN`; эталон ещё не создан → `INFO`.

---

## Формат итогового отчёта

1. **Краткий вердикт (1–2 предложения):** модель/шасси ноутбука, готовность к киберспорту сейчас и число критичных проблем (`FAIL` / `WARN`).
2. **Сводная таблица по 8 блокам (`PASS` / `WARN` / `FAIL` / `INFO` / `MANUAL CHECK`).**
3. **Что уже настроено отлично (`PASS`).**
4. **Приоритетный список улучшений (сначала `FAIL`, затем `WARN`)** — с конкретным объяснением влияния на `1% Low FPS`, `input lag` или стабильность пинга. **Если установлен Armoury Crate — отдельным заметным пунктом предложи переход на G-Helper с возможностью отказаться.**
5. **Следующий шаг:** предложи перейти к безопасной пошаговой оптимизации по скиллу `optimize-asus-rog-tuf` (с точкой восстановления, бэкапом и 1-клик откатом).
