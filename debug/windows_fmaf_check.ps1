# Diagnostic for ml-explore/mlx PR #4987 on Windows x86_64. Paste into a PowerShell window. Installs nothing.
# It calls fmaf from the Microsoft C runtime (ucrtbase.dll), the function MLX's generic CPU path uses on Windows,
# and checks (1) whether fmaf is correctly rounded, (2) the exp error of the old and new range reduction with it.
$src = @"
using System;
using System.Runtime.InteropServices;
public static class FmaCheck {
  [DllImport("ucrtbase.dll", CallingConvention = CallingConvention.Cdecl)]
  public static extern float fmaf(float x, float y, float z);
  static float RefFma(float x, float y, float z) { return (float)((double)x * (double)y + (double)z); }
  static double Ulp(double r) { float f = (float)Math.Abs(r); int b = BitConverter.ToInt32(BitConverter.GetBytes(f), 0);
    float n = BitConverter.ToSingle(BitConverter.GetBytes(b + 1), 0); return (double)n - (double)f; }
  const float HI = 1.442695f, LO = 1.925963e-8f;
  static float Exp(float x, bool patched, bool crt) {
    float t = (float)(x * HI); float ip = (float)Math.Floor((float)(t + 0.5f)); float fp;
    if (!patched) fp = (float)(t - ip);
    else { fp = crt ? fmaf(x, HI, -ip) : RefFma(x, HI, -ip); fp = crt ? fmaf(x, LO, fp) : RefFma(x, LO, fp); }
    float[] c = { 1.339887440266574e-3f, 9.618437357674640e-3f, 5.550332471162809e-2f, 2.402264791363012e-1f, 6.931472028550421e-1f, 1.0f };
    float p = 1.535336188319500e-4f;
    for (int i = 0; i < c.Length; i++) p = crt ? fmaf(p, fp, c[i]) : RefFma(p, fp, c[i]);
    return (float)((double)p * Math.Pow(2.0, (double)ip));
  }
  public static string Run() {
    var sb = new System.Text.StringBuilder(); var rng = new Random(0);
    int bad = 0; double worst = 0; string ex = "";
    for (int i = 0; i < 2000000; i++) {
      float x = (float)(rng.NextDouble() * 174 - 87); float ip = (float)Math.Floor((float)((float)(x * HI) + 0.5f));
      float a = fmaf(x, HI, -ip), b = RefFma(x, HI, -ip);
      if (a != b) { bad++; double d = Math.Abs((double)a - (double)b); if (d > worst) { worst = d; ex = "x=" + x.ToString("R") + " ipart=" + ip + " fmaf=" + a.ToString("R") + " expected=" + b.ToString("R"); } }
    }
    sb.AppendLine("1) fmaf(x, 1.442695f, -ipart) vs correctly rounded result, 2,000,000 inputs in [-87, 87]:");
    sb.AppendLine("   mismatches: " + bad + "   largest difference: " + worst.ToString("E3") + (bad > 0 ? "   e.g. " + ex : ""));
    sb.AppendLine("   simple case fmaf(3, 5, 7) = " + fmaf(3f, 5f, 7f) + " (expect 22);  fmaf(1+2^-12, 1+2^-12, -1) = " + fmaf(1.000244140625f, 1.000244140625f, -1f).ToString("R") + " (expect 0.00048834085)");
    sb.AppendLine("2) max exp error in ulp, 1,000,000 inputs per range (old = current main, new = PR):");
    double[][] rs = { new double[] { -1, 1 }, new double[] { -10, 10 }, new double[] { -87, 87 } };
    foreach (var r in rs) { double eo = 0, en = 0, er = 0;
      for (int i = 0; i < 1000000; i++) { float x = (float)(rng.NextDouble() * (r[1] - r[0]) + r[0]); double re = Math.Exp((double)x); double u = Ulp(re);
        eo = Math.Max(eo, Math.Abs((double)Exp(x, false, true) - re) / u); en = Math.Max(en, Math.Abs((double)Exp(x, true, true) - re) / u); er = Math.Max(er, Math.Abs((double)Exp(x, true, false) - re) / u); }
      sb.AppendLine("   [" + r[0] + ", " + r[1] + "]  old: " + eo.ToString("F2") + "   new with CRT fmaf: " + en.ToString("F2") + "   new with correctly rounded fma: " + er.ToString("F2")); }
    return sb.ToString();
  }
}
"@
Add-Type -TypeDefinition $src
"OS: " + [System.Environment]::OSVersion.VersionString + " | 64-bit process: " + [Environment]::Is64BitProcess
"CPU: " + (Get-CimInstance Win32_Processor | Select-Object -First 1 -ExpandProperty Name)
"ucrtbase.dll: " + (Get-Item "$env:SystemRoot\System32\ucrtbase.dll").VersionInfo.FileVersion
[FmaCheck]::Run()
