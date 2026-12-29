# Esports Optimization Skills for Windows 10/11 & ASUS ROG / TUF Laptops

Набор инженерных агентных скиллов (для **Google Antigravity** и совместимых coding-агентов) для глубокой, безопасной и полностью обратимой диагностики и киберспортивной оптимизации ноутбуков **ASUS ROG / ASUS TUF Gaming** и любых игровых ПК на **Windows 10/11** под соревновательные игры (*Dota 2, CS2, VALORANT, Apex Legends, Fortnite, PUBG, Call of Duty / Warzone, Overwatch 2, Deadlock* и др.).

> **Принцип работы:** сначала полная read-only диагностика и замеры «ДО», затем бэкап + точка восстановления + 1-клик скрипт отката, затем точечные прозрачные настройки и верификация «ПОСЛЕ» (ETW / LatencyMon / live FPS). Никаких сторонних твик-паков, отключения Defender/Pagefile или вмешательства в античиты (VAC / Vanguard / EAC / BattlEye).

---

## Подтверждённые результаты (До / После)

Реальный кейс применения методики на **ASUS ROG Strix G17 (G713RW-LL108W)** — *Ryzen 7 6800H (8C/16T), RTX 3070 Ti Laptop 150W, 2×8 ГБ DDR5-4800, QHD 240 Гц, MediaTek Wi-Fi 6E MT7922, Windows 11 Pro Build 26300*, игра **Dota 2 (2560×1440, Окно без рамки)**:

| Метрика | До оптимизации | После оптимизации | Эффект |
| :--- | :--- | :--- | :--- |
| **FPS в лейте Dota 2** | 160 FPS на старте → **80 FPS** к концу матча | **240 FPS** до ~35-й мин → **160 FPS** на 49-й мин | **≈ ×2 FPS в лейте** |
| **Нагрузка прерываний на `CPU 0`** | `30 799` DPC (`638.2 ms`) + `20 764` ISR (`574.0 ms`) за 15 с; **99.8%** `nvlddmkm.sys` на `CPU 0` | `754` ISR (`6.4 ms`) за 126 с реплея; **`CPU 1–7`: `0` ISR** | **>200×** снижение ISR на `CPU 0` |
| **Interrupt to process latency** | Высокие пики от общего пула прерываний на `CPU 0` | Макс **`275.0 µs`**, среднее **`5.58 µs`** (`LatencyMon`) | Мгновенный отклик мыши и кнопок |
| **Макс. ISR (LatencyMon)** | Забитый `CPU 0` | **`28.28 µs`** (GPU на `CPU 12`, мышь xHCI на `CPU 14` — **`15.6 µs`**) | Чёткий ввод в тимфайтах |
| **Сетевой DPC (Wi-Fi на `CPU 10`)** | Общий поток с GPU и мышью | Макс **`69.9 µs`**, изолирован на отдельном ядре | Нет сетевых микрофризов |

*Замеры «ДО» сняты трассировкой ядра ETW (`NT Kernel Logger`, 15 с); «ПОСЛЕ» — живым 2-минутным прогоном реплея Dota 2 в **LatencyMon** после разноса прерываний (`DevicePolicy = 4`) на ядра `Core 4–7` (`CPU 8 / 10 / 12 / 14`).*

---

## Состав репозитория

| Скилл | Назначение |
| :--- | :--- |
| **[optimize-asus-rog-tuf](./skills/optimize-asus-rog-tuf/SKILL.md)** | **Универсальная оптимизация любого ноутбука ASUS ROG (Strix, SCAR, Zephyrus, Flow) и ASUS TUF Gaming (A14–A17, F15–F17) на Windows 10/11 под все киберспортивные игры.** Автоопределение шасси, MUX / Advanced Optimus / Optimus / AMD Advantage, обязательное предложение миграции **Armoury Crate → G-Helper** (с правом отказа), настройка SPL/PL и андервольта, разнос `Interrupt Affinity` под архитектуру CPU (`Single-CCX`, `Zen5+5c`, `Dragon Range Dual-CCD / X3D`, `Intel Hybrid P+E`), тюнинг Wi-Fi (`MediaTek`, `Realtek RTL8852*`, `Intel`) / LAN, NVIDIA DRS / AMD Adrenalin, профили игр и `drift check`. |
| **[audit-asus-rog-tuf](./skills/audit-asus-rog-tuf/SKILL.md)** | Строго **read-only аудит любого ноутбука ASUS ROG / TUF Gaming** (8 блоков, отчёт `PASS / WARN / FAIL` без внесения изменений). |
| **[optimize-windows-esports-pc](./skills/optimize-windows-esports-pc/SKILL.md)** | **Универсальный скилл для любого игрового ПК / ноутбука (AMD/Intel, NVIDIA/AMD).** Аудит ядра DPC/ISR (`NT Kernel Logger` + `LatencyMon`), разнос прерываний (`Interrupt Affinity`) по топологии CPU/PCIe/USB-мыши, официальные WHQL-драйверы из Microsoft Update Catalog, скрытые сетевые настройки, Windows 11 DWM/Borderless Window и таймеры, NVIDIA DRS, движок игры и VAC-safe предыгровой лаунчер. |
| **[optimize-rog-g713rw-dota2](./skills/optimize-rog-g713rw-dota2/SKILL.md)** | Эталонная специализированная оптимизация **ASUS ROG Strix G17 (G713RW-LL108W)** (Ryzen 7 6800H + RTX 3070 Ti + MUX Ultimate + G-Helper + MT7922 / Realtek 2.5GbE) под Dota 2. |
| **[audit-rog-g713rw-dota2](./skills/audit-rog-g713rw-dota2/SKILL.md)** | Строго **read-only аудит** ROG G713RW под Dota 2 (8 блоков, отчёт `PASS / WARN / FAIL`). |

