# Runs inside Windows Sandbox: does Windows Terminal show right what BlueEdit's "fastScroll" sends (rows moved by
# the terminal itself: a scroll region and IND/RI)? Started by start.ps1 -Scroll, which puts in C:\release be.exe
# and wt\, a portable Windows Terminal. The same keys are played twice, with fastScroll off (every moved row resent:
# the reference) and on, each step captured; the captures are compared pixel by pixel, and where they differ the
# terminal shows something the editor did not draw. Out in C:\out: the captures, a picture of each difference
# (differing pixels red), and differences.txt.
$out = 'C:\out'
Start-Transcript -Path "$out\transcript.txt" -Force | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class Win {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetCaretBlinkTime(uint ms);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT rect, int size);

    // Pixels that differ between two captures of the same size: counted, painted red on a copy of the second, and
    // the pixel rows they fall in given as bands "from-to".
    public static string Compare(string a, string b, string diff) {
        using (var x = new Bitmap(a)) using (var y = new Bitmap(b)) {
            if (x.Width != y.Width || x.Height != y.Height) return "sizes differ";
            var d = new Bitmap(y);
            int count = 0, bandFrom = -1, bandTo = -1; var bands = new System.Text.StringBuilder();
            for (int j = 0; j < x.Height; j++) {
                bool row = false;
                for (int i = 0; i < x.Width; i++)
                    if (x.GetPixel(i, j).ToArgb() != y.GetPixel(i, j).ToArgb()) { count++; row = true; d.SetPixel(i, j, Color.Red); }
                if (row) { if (bandFrom < 0) bandFrom = j; bandTo = j; }
                else if (bandFrom >= 0 && j - bandTo > 4) { bands.Append(bandFrom).Append('-').Append(bandTo).Append(' '); bandFrom = -1; }
            }
            if (bandFrom >= 0) bands.Append(bandFrom).Append('-').Append(bandTo);
            if (count > 0) d.Save(diff, ImageFormat.Png);
            d.Dispose();
            return count + " pixels" + (count > 0 ? ", rows " + bands : "");
        }
    }
}
'@
[void][Win]::SetProcessDPIAware()
[void][Win]::SetCaretBlinkTime([uint32]::MaxValue)      # a steady cursor, or the two passes differ by its blink
$shell = New-Object -ComObject WScript.Shell

