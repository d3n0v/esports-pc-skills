# Esports PC Optimization Skills (Windows 10/11)

Набор инженерных агентных скиллов (для **Google Antigravity** и совместимых coding-агентов) для глубокой, безопасной и полностью обратимой диагностики и киберспортивной оптимизации игровых ПК и ноутбуков на Windows 10/11.

> **Принцип работы:** сначала полная read-only диагностика и замеры «ДО», затем бэкап + точка восстановления + 1-клик скрипт отката, затем точечные прозрачные настройки и верификация «ПОСЛЕ» (ETW / LatencyMon / live FPS). Никаких сторонних твик-паков, отключения Defender/Pagefile или вмешательства в античиты (VAC / Vanguard / EAC / BattlEye).

---

## Состав репозитория

| Скилл | Назначение |
| :--- | :--- |
| **[optimize-windows-esports-pc](./skills/optimize-windows-esports-pc/SKILL.md)** | **Универсальный скилл для любого игрового ПК / ноутбука (AMD/Intel, NVIDIA/AMD).** Аудит ядра DPC/ISR (`NT Kernel Logger` + `LatencyMon`), разнос прерываний (`Interrupt Affinity`) по топологии CPU/PCIe/USB-мыши, официальные WHQL-драйверы из Microsoft Update Catalog, скрытые сетевые настройки, Windows 11 DWM/Borderless Window и таймеры, NVIDIA DRS, движок игры и VAC-safe предыгровой лаунчер. |
| **[optimize-rog-g713rw-dota2](./skills/optimize-rog-g713rw-dota2/SKILL.md)** | Специализированная оптимизация **ASUS ROG Strix G17 (G713RW-LL108W)** (Ryzen 7 6800H + RTX 3070 Ti + MUX Ultimate + G-Helper + MT7922 / Realtek 2.5GbE) под Dota 2. |
| **[audit-rog-g713rw-dota2](./skills/audit-rog-g713rw-dota2/SKILL.md)** | Строго **read-only аудит** ROG G713RW (7 блоков, отчёт `PASS / WARN / FAIL` без внесения изменений). |

### Вспомогательные скрипты и справочник (`optimize-windows-esports-pc`)
- **[references/deep_tuning_reference.md](./skills/optimize-windows-esports-pc/references/deep_tuning_reference.md)** — карты раскладки `Interrupt Affinity` под 4C/6C/8C Single-CCX, AMD Dual-CCD (X3D) и Intel Hybrid (P+E), ловушки сетевых драйверов (MediaTek `3.6.x`, Realtek 2.5GbE), NVIDIA DRS, MSI Afterburner, Source 2 и разбор отчётов LatencyMon.
- **[scripts/inspect_topology_and_irq.ps1](./skills/optimize-windows-esports-pc/scripts/inspect_topology_and_irq.ps1)** — локале-независимая диагностика CPU/CPPC, RAM/Pagefile, GPU/ReBAR, скрытых параметров схемы питания, MSI/Affinity PCIe-устройств, трассировка игровой мыши до точного контроллера USB xHCI и всех `AdvancedProperty` физических сетевых адаптеров.
- **[scripts/analyze_dpc_etl.ps1](./skills/optimize-windows-esports-pc/scripts/analyze_dpc_etl.ps1)** — 12-секундный захват `NT Kernel Logger (0x64)` + `tracerpt.exe` + встроенный C#-анализатор точных `MaxDPC` / `MaxISR` по драйверам и по каждому `CPU 0..N`.
- **[scripts/check_nvidia_drs.ps1](./skills/optimize-windows-esports-pc/scripts/check_nvidia_drs.ps1)** — чтение реальных настроек профиля NVIDIA DRS напрямую через `nvapi64.dll`.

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
- *«Проведи глубокую киберспортивную оптимизацию этого ПК по скиллу optimize-windows-esports-pc»*
- или для ROG G713RW: *«Проведи read-only аудит ноутбука по скиллу audit-rog-g713rw-dota2»*

---

## Безопасность
- Перед любыми изменениями создаётся точка восстановления Windows, полный экспорт изменяемых веток реестра/конфигов и скрипт отката `rollback_irq_affinity.ps1`.
- Не отключаются Windows Defender, брандмауэр, Windows Update и файл подкачки.
- Не используются сторонние «оптимизаторы», `bcdedit`-твики таймеров и модификация файлов игр.

## Лицензия
MIT