### Вспомогательные скрипты и справочники
- **[optimize-asus-rog-tuf/references/asus_rog_tuf_matrix.md](./skills/optimize-asus-rog-tuf/references/asus_rog_tuf_matrix.md)** — матрица шасси ROG (Strix, SCAR, Zephyrus, Flow) и TUF Gaming (жидкий металл vs паста/PTM7950, IPS/OLED/Mini-LED), поколений CPU AMD и Intel, 4 схем MUX/Optimus/Advantage, G-Helper vs Armoury Crate, чипов Wi-Fi (включая совместимость M.2 `CNVi` vs `PCIe`), отличий Windows 10 и Windows 11 и профилей всех основных киберспортивных игр / античитов (`VAC`, `Vanguard`, `FACEIT AC`, `EAC`, `BattlEye`, `RICOCHET`).
- **[optimize-asus-rog-tuf/scripts/inspect_asus_rog_tuf.ps1](./skills/optimize-asus-rog-tuf/scripts/inspect_asus_rog_tuf.ps1)** — read-only диагностика платформы ASUS ROG/TUF: модель и класс шасси, режим MUX/Optimus, `G-Helper` (`config.json`, ловушка `aura_mode=AUDIO`, конфликт с Afterburner) vs службы `Armoury Crate / MyASUS / Nahimic`, чипсет сети, автообнаружение установленных киберспортивных игр и проверка `WHEA` / троттлинга прошивки.
- **[references/deep_tuning_reference.md](./skills/optimize-windows-esports-pc/references/deep_tuning_reference.md)** — карты раскладки `Interrupt Affinity` под 4C/6C/8C Single-CCX, AMD Dual-CCD (X3D) и Intel Hybrid (P+E) с учётом рейтинга ядер CPPC, ловушки сетевых драйверов (MediaTek `3.6.x`, Realtek 2.5GbE), NVIDIA DRS, MSI Afterburner, Source 2, разбор отчётов LatencyMon, методика замеров A/B (PresentMon/CapFrameX + HWiNFO), андервольт CPU/GPU на ноутбуках, drift check и bufferbloat.
- **[scripts/inspect_topology_and_irq.ps1](./skills/optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1)** — локале-независимая диагностика CPU/CPPC, RAM/Pagefile, GPU/ReBAR, скрытых параметров схемы питания, MSI/Affinity PCIe-устройств, трассировка игровой мыши до точного контроллера USB xHCI и всех `AdvancedProperty` физических сетевых адаптеров.
- **[scripts/analyze_dpc_etl.ps1](./skills/optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1)** — 12-секундный захват `NT Kernel Logger (0x64)` + `tracerpt.exe` + встроенный C#-анализатор точных `MaxDPC` / `MaxISR` по драйверам и по каждому `CPU 0..N`.
- **[scripts/check_nvidia_drs.ps1](./skills/optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1)** — чтение реальных настроек профиля NVIDIA DRS напрямую через `nvapi64.dll`.
- **[scripts/check_drift.ps1](./skills/optimize-windows-esports-pc/scripts/check_drift.ps1)** — read-only «drift check»: сохраняет эталон настроек (драйверы, `AdvancedProperty` сети, `Affinity Policy`, схема питания, DWM/GameDVR, `bcdedit`) и после обновлений Windows/драйверов показывает, что слетело.

---

## Установка в Antigravity (Windows)

Скопируйте нужные папки из `skills/` в директорию пользовательских скиллов `%USERPROFILE%\.gemini\config\skills\`:

```powershell
git clone https://github.com/d3n0v/esports-pc-skills.git "$env:TEMP\esports-pc-skills"
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.gemini\config\skills" | Out-Null
Copy-Item -Recurse -Force "$env:TEMP\esports-pc-skills\skills\*" "$env:USERPROFILE\.gemini\config\skills\"
```

Если нужен только универсальный скилл для другого ПК — скопируйте только папку `skills\optimize-windows-esports-pc`.

### Как использовать
В новом чате с агентом просто напишите:
- для любого ноутбука ASUS ROG или TUF: *«Оптимизируй мой ноутбук под киберспорт по скиллу optimize-asus-rog-tuf»* (или *«Проведи read-only аудит по скиллу audit-asus-rog-tuf»*)
- для любого другого ПК / ноутбука: *«Проведи глубокую киберспортивную оптимизацию этого ПК по скиллу optimize-windows-esports-pc»*
- для ROG Strix G17 G713RW под Dota 2: *«Проведи аудит / оптимизацию по скиллу audit-rog-g713rw-dota2 / optimize-rog-g713rw-dota2»*

---

## Безопасность
- Перед любыми изменениями создаётся точка восстановления Windows, полный экспорт изменяемых веток реестра/конфигов и скрипт отката `rollback_irq_affinity.ps1`.
- Не отключаются Windows Defender, брандмауэр, Windows Update и файл подкачки.
- Не используются сторонние «оптимизаторы», `bcdedit`-твики таймеров и модификация файлов игр.

## Лицензия
MIT