function Shot([string]$name) {
    Start-Sleep -Milliseconds 2500
    $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $g.Dispose()
    $w = Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    $r = New-Object Win+RECT
    if ($w -and [Win]::DwmGetWindowAttribute($w.MainWindowHandle, 9, [ref]$r, 16) -eq 0) {
        $rect = [Drawing.Rectangle]::FromLTRB([Math]::Max(0, $r.Left), [Math]::Max(0, $r.Top), [Math]::Min($b.Width, $r.Right), [Math]::Min($b.Height, $r.Bottom))
        $cut = $bmp.Clone($rect, $bmp.PixelFormat)
        $bmp.Dispose(); $bmp = $cut
    }
    $bmp.Save("$out\$name.png", [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# keys sent to the terminal; with a pause each is its own frame, without one they come faster than frames
function Keys([string]$k, [int]$times = 1, [int]$pause = 60) {
    $w = Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($w) { [void]$shell.AppActivate($w.Id) }
    Start-Sleep -Milliseconds 300
    for ($i = 0; $i -lt $times; $i++) { [Windows.Forms.SendKeys]::SendWait($k); if ($pause) { Start-Sleep -Milliseconds $pause } }
}

# The note: headings, lists, bold and code (colours), a table, long lines that wrap, wide characters (CJK, emoji
# shown as pictures) that take two columns. Built from code points: this script runs in Windows PowerShell 5.1.
function Note {
    $cjk = -join ([char]0x6F22, [char]0x5B57, [char]0x3068, [char]0x304B, [char]0x306A)
    $emoji = -join ([char]0x26AB, ' ', [char]0x2B50, ' ', [char]0x2705)
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($i in 1..120) {
        $n = '{0:D3}' -f $i
        switch ($i % 10) {
            0 { $lines.Add("## $n Heading $emoji") }
            1 { $lines.Add('') }
            2 { $lines.Add("- $n item with **bold** and ``code`` and *italic* words") }
            3 { $lines.Add("$n " + (("long prose $n with **bold** ") * 9)) }
            4 { $lines.Add("| $n | $cjk | cell |") }
            5 { $lines.Add("$n $cjk $cjk $emoji " + (('wide ' + $cjk + ' ') * 8)) }
            6 { $lines.Add("> $n a quote line") }
            default { $lines.Add("$n plain line $n") }
        }
    }
    [IO.File]::WriteAllText('C:\be\note.md', ($lines -join "`n") + "`n", (New-Object Text.UTF8Encoding $false))
}

$steps = @(
    @{ n = '01-start';      k = $null },
    @{ n = '02-down40';     k = '{DOWN}'; t = 40 },
    @{ n = '03-held-down';  k = '{DOWN}'; t = 90; p = 0 },
    @{ n = '04-held-up';    k = '{UP}'; t = 70; p = 0 },
    @{ n = '05-pgdn';       k = '{PGDN}'; t = 2 },
    @{ n = '06-up10';       k = '{UP}'; t = 10 },
    @{ n = '07-typed-wrap'; k = '{END} one two three four five six seven eight nine ten eleven twelve thirteen'; p = 0 },
    @{ n = '08-unwrap';     k = '{BACKSPACE}'; t = 50; p = 0 },
    @{ n = '09-enters';     k = '{ENTER}'; t = 4 },
    @{ n = '10-joins';      k = '{BACKSPACE}'; t = 4 },
    @{ n = '11-del-lines';  k = '^l'; t = 3 },
    @{ n = '12-undo';       k = '^z'; t = 3 },
    @{ n = '13-held-down2'; k = '{DOWN}'; t = 120; p = 0 },
    @{ n = '14-ctrl-end';   k = '^{END}' },
    @{ n = '15-held-up2';   k = '{UP}'; t = 150; p = 0 }
)

New-Item -ItemType Directory C:\be -Force | Out-Null
Copy-Item C:\release\* C:\be -Recurse -Force
"Windows $([Environment]::OSVersion.Version)"
$env:BLUEEDIT_WELCOME = '0'
foreach ($pass in 'off', 'on') {
    $cfg = "C:\be\cfg-$pass"
    New-Item -ItemType Directory $cfg -Force | Out-Null
    $fast = if ($pass -eq 'on') { 'true' } else { 'false' }
    "{ `"fastScroll`": $fast, `"clock`": false, `"spellCheck`": false, `"fontSetup`": `"hint`" }" | Set-Content "$cfg\settings.json" -Encoding ascii
    $env:BLUEEDIT_CONFIG_DIR = $cfg
    $env:BLUEEDIT_RECOVERY_DIR = "C:\be\recovery-$pass"      # or the second pass opens with the first one's recovery question
    Note
    Start-Process C:\be\wt\WindowsTerminal.exe -ArgumentList '--size', '100,30', '--pos', '40,40', 'C:\be\be.exe', 'C:\be\note.md'
    Start-Sleep 10
    foreach ($s in $steps) {
        if ($s.k) {
            $t = if ($s.t) { $s.t } else { 1 }
            $p = if ($s.ContainsKey('p')) { $s.p } else { 60 }
            Keys $s.k $t $p
        }
        Shot "$pass-$($s.n)"
    }
    "pass ${pass}: be running " + [bool](Get-Process be -ErrorAction SilentlyContinue)
    Get-Process be, WindowsTerminal -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 3
}

$report = foreach ($s in $steps) {
    "$($s.n): " + [Win]::Compare("$out\off-$($s.n).png", "$out\on-$($s.n).png", "$out\diff-$($s.n).png")
}
$report | Set-Content "$out\differences.txt"
$report
Stop-Transcript | Out-Null
Set-Content "$out\done.txt" 'done'
