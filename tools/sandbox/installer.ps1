# Runs inside Windows Sandbox: the installer (mapped at C:\release) on a clean Windows. Its pages in English and
# Russian are captured into C:\out\NN-name.png, then it installs silently with PATH, "Open with" and Harper chosen,
# what it did is checked, and it is uninstalled and checked again. Last, the grammar page as a computer with a video
# card shows it (BLUEEDIT_VIDEO_CARD: the Sandbox has none), a model server with a key chosen on it, and what the
# installer wrote. Started by start.ps1 -Installer; docs/tech/installer.md.
$out = 'C:\out'
Set-Content "$out\started.txt" (Get-Date)
Start-Transcript -Path "$out\transcript.txt" -Force | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$shell = New-Object -ComObject WScript.Shell
$n = 0
$failures = 0
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Win {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc proc, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, System.Text.StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, System.Text.StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr w, ref RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(int flags, int x, int y, int data, IntPtr extra);
    // the visible child windows of the window in front with a class name
    public static System.Collections.Generic.List<IntPtr> Children(string cls) {
        var found = new System.Collections.Generic.List<IntPtr>();
        EnumChildWindows(GetForegroundWindow(), (h, l) => {
            var s = new System.Text.StringBuilder(256); GetClassName(h, s, 256);
            if (s.ToString() == cls && IsWindowVisible(h)) found.Add(h);
            return true; }, IntPtr.Zero);
        return found;
    }
    // every visible control of the foreground window as "class: text", for a check that did not find what it looked for
    public static System.Collections.Generic.List<string> AllChildren() {
        var found = new System.Collections.Generic.List<string>();
        EnumChildWindows(GetForegroundWindow(), (h, l) => {
            var s = new System.Text.StringBuilder(256); GetClassName(h, s, 256);
            if (IsWindowVisible(h)) found.Add(s.ToString() + ": " + Text(h));
            return true; }, IntPtr.Zero);
        return found;
    }
    public static string Text(IntPtr h) { var s = new System.Text.StringBuilder(1024); GetWindowText(h, s, 1024); return s.ToString(); }
    // a real left click on line i of a list box (LB_GETITEMRECT), near its left end where the box or circle is
    public static bool ClickItem(IntPtr list, int i) {
        var r = new RECT();
        if ((int)SendMessage(list, 0x0198, (IntPtr)i, ref r) == -1) return false;
        var p = new POINT { X = r.Left + 12, Y = (r.Top + r.Bottom) / 2 };
        ClientToScreen(list, ref p);
        SetCursorPos(p.X, p.Y);
        mouse_event(0x0002, 0, 0, 0, IntPtr.Zero); mouse_event(0x0004, 0, 0, 0, IntPtr.Zero);
        return true;
    }
}
'@
# the screen is scaled: without this a window's rectangle comes in other units than the screen's pixels
[void][Win]::SetProcessDPIAware()
# the window in front (the installer's), not the whole screen
function Shot([string]$name, [int]$wait = 1500) {
    Start-Sleep -Milliseconds $wait
    $r = New-Object Win+RECT
    [void][Win]::GetWindowRect([Win]::GetForegroundWindow(), [ref]$r)
    $b = [Drawing.Rectangle]::Intersect([Drawing.Rectangle]::FromLTRB($r.Left, $r.Top, $r.Right, $r.Bottom), [Windows.Forms.Screen]::PrimaryScreen.Bounds)
    if ($b.Width -lt 50 -or $b.Height -lt 50) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds }
    $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $script:n++
    $file = Join-Path $out ('{0:00}-{1}.png' -f $script:n, $name)
    $bmp.Save($file, [Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    "shot $file"
}
function Check([string]$what, [bool]$ok) {
    if ($ok) { "  ok    $what" } else { "  FAIL  $what"; $script:failures++ }
}
function UserPath { [Environment]::GetEnvironmentVariable('Path', 'User') }

$setup = (Get-ChildItem C:\release -Filter 'blueedit-*-setup.exe' | Select-Object -First 1).FullName
"== $setup"

function CloseSetup($p) {
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    Get-Process | Where-Object { $_.Path -like "$env:TEMP\is-*" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 2
}

# the English words: the tasks page, then closed without installing (the licence: "I do not accept" is chosen at
# first; Tab reaches it, Up chooses "I accept")
"`n== the tasks page in English"
$p = Start-Process $setup '/LANG=en' -PassThru
Start-Sleep 4
[void]$shell.AppActivate($p.Id)
[Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'en-tasks'
CloseSetup $p

"`n== silent install with the defaults: nothing downloaded"
$p = Start-Process $setup '/VERYSILENT /SUPPRESSMSGBOXES /LOG=C:\out\setup-defaults.log' -PassThru -Wait
"  exit code $($p.ExitCode)"
$data = Join-Path $env:LOCALAPPDATA 'BlueEdit'
Check "nothing in $data" (-not (Test-Path $data) -or -not (Get-ChildItem $data -Recurse -File | Where-Object Name -ne 'error.log'))
Check 'the defaults put it in PATH' ((UserPath) -split ';' -contains (Join-Path $env:LOCALAPPDATA 'Programs\BlueEdit'))
Check 'the defaults add "Open with BlueEdit"' (Test-Path 'HKCU:\Software\Classes\*\shell\BlueEdit\command')
Check 'the defaults put in the formula pictures module' (Test-Path (Join-Path $env:LOCALAPPDATA 'Programs\BlueEdit\mathimages\BlueEdit.MathImages.dll'))

"`n== silent install: PATH, Open with, Harper"
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process $setup '/VERYSILENT /SUPPRESSMSGBOXES /TASKS="path,openwith" /GRAMMAR=harper /LOG=C:\out\setup.log' -PassThru
# 11 December 2026 this once hung at "Microsoft Visual C++ runtime: unpacking..." (51 s in the runs before): past
# 4 minutes what is running and what the unpacking left are written down, then it is stopped and the run goes on
if (-not $p.WaitForExit(240000)) {
    "  STUCK after 240 s; running:"
    Get-CimInstance Win32_Process | Where-Object { $_.Name -in 'be.exe', 'expand.exe', 'harper-ls.exe', 'conhost.exe' -or $_.Name -like 'is-*' -or $_.Name -like '*setup*' } |
        ForEach-Object { "    $($_.ProcessId) $($_.Name): $($_.CommandLine)" }
    $vc = Join-Path $env:LOCALAPPDATA 'BlueEdit\tools\.vcredist'
    "  in $vc :"
    Get-ChildItem $vc -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "    $($_.FullName.Substring($vc.Length)) $($_.Length)" } | Select-Object -First 80
    Get-Process be, expand -ErrorAction SilentlyContinue | Stop-Process -Force
    $p.WaitForExit(30000) | Out-Null
}
"  exit code $($p.ExitCode), $([int]$sw.Elapsed.TotalSeconds) s"
$app = Join-Path $env:LOCALAPPDATA 'Programs\BlueEdit'
Check "be.exe in $app" (Test-Path "$app\be.exe")
Check 'setup scripts beside it' ((Test-Path "$app\tools\proofing-setup\install.ps1") -and (Test-Path "$app\tools\lsp-setup\install.ps1"))
Check 'LICENSE.txt and THIRD-PARTY-NOTICES.md' ((Test-Path "$app\LICENSE.txt") -and (Test-Path "$app\THIRD-PARTY-NOTICES.md"))
Check "the user's PATH has it" ((UserPath) -split ';' -contains $app)
Check 'App Paths (Win+R be)' ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\be.exe' -ErrorAction SilentlyContinue).'(default)' -eq "$app\be.exe")
Check '"Open with BlueEdit" on files' (Test-Path 'HKCU:\Software\Classes\*\shell\BlueEdit\command')
Check 'the Open with list' (Test-Path 'HKCU:\Software\Classes\Applications\be.exe\shell\open\command')
Check 'Start menu shortcut' (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\BlueEdit.lnk")
Check 'no desktop shortcut (not chosen)' (-not (Test-Path "$env:USERPROFILE\Desktop\BlueEdit.lnk"))
Check 'an uninstaller' (Test-Path "$app\unins000.exe")
# the entry winget finds the program by (tools/winget/make.py: ProductCode, AppsAndFeaturesEntries)
$entry = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{6A3F1C2E-8B4D-4E7A-9C51-2F0D7B8E4A13}_is1' -ErrorAction SilentlyContinue
Check "Programs and Features: $($entry.DisplayName), $($entry.Publisher), $($entry.DisplayVersion)" ($entry.DisplayName -eq 'BlueEdit' -and $entry.Publisher -eq 'Vladislav Sorokin' -and $entry.DisplayVersion)
$harper = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'BlueEdit\harper') -Recurse -Filter 'harper-ls*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
Check "Harper downloaded ($($harper.FullName))" ([bool]$harper)
$settings = Join-Path $env:APPDATA 'blueedit\settings.json'
Check 'Harper turned on ("grammar": ["harper"])' ((Test-Path $settings) -and ((Get-Content -Raw $settings) -match '"grammar":\s*\["harper"\]'))
# a new console reads PATH from the registry; this one is older than the install
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + (UserPath)
$version = (& cmd /c 'be --version' 2>&1) -join ' '
"  be --version: $version"
Check '"be" runs from PATH' ($version -like 'BlueEdit *')

"`n== silent install again, over it, without PATH"
$p = Start-Process $setup '/VERYSILENT /SUPPRESSMSGBOXES /TASKS="openwith"' -PassThru -Wait
"  exit code $($p.ExitCode)"
Check 'PATH no longer has it' (-not ((UserPath) -split ';' -contains $app))
Check 'the formula pictures module gone, not chosen' (-not (Test-Path "$app\mathimages"))

"`n== silent uninstall"
# as the editor leaves it after a start in Windows Terminal, which this machine has none of
$fragment = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\blueedit'
New-Item -ItemType Directory $fragment -Force | Out-Null
'{ "profiles": [] }' | Set-Content (Join-Path $fragment 'blueedit.json') -Encoding ascii
$p = Start-Process "$app\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' -PassThru -Wait
# the uninstaller runs a copy of itself from %TEMP% and returns at once: wait for the folder to go
$sw = [Diagnostics.Stopwatch]::StartNew()
while ((Test-Path "$app\be.exe") -and $sw.Elapsed.TotalSeconds -lt 60) { Start-Sleep 1 }
Start-Sleep 2
Check 'be.exe gone' (-not (Test-Path "$app\be.exe"))
Check 'App Paths gone' (-not (Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\be.exe'))
Check '"Open with BlueEdit" gone' (-not (Test-Path 'HKCU:\Software\Classes\*\shell\BlueEdit'))
Check 'the Open with entry gone' (-not (Test-Path 'HKCU:\Software\Classes\Applications\be.exe'))
Check 'Start menu shortcut gone' (-not (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\BlueEdit.lnk"))
Check 'the Windows Terminal profile gone' (-not (Test-Path $fragment))
Check 'what was downloaded stays (silent: the question answers no)' ([bool](Get-ChildItem (Join-Path $env:LOCALAPPDATA 'BlueEdit\harper') -Recurse -Filter 'harper-ls*.exe' -ErrorAction SilentlyContinue))

"`n== the whole install in Russian, as a person goes through it (Enter on each page, the defaults kept)"
$p = Start-Process $setup '/LANG=ru' -PassThru
Start-Sleep 4
[void]$shell.AppActivate($p.Id)
Shot 'ru-1-licence'
[Windows.Forms.SendKeys]::SendWait('{TAB}{UP}')
Shot 'ru-2-licence-accepted' 500
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-3-folder'
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-4-tasks'
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
# the video card is asked on the way: the page comes up filled
Shot 'ru-5-grammar-no-card' 5000
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-6-ready'
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-7-installing' 300
$sw = [Diagnostics.Stopwatch]::StartNew()
# 60 s was too short on a loaded computer (11 December 2026: unpacking be.exe at 72 % then, the install cut off, and
# every step after it went wrong)
while (-not (Test-Path "$app\unins000.exe") -and $sw.Elapsed.TotalSeconds -lt 240) { Start-Sleep 1 }
Shot 'ru-8-finished' 3000
Check 'installed through the wizard' (Test-Path "$app\be.exe")
CloseSetup $p

"`n== the grammar page with a video card (BLUEEDIT_VIDEO_CARD), a model server and its key chosen"
# uninstalled first: over an installation the folder page is skipped, and the keys below would land elsewhere
$p = Start-Process "$app\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' -PassThru -Wait
$sw = [Diagnostics.Stopwatch]::StartNew()
while ((Test-Path "$app\be.exe") -and $sw.Elapsed.TotalSeconds -lt 60) { Start-Sleep 1 }
Start-Sleep 2
Remove-Item $settings -ErrorAction SilentlyContinue
$env:BLUEEDIT_VIDEO_CARD = '8188 NVIDIA GeForce RTX 4060'
# loglux/blueedit#1: a model there already (as after an earlier install) is marked on the page, not fetched again;
# Harper, fetched by the first install above, is marked too
$fakeModel = Join-Path $env:LOCALAPPDATA 'BlueEdit\llm\models\google_gemma-3-4b-it-Q4_K_M.gguf'
New-Item -ItemType Directory -Force (Split-Path $fakeModel) | Out-Null
Set-Content $fakeModel 'stand-in'
$p = Start-Process $setup '/LANG=ru' -PassThru
Start-Sleep 4
[void]$shell.AppActivate($p.Id)
# the licence taken, the folder and the tasks as they are; then the grammar page
[Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-9-grammar-8gb' 5000
# Claude, chosen with Space (the last lines: OpenAI, Claude, Gemini, DeepSeek, another, Ollama, LM Studio, llama-server)
[Windows.Forms.SendKeys]::SendWait('{END}{UP 6} ')
Shot 'ru-10-grammar-claude' 800
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Start-Sleep 1
# its address offered (and its model kept): only the key is typed
[Windows.Forms.SendKeys]::SendWait('{TAB}sk-sandbox-secret')
Shot 'ru-11-server-claude' 800
# Next checks the server: this key is not a real one, so Anthropic refuses it, and the installer asks whether to keep it
# anyway (No, the default, goes back to fix it); Yes here
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-12-check-refused' 8000
[Windows.Forms.SendKeys]::SendWait('+{TAB}{ENTER}')
Shot 'ru-13-ready'
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
$sw = [Diagnostics.Stopwatch]::StartNew()
while (-not ((Test-Path $settings) -and (Get-Content -Raw $settings) -match '"grammar":\s*\["llm"\]') -and $sw.Elapsed.TotalSeconds -lt 60) { Start-Sleep 1 }
Start-Sleep 2
$text = if (Test-Path $settings) { Get-Content -Raw $settings } else { '' }
Check 'Claude in the settings' ($text -match '"llmServer":\s*"https://api.anthropic.com/v1"' -and $text -match '"llmServerModel":\s*"claude-haiku-5-5"' -and $text -match '"llmModel":\s*"server"')
Check 'the settings name the key file, not the key' ($text -match '"llmApiKey":\s*"file:llm-key"' -and $text -notmatch 'sk-sandbox-secret')
Check 'grammar turned on ("llm")' ($text -match '"grammar":\s*\["llm"\]')
$keyFile = Join-Path $env:APPDATA 'blueedit\llm-key'
Check 'the key file is there, encrypted' ((Test-Path $keyFile) -and -not [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($keyFile)).Contains('sk-sandbox-secret'))
$leaks = Get-ChildItem C:\out, (Join-Path $env:APPDATA 'blueedit'), (Join-Path $env:LOCALAPPDATA 'BlueEdit') -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object Name -notin 'llm-key', 'transcript.txt' | Select-String -SimpleMatch 'sk-sandbox-secret' -List
Check "the key is in no log or settings file $($leaks.Path)" (-not $leaks)
CloseSetup $p

"`n== Ollama on the grammar page: its address offered, no key asked (closed without installing)"
$p = Start-Process $setup '/LANG=ru' -PassThru
Start-Sleep 4
[void]$shell.AppActivate($p.Id)
[Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Start-Sleep 5
[Windows.Forms.SendKeys]::SendWait('{END}{UP 2} {ENTER}')
Shot 'ru-14-server-ollama' 1500
CloseSetup $p
Remove-Item $fakeModel

# loglux/blueedit#1: the models and the servers are one choice. A model, then a server: the model goes to "None";
# then a model again: the server goes, and Next skips the address page (the ready page comes)
"`n== one choice for a model or a server (closed without installing)"
$p = Start-Process $setup '/LANG=ru' -PassThru
Start-Sleep 4
[void]$shell.AppActivate($p.Id)
[Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Start-Sleep 5
[Windows.Forms.SendKeys]::SendWait('{END}{UP 9} ')
Shot 'ru-15-model-ticked' 800
[Windows.Forms.SendKeys]::SendWait('{END}{UP 2} ')
Shot 'ru-16-server-ticked-model-none' 800
[Windows.Forms.SendKeys]::SendWait('{UP 7} ')
Shot 'ru-17-model-ticked-server-off' 800
[Windows.Forms.SendKeys]::SendWait('{ENTER}')
Shot 'ru-18-next-skips-the-address' 1500
CloseSetup $p

# The same with the mouse, as a person does it (loglux/blueedit#1 was clicked), in both languages; and the heading's
# own check box. The lines of the list: 4 None, 9 Phi-4 mini, 10 the heading "Or a model somewhere else", 11 OpenAI,
# 16 Ollama. The page after the grammar one is read from its edit boxes: the address page has the server's address.
# What the address page shows, or nothing when that page is not up. Inno Setup's input pages now use TPasswordEdit for
# every field, which gives no text to another program (WM_GETTEXT is empty; copying it through the clipboard upset the
# next steps; seen on 18 December 2026): then the page is known by its fields, which no other page after the grammar
# one has (by structure, not by a label's text, so the same check holds in every language), and the address itself is
# seen in the picture taken next.
function AddressShown {
    $old = [Win]::Children('TEdit') + [Win]::Children('TNewEdit') | ForEach-Object { [Win]::Text($_) } | Where-Object { $_ -like 'http*' }
    if ($old) { return $old }
    if ([Win]::Children('TPasswordEdit')) { 'the address page (its text not readable: see the picture)' }
}
foreach ($lang in 'ru', 'en') {
    "`n== the mouse on the grammar page ($lang): a model, a server, a model again; then the heading (closed without installing)"
    $p = Start-Process $setup "/LANG=$lang" -PassThru
    Start-Sleep 4
    [void]$shell.AppActivate($p.Id)
    [Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
    Start-Sleep 1
    [Windows.Forms.SendKeys]::SendWait('{ENTER}')
    Start-Sleep 5
    $list = [Win]::Children('TNewCheckListBox') | Select-Object -First 1
    Check "the grammar list found ($lang)" ([bool]$list)
    if ($list) {
        [Windows.Forms.SendKeys]::SendWait('{END}')       # the models and the servers in view
        Start-Sleep -Milliseconds 500
        [void][Win]::ClickItem($list, 9); Start-Sleep -Milliseconds 500
        [void][Win]::ClickItem($list, 16)
        Shot "$lang-mouse-1-server-model-none" 800
        [void][Win]::ClickItem($list, 9)
        Shot "$lang-mouse-2-model-server-off" 800
        [Windows.Forms.SendKeys]::SendWait('{ENTER}')
        Start-Sleep 2
        $shown = AddressShown
        Check "a model clicked after a server: Next skips the address page ($lang)" (-not $shown)
        Shot "$lang-mouse-3-ready" 300
    }
    CloseSetup $p
    # the heading's check box, in a new start: ticked, it ticks its first server
    $p = Start-Process $setup "/LANG=$lang" -PassThru
    Start-Sleep 4
    [void]$shell.AppActivate($p.Id)
    [Windows.Forms.SendKeys]::SendWait('{TAB}{UP}{ENTER}')
    Start-Sleep 1
    [Windows.Forms.SendKeys]::SendWait('{ENTER}')
    Start-Sleep 5
    $list = [Win]::Children('TNewCheckListBox') | Select-Object -First 1
    if ($list) {
        [Windows.Forms.SendKeys]::SendWait('{END}')
        Start-Sleep -Milliseconds 500
        [void][Win]::ClickItem($list, 10)
        Shot "$lang-mouse-4-heading-ticked" 800
        [Windows.Forms.SendKeys]::SendWait('{ENTER}')
        # the address page may take longer than 2 s in the sandbox (on 18 December it was there in the picture, not yet
        # when read): read it until it comes, 10 s at most
        $sw = [Diagnostics.Stopwatch]::StartNew()
        do { Start-Sleep -Milliseconds 500; $shown = AddressShown } while (-not $shown -and $sw.Elapsed.TotalSeconds -lt 10)
        if (-not $shown) { "  the window's controls: " + ([Win]::AllChildren() -join ' | ') }
        # OpenAI's address when it can be read; otherwise the address page itself (the address: the next picture)
        Check "the heading clicked: its first server, OpenAI, comes next (${lang}: $shown)" (($shown -join ' ') -match 'api\.openai\.com|the address page')
        Shot "$lang-mouse-5-address-openai" 300
    }
    CloseSetup $p
}
$env:BLUEEDIT_VIDEO_CARD = $null

"`n$failures failure(s)"
Stop-Transcript | Out-Null
Set-Content "$out\done.txt" $failures
