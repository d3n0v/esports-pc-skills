param(
    [string]$ProfileName = "Dota 2"
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;

public class NvDrsInspector {
    [DllImport("nvapi64.dll", EntryPoint="nvapi_QueryInterface", CallingConvention=CallingConvention.Cdecl)]
    private static extern IntPtr QueryInterface(uint id);

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_Init();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_CreateSession(out IntPtr hSession);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_LoadSettings(IntPtr hSession);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_DestroySession(IntPtr hSession);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_GetBaseProfile(IntPtr hSession, out IntPtr hProfile);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_FindProfileByName(IntPtr hSession, [MarshalAs(UnmanagedType.LPWStr)] string name, out IntPtr hProfile);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate int D_GetSetting(IntPtr hSession, IntPtr hProfile, uint settingId, ref NVDRS_SETTING setting);

    [StructLayout(LayoutKind.Explicit, Size=12320)]
    public struct NVDRS_SETTING {
        [FieldOffset(0)]    public uint version;
        [FieldOffset(4100)] public uint settingId;
        [FieldOffset(4104)] public uint settingType;
        [FieldOffset(4108)] public uint settingLocation;
        [FieldOffset(4112)] public uint isCurrentPredefined;
        [FieldOffset(4116)] public uint isPredefinedValid;
        [FieldOffset(4120)] public uint predefinedValue;
        [FieldOffset(8220)] public uint currentValue;
    }

    private static T GetDel<T>(uint id) where T : class {
        IntPtr p = QueryInterface(id);
        return p == IntPtr.Zero ? null : Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }

    public static string Dump(string profileName) {
        var sb = new StringBuilder();
        var init = GetDel<D_Init>(0x0150E828);
        var create = GetDel<D_CreateSession>(0x0694D52E);
        var load = GetDel<D_LoadSettings>(0x375DBD6B);
        var destroy = GetDel<D_DestroySession>(0xDAD9CFF8);
        var getBase = GetDel<D_GetBaseProfile>(0xDA8466A0);
        var findProf = GetDel<D_FindProfileByName>(0x7E4A9A0B);
        var getSet = GetDel<D_GetSetting>(0x73BF8338);
        if (init == null) return "nvapi64.dll unavailable (not an NVIDIA system).";
        int rc = init();
        if (rc != 0) return "NVAPI Init failed: " + rc;
        IntPtr sess;
        rc = create(out sess);
        if (rc != 0) return "CreateSession failed: " + rc;
        load(sess);
        IntPtr baseProf, appProf;
        getBase(sess, out baseProf);
        uint ver = (uint)(12320 | (1 << 16));

        Action<string, IntPtr, uint, string> chk = (label, prof, sid, sname) => {
            var st = new NVDRS_SETTING();
            st.version = ver;
            int r = getSet(sess, prof, sid, ref st);
            if (r == 0)
                sb.AppendLine(string.Format("  [{0}] {1,-20} (0x{2:X8}): val=0x{3:X8} ({3}) predefined={4}", label, sname, sid, st.currentValue, st.isCurrentPredefined));
            else
                sb.AppendLine(string.Format("  [{0}] {1,-20} (0x{2:X8}): DEFAULT/NOT_SET (rc={3})", label, sname, sid, r));
        };

        chk("GLOBAL", baseProf, 0x00AC8497, "ShaderCacheSizeMB");
        chk("GLOBAL", baseProf, 0x1057EB71, "PowerMgmtMode");
        chk("GLOBAL", baseProf, 0x00A879CF, "VSync");
        chk("GLOBAL", baseProf, 0x007BA09E, "LowLatencyMode");

        rc = findProf(sess, profileName, out appProf);
        sb.AppendLine(string.Format("Profile '{0}' lookup rc={1}", profileName, rc));
        if (rc == 0) {
            chk(profileName, appProf, 0x1057EB71, "PowerMgmtMode");
            chk(profileName, appProf, 0x00A879CF, "VSync");
            chk(profileName, appProf, 0x20C1221E, "ThreadedOpt");
            chk(profileName, appProf, 0x00CE2691, "TexFilterQuality");
            chk(profileName, appProf, 0x007BA09E, "LowLatencyMode");
            chk(profileName, appProf, 0x101AE763, "FrameRateLimiterV3");
        }
        destroy(sess);
        return sb.ToString();
    }
}
"@

try {
    Write-Output ([NvDrsInspector]::Dump($ProfileName))
} catch {
    Write-Output "NvDrsInspector error: $($_.Exception.Message)"
}
