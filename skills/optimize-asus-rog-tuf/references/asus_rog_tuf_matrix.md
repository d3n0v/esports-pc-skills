# Инженерная матрица ноутбуков ASUS ROG и ASUS TUF Gaming (Windows 10/11 + Киберспорт)

Справочник платформенных особенностей всей линейки **ASUS ROG** (*Strix G, Strix SCAR, Zephyrus G/M/Duo, Flow X/Z*) и **ASUS TUF Gaming** (*A15/A16/A17 на AMD, F15/F16/F17 и TUF Dash F15 на Intel*), отличий Windows 10 и Windows 11, а также профилей соревновательных игр и античитов.

Общие таблицы ядра NT (`Interrupt Affinity`, `LatencyMon`, `NVIDIA DRS`, `A/B-замеры`, `check_drift.ps1`) находятся в [deep_tuning_reference.md](../../optimize-windows-esports-pc/references/deep_tuning_reference.md).

---

## 1. Линейки шасси ASUS: охлаждение, термоинтерфейс и экраны

| Серия | Заводской термоинтерфейс | Тепловой пакет и СО | Экраны и нюансы матриц | Важные ограничения |
| :--- | :--- | :--- | :--- | :--- |
| **ROG Strix G15/G16/G17/G18** и **Strix SCAR 15/16/17/18** | **Жидкий металл** (Conductonaut) на CPU, на SCAR часто и на GPU | Толстое шасси, высокий TGP (115–175 W), испарительная камера / 3 вентилятора на G16/G18/SCAR | IPS 144–360 Гц или **Mini-LED Nebula HDR** (240 Гц) | **Не рекомендовать самостоятельную замену ЖМ** (риск протечки на SMD). На Mini-LED в киберспорте выключать `Multi-Zone` (локальное затемнение добавляет задержку!) |
| **ROG Zephyrus G14 / G16 / M16** | Жидкий металл на CPU (с 2021+) или фазовый переход на младших SKU | Тонкий корпус, ограниченный общий бюджет СО (GPU 65–125 W), горячая зона над клавиатурой | IPS Nebula 165/240 Гц, Mini-LED или **OLED 240 Гц (2024+)** | На **OLED 240 Гц**: отклик уже `0.2 мс` (LCD `Overdrive` не нужен); при мерцании VRR в меню (OLED VRR flicker) стабилизировать фреймтайм или тестировать фиксированные 240 Гц. Память на 2024+ часто **распаяна (LPDDR5X)** — апгрейд невозможен, критично беречь свободную RAM! |
| **ROG Flow X13 / X16 / Z13** | Жидкий металл | Ультракомпакт / планшет (35–65 W CPU+GPU без XG Mobile) | IPS/Nebula 120–240 Гц, сенсорный экран | Аккуратные лимиты SPL (25–35 W), проверять троттлинг VRM и работу с док-станцией **ROG XG Mobile** |
| **ASUS TUF Gaming A15 / A16 / A17** (AMD) и **F15 / F16 / F17** (Intel) | Стандартная термопаста (на новых партиях встречается фазовый переход) | Общие теплотрубки CPU+GPU, средний бюджет СО, пластик/алюминий | IPS 144 / 165 / 240 Гц (на базовых 144 Гц матрицах медленный GtG → **обязательно включать `Overdrive`** в G-Helper) | В отличие от ROG с ЖМ, на TUF через 1.5–2 года при деградации пасты безопасен переход на **Honeywell PTM7950** (фазовый переход, не вытекает и не проводит ток). В играх CPU-bound критичен андервольт GPU, чтобы не греть CPU через общую трубку |

---

## 2. Поколения CPU в ROG и TUF: лимиты мощности, андервольт и Interrupt Affinity

Перед выбором лимитов и раскладки `Interrupt Affinity` определи точный класс процессора:

### 2.1. AMD Ryzen Single-CCX Mobile (`4000H / 5000H / 6000H / 7035HS / 7040HS / 8040HS`)
- Типичные представители: `Ryzen 7 4800H`, `5800H`, `6800H`, `7735HS`, `7840HS`, `8845HS`, `Ryzen 9 5900HX`, `6900HX`, `7940HS`, `8945HS`.
- **Лимиты в G-Helper (ориентир от сети под игры, корректировать по HWiNFO):**
  - Толстые Strix / TUF 16–17": `SPL 50–65 W` / `sPPT 65–80 W` / `fPPT 80–95 W`, Temp Limit `88–92 °C`.
  - Тонкие Zephyrus / Flow / TUF Dash: `SPL 30–45 W` / `sPPT 45–55 W` / `fPPT 55–65 W`, Temp Limit `85–90 °C`.
- **Андервольт (Curve Optimizer в G-Helper):** поддерживается на `Ryzen 9 5900HX/5980HX`, большинстве `6000H/HS/HX`, `7040HS`, `8040HS` (на заблокированных `5600H/5800H/7735HS` ползунок может не применяться прошивкой — проверять по эффективным частотам при фиксированном PPT). Старт `-10`, шаг `-5`, обычно стабильно `-15…-20`.
- **Interrupt Affinity:** 8C/16T (или 6C/12T) — освобождаем `Core 0..3` (и топ-2 ядра по `CPPC`), разносим Audio, NIC, GPU и USB xHCI мыши по оставшимся чётным потокам (`CPU 8, 10, 12, 14`).

### 2.2. AMD Ryzen AI 300 («Strix Point», гибрид `Zen 5 + Zen 5c`, напр. `Ryzen AI 9 HX 370` в Zephyrus G16 / TUF A14/A16)
- **Архитектурный нюанс:** 12 ядер / 24 потока = **4 больших ядра `Zen 5`** (высокий буст и кэш, первые потоки) + **8 компактных ядер `Zen 5c`** (ниже пиковая частота).
- **Interrupt Affinity:** **никогда** не вешать прерывания на 4 больших ядра `Zen 5` (`Core 0..3`, `CPU 0..7`)! Все прерывания (`Audio`, `Wi-Fi/LAN`, `dGPU`, `xHCI мыши`) уводить на чётные потоки ядер `Zen 5c` (`Core 8..11` → `CPU 16, 18, 20, 22`).

### 2.3. AMD «Dragon Range» Dual-CCD (`Ryzen 9 7845HX / 7940HX / 7945HX / 7945HX3D / 9955HX3D` в ROG Strix G17 / SCAR 17)
- **Архитектурный нюанс:** десктопный кристалл из **2 CCD** (12C/24T или 16C/32T) с высокой межкристальной задержкой. На **`7945HX3D` / `9955HX3D`** `CCD0` оснащён **3D V-Cache**, а `CCD1` — высокочастотный.
- **Критично для X3D:** должны быть **включены** `Game Mode = 1`, актуальный **AMD Chipset Driver** (`AMD 3D V-Cache Performance Optimizer` + `AMD Provisioning Packages`) и обновлённый **Xbox Game Bar** (паркует `CCD1` в играх!).
- **Interrupt Affinity:** весь **`CCD0`** (`Core 0..7`, `CPU 0..15`) остаётся абсолютно чистым от аппаратных прерываний под игру; `Audio`, `NIC`, `GPU` и `xHCI мыши` разносятся по чётным потокам последних ядер **`CCD1`** (`Core 12..15` → `CPU 24, 26, 28, 30` на 16C; `Core 8..11` → `CPU 16, 18, 20, 22` на 12C).
- **Холостой ход:** Dragon Range потребляет заметно больше в простое (IOD) — `High Performance` включать строго на время игры.

