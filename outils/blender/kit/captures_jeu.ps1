# Captures du jeu sur un bureau Windows separe et invisible : aucune fenetre sur l'ecran de Jacob, ni focus, ni souris.
# (Placer la fenetre hors ecran ne suffit pas : Godot la ramene a l'ecran a sa creation.)
# Accord de Jacob du 2 dec. 2026, tant que Jacob n'est pas devant l'ordi.
param([string]$Arguments, [string]$Journal, [int]$Secondes = 150)
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text; using System.Collections.Generic;
public class Bureau {
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct SI { public int cb; public string r; public string desk; public string title; public int x,y,xs,ys,xc,yc,fa,flags; public short show,cb2; public IntPtr r2,i,o,e; }
 [StructLayout(LayoutKind.Sequential)] public struct PI { public IntPtr hp, ht; public int pid, tid; }
 [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern IntPtr CreateDesktopW(string n, IntPtr d, IntPtr m, int f, uint a, IntPtr s);
 [DllImport("user32.dll")] public static extern bool CloseDesktop(IntPtr h);
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool CreateProcessW(string app, StringBuilder cmd, IntPtr a, IntPtr b, bool inh, uint f, IntPtr env, string dir, ref SI si, out PI pi);
 [DllImport("kernel32.dll")] public static extern uint WaitForSingleObject(IntPtr h, uint ms);
 [DllImport("kernel32.dll")] public static extern bool TerminateProcess(IntPtr h, uint c);
 public delegate bool EW(IntPtr h, IntPtr l);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EW f, IntPtr l);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
 public static int Visibles(int pid) { int n = 0; EnumWindows((h,l) => { int p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) n++; return true; }, IntPtr.Zero); return n; }
 public static string Lancer(string cmd, int secondes) {
  IntPtr d = CreateDesktopW("captures_jeu", IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
  if (d == IntPtr.Zero) return "ECHEC bureau " + Marshal.GetLastWin32Error();
  SI si = new SI(); si.cb = Marshal.SizeOf(typeof(SI)); si.desk = "captures_jeu"; PI pi;
  if (!CreateProcessW(null, new StringBuilder(cmd), IntPtr.Zero, IntPtr.Zero, false, 0x08000000, IntPtr.Zero, null, ref si, out pi)) { CloseDesktop(d); return "ECHEC processus " + Marshal.GetLastWin32Error(); }
  int vus = 0, t = 0; string fin = "fini";
  while (WaitForSingleObject(pi.hp, 250) != 0) { t++; vus = Math.Max(vus, Visibles(pi.pid)); if (vus > 0) { fin = "ARRET : fenetre sur le bureau de Jacob"; TerminateProcess(pi.hp, 3); break; } if (t > secondes * 4) { fin = "ARRET : delai"; TerminateProcess(pi.hp, 3); break; } }
  CloseDesktop(d);
  return fin + ", fenetres vues sur le bureau de Jacob : " + vus;
 }
}
"@
$exe = 'C:\Users\berge\godot\Godot_v4.7.2-stable_win64.exe'
if (-not (Test-Path $exe)) { $exe = 'C:\Users\berge\godot\Godot_v4.7.2-stable_win64_console.exe' }
[Bureau]::Lancer("`"$exe`" --path C:\Users\berge\berko\jeux\carte-dechiree\projet --log-file `"$Journal`" --script res://outils/capture_jeu.gd -- $Arguments", $Secondes)
