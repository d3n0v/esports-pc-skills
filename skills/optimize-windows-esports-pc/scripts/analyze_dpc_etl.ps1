param(
    [int]$DurationSec = 12,
    [string]$OutDir = "$env:TEMP\pc_dpc_trace"
)
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Output "ERROR: This script requires Administrator privileges to capture Windows Kernel Trace (NT Kernel Logger)."
    exit 1
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$etlPath = Join-Path $OutDir "dpc_trace.etl"
$csvPath = Join-Path $OutDir "dpc_trace.csv"

& logman stop "NT Kernel Logger" -ets 2>&1 | Out-Null
if (Test-Path $etlPath) { Remove-Item $etlPath -Force -ErrorAction SilentlyContinue }
if (Test-Path $csvPath) { Remove-Item $csvPath -Force -ErrorAction SilentlyContinue }

Write-Output "Starting ${DurationSec}s NT Kernel Logger (ImageLoad + DPC + ISR, mask 0x64)..."
& logman start "NT Kernel Logger" -p "Windows Kernel Trace" 0x64 -nb 64 128 -bs 128 -o $etlPath -ets | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Output "ERROR: Failed to start NT Kernel Logger (exit=$LASTEXITCODE)."
    exit 1
}

# Light network activity during trace so NIC fires real interrupts/DPCs
$gw = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
if ($gw) {
    & ping -n $DurationSec -l 1000 $gw | Out-Null
} else {
    Start-Sleep -Seconds $DurationSec
}