### 2.4. Intel Core Mobile (`10th–14th Gen H / HX`, `Core Ultra Series 1 & 2 H / HX`)
- Типичные модели: TUF F15/F16/F17 (`i5-11400H`, `i7-12700H`, `i7-13620H`, `i7-14650HX`), ROG Strix G16/G18/SCAR (`i9-13980HX`, `i9-14900HX`, `Core Ultra 9 185H / 275HX`), Zephyrus M16/G16.
- **Андервольт и лимиты:**
  - Серии **H / P / U** (`12700H`, `13620H`, `185H`): андервольт заблокирован (`Undervolt Protection` / Plundervolt). Управлять нагревом через **PL1 / PL2** в G-Helper (например, `PL1 45–65 W / PL2 65–85 W` в играх, чтобы CPU не отбирал питание и теплопакет у GPU и не бился в `PROCHOT 95–100 °C`).
  - Серия **HX** (`13980HX`, `14900HX`, `14650HX`): в BIOS ASUS часто доступен базовый андервольт (`Voltage Offset` до `-30…-80 mV`); при разблокировке проверять отсутствие `WHEA-Logger` и нестабильности в простое. Обновить **BIOS** до актуального микрокода Intel (`0x12B+` для 13/14th Gen HX — защита от деградации высоких напряжений!).
- **Interrupt Affinity на гибридных Intel (P + E ядра):**
  - В начале нумерации идут P-ядра (по 2 потока при HT, или по 1 потоку на Core Ultra 200 Arrow Lake без HT), в конце — E-ядра (по 1 потоку).
  - Первые P-ядра (`Core 0..P-3`) — чистые под игру.
  - `Audio` и `Wi-Fi/LAN` — на отдельные **E-ядра**.
  - `dGPU` и `xHCI мыши` — на чётные потоки **двух последних P-ядер** (`P-2` и `P-1`), т.к. на некоторых E-ядрах пиковая задержка ISR под высокой частотой опроса мыши выше.

---

## 3. Четыре схемы вывода изображения в ноутбуках ASUS (MUX / Optimus / Advantage)

Всегда определяй, какая схема стоит в конкретной модели (через `inspect_asus_rog_tuf.ps1` и G-Helper):

1. **Аппаратный MUX Switch (`Ultimate` в G-Helper):** есть почти во всех **ROG 2022+** и **TUF Gaming 2022+** (`FA507/FX507` и новее). Требует перезагрузки; внутренний экран подключается напрямую к dGPU, iGPU отключается → **лучший 1% Low FPS и минимальный input lag** для киберспорта.
2. **NVIDIA Advanced Optimus (`DDS` / `Автоматический выбор` в Панели NVIDIA):** **ROG и TUF 2023+**. Позволяет переключать экран на dGPU без перезагрузки (`Standard` в G-Helper + `NVIDIA GPU Only` в Панели NVIDIA). *Ловушка:* динамическое переключение в момент запуска игры иногда вызывает секундный фриз, сброс масштабирования, отвал HDR или баг яркости — для рейтинговых игр надёжнее фиксировать `Ultimate` либо заранее переключать `Только GPU NVIDIA` до старта игры.
3. **MUX-less Optimus (без MUX):** модели **2020–2021** (`ROG Strix G512/G513/G713 2021`, `TUF FA506/FX506`, ранние `Zephyrus G14/G15`). Внутренний экран физически распаян на iGPU:
   - На внутреннем экране: обязательно **двухканальная ОЗУ** (пропускная способность iGPU режет FPS при копировании кадра!), **Windows 11 Flip Model** (`SwapEffectUpgradeEnable=1`) + `EnableTransparency=0` + актуальный драйвер iGPU AMD/Intel.
   - **Полный обход Optimus через внешний монитор:** подключить монитор к порту **USB-C (DisplayPort Alt-Mode)** или **HDMI**, который разведён напрямую на dGPU (проверяется в *Панель NVIDIA → Настройка Surround, PhysX* — порт нарисован над блоком `RTX ...`), и выставить в Windows **«Показать только на 2»**. Это даёт прирост как у аппаратного MUX (+15–30% в CPU-bound киберспорте)!
4. **AMD Advantage Edition (`ROG Strix G15 AE G513QY`, `TUF Gaming A16 Advantage FA617` с Radeon RX 6800M / 7600S / 7700S):**
   - Нет NVIDIA DRS (`check_nvidia_drs.ps1` пропускать).
   - На новых A16 есть MUX / **AMD SmartAccess Graphics** (переключать в dGPU/Ultimate через G-Helper); на G513QY (2021) MUX нет → максимальный FPS через USB-C DP на внешний экран + двуранговая/быстрая ОЗУ x8.
   - В **AMD Software: Adrenalin Edition**: включить **Radeon Anti-Lag** (или **Anti-Lag 2** в CS2/Dota 2), **выключить** `Radeon Chill`, `Radeon Boost`, `Enhanced Sync`, `Frame Generation (AFMF)` (добавляет задержку кадра!), `Surface Format Optimization = Вкл`, `FreeSync Premium` по предпочтению.

---

## 4. G-Helper на ROG и TUF: обязательное предложение замены Armoury Crate

**G-Helper** одинаково поддерживает всю линейку **ROG** и **TUF Gaming** — ему нужен только официальный драйвер **`ASUS System Control Interface v3`** (`Armoury Crate`, `Aura Creator`, `ASUS Framework` и `MyASUS` для работы профилей, MUX, вентиляторов, лимитов заряда и подсветки не нужны).

- **Правило агента:** если на ноутбуке обнаружен установленный или запущенный **Armoury Crate**, **ВСЕГДА явно предлагай** пользователю удалить Armoury Crate и перейти на **G-Helper** (объясняя выгоду: минус 10–15 фоновых служб и процессов, минус постоянный WMI/EC-опрос и DPC-пики, минус 400–800 МБ ОЗУ в фоне, удобный контроль SPL/PL, кривых вентиляторов, андервольта и лимита батареи в одном лёгком `.exe` ~5 МБ), **обязательно оставляя пользователю возможность отказаться**.
- **Безопасная миграция с Armoury Crate → G-Helper (при согласии пользователя):**
  1. Скачать с официального сайта поддержки ASUS **Armoury Crate Uninstall Tool** (не удалять просто через «Установку и удаление программ» — останутся хвосты служб `LightingService`, `ROG Live Service`, `ArmourySocketServer`).
  2. Запустить деинсталлятор, дождаться завершения и **перезагрузить ноутбук**.
  3. Проверить в Диспетчере устройств наличие **`ASUS System Control Interface v3`** (`Status = OK`).
  4. Скачать официальный релиз **G-Helper** с GitHub (`github.com/seerge/g-helper/releases`), распаковать в постоянную папку (например, `C:\Program Files\GHelper\` или `%LOCALAPPDATA%\GHelper\`), включить `Run on Startup`.
  5. В G-Helper открыть `Extra` → нажать **`Stop ASUS Services`** (останавливает лишние фоновые службы ASUS/MyASUS, сохраняя работу хоткеев и управления питанием).
- **Если пользователь отказался удалять Armoury Crate (fallback-режим):**
  - Не удалять и не ломать службы `ArmouryCrateService`, чтобы не отвалилось переключение MUX и профилей!
  - Внутри Armoury Crate отключить: фоновые промо-уведомления, запись/оверлеи, `GameVisual` (если искажает гамму/добавляет постобработку), синхронизацию `Aura Sync` в режиме `Music/Audio` и автозапуск `Aura Wallpaper` / `Virtual Pet`.
- **Чек-лист `%APPDATA%\GHelper\config.json`:**
  - `performance_1` (от сети) = игровой или кастомный профиль; `performance_0` (от батареи) = `Silent` (`0` или `2`), режим GPU `Eco` / `Optimized` от батареи.
  - `aura_mode`: **НЕ `AUDIO` / `Music`** (держит постоянный `WASAPI loopback` и мешает звуковому стеку); на моделях с **AniMe Matrix** или **Slash Lighting** отключать сложные анимации на время игры.
  - `charge_limit`: `60` или `80` (бережет аккумулятор при постоянной игре от родного БП).
  - `overdrive`: `1` (на IPS-матрицах 144/165/240/300/360 Гц снижает время отклика пикселя; на OLED 2024+ не требуется).
  - **Конфликт с MSI Afterburner:** если пользователь держит кривую андервольта VF в MSI Afterburner, в G-Helper оффсеты **`GPU Core Clock Offset = 0`** и **`GPU Memory Offset = 0`**, иначе любое переключение профиля G-Helper сбросит кривую Afterburner! В самом Afterburner отключить опрос датчиков `Power` / `Power %`.
  - **Блок питания:** играть **строго от комплектного БП (180–330 W)**, а не от USB-C Power Delivery (100/140 W): на большинстве ROG/TUF порт USB-C PD не имеет прямого байпаса мимо батареи под пиками 150+ W — ноутбук режет TGP и циклирует заряд-разряд аккумулятора!
- **Аудио-ПО ASUS (`Sonic Studio 3`, `Sonic Radar`, `Nahimic` служба `A-Volute`):** известный источник DPC-пиков, конфликтов с оверлеями и предупреждений античитов — при согласии пользователя отключать автозапуск службы `NahimicService`.

---

## 5. Сетевые контроллеры ноутбуков ROG и TUF (Wi-Fi и LAN)

1. **MediaTek MT7921 (`DEV_7961`) / MT7922 (`DEV_0616` / RZ616) / MT7925** *(очень частые на ROG Strix/Zephyrus и TUF A15/A16)*:
   - Обновить подписанным `.cab` из Microsoft Update Catalog строго по `SUBSYS`.
   - **Сразу после установки** выключить новые дефолты энергосбережения: `LowPowerEnable = 0`, `AMSDURx = 0`, `AMSDUTx = 0`, `UAPSDSupport = 0`, `PreferredBand = 5GHz/6GHz`, `RoamIndicateTh = Lowest`, `TxPowerLevel = Highest`, `Disable-NetAdapterRsc`, `PnPCapabilities = 24`.
2. **Realtek RTL8852AE / RTL8852BE / RTL8852CE / RTL8822CE** *(массово ставятся в **ASUS TUF Gaming**)*:
   - Главная причина фризов и пинга `40 → 300 мс` каждые 30–60 секунд на TUF!
   - Обновить WHQL-драйвером из MS Update Catalog и отключить в `Get-NetAdapterAdvancedProperty`: `PowerSavingMode` / `LeisurePs` / `FwIPS` = `0 (Disabled)`, `Roaming Sensitivity / RoamAggressiveness = Disabled / Lowest`, `WakeOnMagicPacket = Disabled`, `WakeOnPattern = Disabled`, `BeamCap` оставить, `EnableAdaptivity = Disabled` (если доступно), `PreferredBand = 5GHz`, `Disable-NetAdapterRsc`, `PnPCapabilities = 24`.
3. **Intel Wi-Fi 6/6E/7 (`AX200 / AX201 / AX210 / AX211 / BE200`)**:
   - `MIMO Power Save Mode = No SMPS`, `U-APSD Support = Disabled`, `Packet Coalescing = Disabled`, `Throughput Booster = Disabled` (вызывает джиттер!), `Roaming Aggressiveness = 1. Lowest`, `Preferred Band = Prefer 5GHz / 6GHz`, `Transmit Power = 5. Highest`, `PnPCapabilities = 24`, `RSC = Disabled`.
   - **ВАЖНОЕ ПРАВИЛО АПГРЕЙДА M.2 WI-FI НА ASUS:**
     - Карты **Intel `AX201`, `AX211`, `BE201`** используют интерфейс **CNVi2/CNVio3** и работают **ТОЛЬКО на ноутбуках Intel** (и только совместимых поколений). В ноутбуке на AMD (`TUF A15/A16`, `ROG Strix G15/G17 AMD`) они вообще не определятся!
     - Для любого ноутбука **AMD** (и как универсальный вариант на Intel) подходит стандартный PCIe M.2 2230 модуль **`Intel AX210`**! На `Intel BE200` на ряде плат AMD Ryzen наблюдаются проблемы совместимости BIOS — для AMD рекомендовать именно проверенный **`AX210`** (или `Qualcomm QCNCM865` для Wi-Fi 7).
4. **Проводной Ethernet (`Realtek 1GbE DEV_8168` на младших TUF, `Realtek 2.5GbE DEV_8125` на ROG и старших TUF, `Intel I225/I226`):**
   - Отключить `*EEE = 0`, `AdvancedEEE = 0`, `EnableGreenEthernet = 0`, `PowerSavingMode = 0`, `GigaLite = 0`, все `WakeOn* = 0`, `PnPCapabilities = 24`.

---

## 6. Отличия настройки Windows 10 и Windows 11 на ноутбуках ASUS

| Параметр | Windows 11 (22H2 / 23H2 / 24H2+) | Windows 10 (22H2) |
| :--- | :--- | :--- |
| **Оконный Flip Model + VRR** | Включить `DirectXUserGlobalSettings`: `SwapEffectUpgradeEnable=1;VRROptimizeEnable=1;AutoHDREnable=0;` + `EnableTransparency=0` — **Borderless Window** почти равен Exclusive Fullscreen | На Win10 `SwapEffectUpgradeEnable` отсутствует — для минимального input lag предпочтительнее **Exclusive Fullscreen** (с включённым FSO для DX11 Flip) + `EnableTransparency=0` |
| **Системный таймер** | `GlobalTimerResolutionRequests = 1` в `Session Manager\kernel` обязателен (в Win11 `timeBeginPeriod` стал локальным на процесс) | В Win10 разрешение таймера уже глобальное по умолчанию (ключ не мешает, но критичен именно на Win11). На обеих ОС: **чистый `bcdedit`** без `useplatformclock`/`disabledynamictick` |
| **Гибридные CPU / X3D** | Полная поддержка Intel Thread Director (P+E), Strix Point (Zen 5 + 5c) и AMD CPPC2 | На Intel 12th–14th Gen (TUF F15 / Strix G16) планировщик Win10 хуже различает P и E ядра — для гибридных Intel предпочтительна Win11 |
| **HAGS (`HwSchMode = 2`)** | Рекомендуется **ВКЛ** для RTX 30/40/50 (обязателен для DLSS 3 Frame Gen, снижает CPU-оверхед в DX12) | На RTX 20/GTX 16 (старые TUF FX505 / ROG G531) тестировать A/B — иногда на GTX 1650/1660 Ti (4–6 ГБ VRAM) стабильнее `HwSchMode = 1` |

---

## 7. Профили соревновательных игр и совместимость с античитами

> **Железное правило античитов (`VAC`, `Riot Vanguard`, `FACEIT AC`, `Easy Anti-Cheat`, `BattlEye`, `RICOCHET`):** никогда не модифицировать файлы игры, не инжектировать DLL, не менять память/приоритет защищённого процесса сторонними утилитами и **не выключать `TPM 2.0` / `Secure Boot`**!

### 7.1. Riot Vanguard / FACEIT AC (`VALORANT`, `League of Legends`, `CS2 FACEIT`)
- **Критично перед отключением VBS / HVCI (Memory Integrity):** на Windows 11 античиты **Riot Vanguard** и **FACEIT AC** требуют **TPM 2.0 + Secure Boot**, а на части аккаунтов/регионов также требуют включённых **IOMMU / HVCI (Core Isolation)** (`VAN9001 / VAN9003 / HVCI enabled required`). Если пользователь играет в Valorant или на FACEIT — **НЕ предлагать отключение VBS/HVCI** (либо предупредить, что клиент потребует включить обратно)!
- **Настройки Valorant:** `RawInputBuffer = ON` (**обязательно** для мышей ≥ 1000 Гц — убирает просадки при резких фликах!), `Multithreaded Rendering = ON`, `NVIDIA Reflex = On + Boost`, `VSync = Off`, все качества на `Low`, `Material/UI` на `Low`.

### 7.2. Source 2 (`Counter-Strike 2`, `Dota 2`, `Deadlock`)
- **Параметры запуска Steam:** чистые (`-novid -nojoy`, для Dota 2 `-dx11 -novid`), **без** `-high` и `-threads`!
- **CS2:** `NVIDIA Reflex = Enabled + Boost` (или `AMD Anti-Lag 2` на Radeon), `MSAA = None / 2x CMAA2` (или `2x MSAA` на RTX 3070+/4070+), `Global Shadow Quality = High` (соревновательная видимость теней!) / `Dynamic Shadows = All`, `Ambient Occlusion = Medium/Disabled`, `Particle Detail = Low`, `Shader Detail = Low`, `FidelityFX Super Resolution = Disabled (Highest Quality)`. Для идеальной плавности на экране 240/300 Гц с G-SYNC: `G-SYNC ON + NVCP VSync ON + In-game VSync OFF + Reflex ON` (автолимит ~225/280 FPS без тиринга и с минимальной задержкой) либо `VSync OFF + Reflex Boost + fps_max 0/400`. Включить телеметрию джиттера сети в настройках CS2 для контроля 0% потерь.
- **Dota 2:** `DX11`, `NVIDIA Reflex = On / Boost`, `Compute Shaders = ON`, тени/вода/ветер/трава/AO — Выкл. В `machine_convars.vcfg`: `dota_hide_frontpage_video "true"`, `enable_boneflex "false"`, `cl_ragdoll_limit "0"`, `cl_joystick_enabled "false"`, `panorama_joystick_enabled "false"`, `engine_low_latency_sleep_after_client_tick "true"`. На ноутбуках при упоре в температуру в лейте сравнить `fps_max 237/240` против `fps_max 0`.

### 7.3. Apex Legends (Source 1 Modified + EAC)
- Движок Source в Apex начинает статтерить выше ~290–300 FPS: задать лимит `+fps_max 237` (для 240 Гц G-SYNC) или `+fps_max 190/240` (без `-high` и `-threads`).
- **Бюджет стриминга текстур под VRAM ноутбука (критично для TUF RTX 3050 / 4050 с 4–6 ГБ VRAM!):** `4 ГБ VRAM` → `Very Low / Low (2–3 GB)`; `6 ГБ VRAM` → `Medium (3–4 GB)`; `8+ ГБ VRAM` → `High (6 GB)`. Переполнение VRAM на ноутбуке вызывает резкие просадки 1% Low из-за свопа по шине PCIe x8!
- `NVIDIA Reflex = Enabled + Boost`, `Spot Shadows = Disabled`, `Dynamic Spot Shadows = Disabled`, `Volumetric Lighting = Disabled`.

### 7.4. Unreal Engine 4/5 (`Fortnite`, `PUBG`, `Marvel Rivals`, `THE FINALS`)
- **Шейдерный кэш:** в глобальном профиле NVIDIA обязательно `Shader Cache Size = 10 GB` (после обновления драйвера первые 1–2 матча UE5 компилирует шейдеры — предупредить пользователя не судить по первой минуте первого матча!).
- **Fortnite:** `Rendering Mode = Performance - Lower Graphical Fidelity` (или `DirectX 12` с `Low` + `NVIDIA Reflex On + Boost`, `Nanite/Lumen = Off`, `3D Resolution = 100%`). Отключить запись повторов (`Record Replays = Off` — заметно разгружает CPU в эндгейме!).
- **PUBG:** `DirectX 11 Enhanced` (самый стабильный CPU-фреймтайм в дымах/городах; сравнить с DX12 только на новых CPU), `Render Scale = 100`, `Effects/Foliage/Shadows/Post-Processing = Very Low`, `Textures/View Distance = Low/Medium` (по объёму VRAM).

### 7.5. Call of Duty / Warzone (RICOCHET) и Overwatch 2
- **Call of Duty / Warzone:**
  - В конфиге `Documents\Call of Duty\players\options.*.cod*` параметр **`RendererWorkerCount`** выставить равным числу **физических P-ядер** (или `Cores - 1` на однородном Ryzen 8C → `7` или `8`; на Intel 6P+8E → `6`, а не `14`/`20`!).
  - **`VRAM Scale Target` = `70–80`** (на ноутбучных 4–8 ГБ VRAM значение `90` приводит к статтерам).
  - `NVIDIA Reflex = On + Boost`, `On-Demand Texture Streaming = Minimal / Off`.
- **Overwatch 2:** `NVIDIA Reflex = Enabled + Boost`, `Reduce Buffering = ON` (если Reflex недоступен), `Dynamic Render Scale = OFF`, `Render Scale = 100%`, тени/отражения/туман — `Low/Off`.