& logman stop "NT Kernel Logger" -ets | Out-Null
Write-Output "Captured ETL: $((Get-Item $etlPath).Length) bytes. Decoding via tracerpt.exe..."
& tracerpt $etlPath -o $csvPath -of CSV -y | Out-Null
if (-not (Test-Path $csvPath)) {
    Write-Output "ERROR: tracerpt failed to produce CSV."
    exit 1
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Globalization;

public class UniversalDpcAnalyzer {
    struct Mod { public ulong Base; public ulong End; public string Name; }
    class DrvStat {
        public string Name;
        public long DpcCount, IsrCount;
        public double MaxDpcUs, MaxIsrUs, TotalDpcUs, TotalIsrUs;
        public long[] CpuHits = new long[128];
    }

    static ulong ParseHexOrDec(string s) {
        s = s.Trim();
        if (s.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) {
            ulong v; if (ulong.TryParse(s.Substring(2), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out v)) return v;
        }
        ulong v2; ulong.TryParse(s, out v2); return v2;
    }

    public static string Run(string csvPath, int cpuCount) {
        var mods = new List<Mod>();
        var stats = new Dictionary<string, DrvStat>(StringComparer.OrdinalIgnoreCase);
        long[] cpuDpc = new long[128], cpuIsr = new long[128];
        double[] cpuDpcUs = new double[128], cpuIsrUs = new double[128];

        using (var sr = new StreamReader(csvPath)) {
            sr.ReadLine();
            string line;
            while ((line = sr.ReadLine()) != null) {
                int c0 = line.IndexOf(',');
                if (c0 < 0 || !line.Substring(0, c0).Trim().Equals("Image", StringComparison.OrdinalIgnoreCase)) continue;
                var cols = line.Split(',');
                if (cols.Length < 22) continue;
                ulong ib = ParseHexOrDec(cols[19]);
                ulong isz = ParseHexOrDec(cols[20]);
                string rawFn = cols[cols.Length - 1].Trim().Trim('"');
                if (ib > 0xFFFF000000000000UL && isz > 0 && rawFn.Length > 0) {
                    mods.Add(new Mod { Base = ib, End = ib + isz, Name = Path.GetFileName(rawFn) });
                }
            }
        }
        mods.Sort((a, b) => a.Base.CompareTo(b.Base));

        Func<ulong, string> resolve = (addr) => {
            int lo = 0, hi = mods.Count - 1;
            while (lo <= hi) {
                int mid = (lo + hi) >> 1;
                if (addr < mods[mid].Base) hi = mid - 1;
                else if (addr >= mods[mid].End) lo = mid + 1;
                else return mods[mid].Name;
            }
            return string.Format("0x{0:X}", addr);
        };

        long totalDpc = 0, totalIsr = 0;
        using (var sr = new StreamReader(csvPath)) {
            sr.ReadLine();
            string line;
            while ((line = sr.ReadLine()) != null) {
                int c0 = line.IndexOf(',');
                if (c0 < 0 || !line.Substring(0, c0).Trim().Equals("PerfInfo", StringComparison.OrdinalIgnoreCase)) continue;
                var cols = line.Split(',');
                if (cols.Length < 21) continue;
                string typ = cols[1].Trim();
                bool isDpc = typ.IndexOf("DPC", StringComparison.OrdinalIgnoreCase) >= 0;
                bool isIsr = typ.IndexOf("ISR", StringComparison.OrdinalIgnoreCase) >= 0;
                if (!isDpc && !isIsr) continue;

                int cpu = 0; int.TryParse(cols[11].Trim(), out cpu);
                long clk = 0; long.TryParse(cols[16].Trim(), out clk);
                long init = (long)ParseHexOrDec(cols[19]);
                ulong rtn = ParseHexOrDec(cols[20]);

                double durUs = (clk > init && init > 0) ? (clk - init) / 10.0 : 0.0;
                if (durUs < 0 || durUs > 1000000) durUs = 0;

                string drv = resolve(rtn);
                DrvStat st;
                if (!stats.TryGetValue(drv, out st)) { st = new DrvStat { Name = drv }; stats[drv] = st; }
                if (cpu >= 0 && cpu < 128) {
                    st.CpuHits[cpu]++;
                    if (isDpc) { cpuDpc[cpu]++; cpuDpcUs[cpu] += durUs; }
                    else       { cpuIsr[cpu]++; cpuIsrUs[cpu] += durUs; }
                }
                if (isDpc) {
                    totalDpc++; st.DpcCount++; st.TotalDpcUs += durUs;
                    if (durUs > st.MaxDpcUs) st.MaxDpcUs = durUs;
                } else {
                    totalIsr++; st.IsrCount++; st.TotalIsrUs += durUs;
                    if (durUs > st.MaxIsrUs) st.MaxIsrUs = durUs;
                }
            }
        }

        var sb = new System.Text.StringBuilder();
        sb.AppendLine(string.Format("Modules={0} | Total DPC={1} | Total ISR={2}", mods.Count, totalDpc, totalIsr));
        sb.AppendLine("\n=== PER-CPU DPC & ISR DISTRIBUTION ===");
        int maxC = Math.Min(cpuCount, 128);
        for (int c = 0; c < maxC; c++) {
            sb.AppendLine(string.Format("  CPU {0,2}: DPC={1,6} ({2,8:F1} ms) | ISR={3,6} ({4,7:F2} ms)",
                c, cpuDpc[c], cpuDpcUs[c]/1000.0, cpuIsr[c], cpuIsrUs[c]/1000.0));
        }

        var list = new List<DrvStat>(stats.Values);
        list.Sort((a, b) => Math.Max(b.MaxDpcUs, b.MaxIsrUs).CompareTo(Math.Max(a.MaxDpcUs, a.MaxIsrUs)));
        sb.AppendLine("\n=== TOP 18 DRIVERS BY MAX DPC / ISR EXECUTION TIME (us) ===");
        int shown = 0;
        foreach (var s in list) {
            if (shown++ >= 18) break;
            var cpuList = new List<KeyValuePair<int,long>>();
            for (int c = 0; c < maxC; c++) if (s.CpuHits[c] > 0) cpuList.Add(new KeyValuePair<int,long>(c, s.CpuHits[c]));
            cpuList.Sort((x, y) => y.Value.CompareTo(x.Value));
            var cpuStrs = new List<string>();
            for (int i = 0; i < Math.Min(4, cpuList.Count); i++) cpuStrs.Add(string.Format("C{0}:{1}", cpuList[i].Key, cpuList[i].Value));
            sb.AppendLine(string.Format("  {0,-22} | MaxDPC={1,7:F1}us ({2,6}x, tot {3,6:F1}ms) | MaxISR={4,6:F1}us ({5,6}x) | TopCPUs: {6}",
                s.Name, s.MaxDpcUs, s.DpcCount, s.TotalDpcUs/1000.0, s.MaxIsrUs, s.IsrCount, string.Join(" ", cpuStrs)));
        }
        return sb.ToString();
    }
}
'@

$logicalCpus = [Environment]::ProcessorCount
Write-Output ([UniversalDpcAnalyzer]::Run($csvPath, $logicalCpus))
Remove-Item $csvPath -Force -ErrorAction SilentlyContinue
