# =========================================================
# KPopListener.ps1 v9.3
# Full-featured Toast Listener with Tray, Spinner, JSON/Pipe/MMF
# BurntToast startup, WinRT final toast, dashboard link toasts
# =========================================================

[CmdletBinding()]
param(
    [switch]$Force,
    [int]$DashboardPort = 8080,
    [switch]$Background
)

#=====================================================================
# CONFIGURATION
#=====================================================================
$ScriptVersion = "9.3"
$TempDir = "$env:TEMP\KPopListener"
$SentinelFile = "$TempDir\Listener_Alive.txt"
$HealthFile   = "$TempDir\Listener_Health.txt"
$PidFile      = "$TempDir\Listener.pid"
$RequestLog   = "$TempDir\ToastRequests.log"
$PipeName     = "KPopListenerPipe"
$WebDashboardUrl = "http://localhost:$DashboardPort"

$EnableTray = $true
$TrayIdleMinutes = 20

$script:Stats = @{
    StartTime      = Get-Date
    TotalToasts    = 0
    PipeToasts     = 0
    FileToasts     = 0
    Failures       = 0
    LastToastTitle = "None"
    LastToastTime  = $null
}

if (-not (Test-Path $TempDir)) { New-Item -Path $TempDir -ItemType Directory -Force | Out-Null }

#=====================================================================
# SINGLE INSTANCE / RESTART
#=====================================================================
if (Test-Path $PidFile) {
    $oldPid = Get-Content $PidFile -ErrorAction SilentlyContinue
    if ($oldPid -and (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) {
        if (-not $Force) { Write-Host "KPopListener already running! PID: $oldPid" -ForegroundColor Yellow; exit 0 }
        Stop-Process -Id $oldPid -Force -ErrorAction SilentlyContinue
        Start-Sleep 2
        Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
    } else { Remove-Item $PidFile -Force -ErrorAction SilentlyContinue }
}
$PID | Out-File $PidFile -Force

#=====================================================================
# HIDE CONSOLE IF BACKGROUND
#=====================================================================
Add-Type @"
using System; using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
"@
$hwnd = [Win32]::GetConsoleWindow()
if ($Background -and $hwnd -ne [IntPtr]::Zero) { [Win32]::ShowWindow($hwnd, 0) }

#=====================================================================
# LOGGING
#=====================================================================
function Log($Msg, $Level="INFO") {
    $ts = (Get-Date).ToString("HH:mm:ss")
    $color = @{"ERROR"="Red";"WARN"="Yellow";"INFO"="Cyan"}[$Level]
    Write-Host "[$ts][$Level] $Msg" -ForegroundColor $color
}

#=====================================================================
# TOASTS
#=====================================================================
function Send-Toast {
    param(
        [string]$Title,
        [string]$Msg,
        [string]$Type="Info",
        [int]$Prog=-1,
        [string]$AppId="KPopListener"
    )

    try {
        if (-not (Get-Module -Name BurntToast -ListAvailable)) {
            Add-Type -AssemblyName System.Windows.Forms
            [System.Windows.Forms.MessageBox]::Show($Msg, $Title)
        } else {
            Import-Module BurntToast -ErrorAction Stop
            $params = @{ Text = "$Title"; $Msg }
            if ($Prog -ge 0) { $params.ProgressBar = New-BTProgressBar -Status "Processing" -Value ($Prog/100.0) }
            $toast = New-BurntToastNotification @params
            $script:Stats.TotalToasts++
        }
        $script:Stats.LastToastTime = Get-Date
        $script:Stats.LastToastTitle = $Title
        Log "TOAST: $Title"
    } catch { Write-Host "$Type $Title`n$Msg" }
}

function Send-StartupToast {
    param($StepName, $Percent)
    if (Get-Module -Name BurntToast -ListAvailable) {
        Import-Module BurntToast -ErrorAction Stop
        $progress = New-BTProgressBar -Status $StepName -Value ($Percent / 100.0)
        New-BurntToastNotification -Text "KPopListener Startup", $StepName -ProgressBar $progress | Out-Null
    } else { Write-Host "[$Percent%] $StepName" }
}

#=====================================================================
# JSON / PIPE PROCESSING
#=====================================================================
function Process-Json($Json,$Src) {
    if (-not $Json) { return }
    try {
        $req = $Json | ConvertFrom-Json
        if ($req.Command -eq "STOP") { Send-Toast "STOP" "Shutting down…"; exit 0 }
        Send-Toast ($req.Title -or "Note") ($req.Message -or "") ($req.ToastType -or "Info") ($req.Progress -or -1)
        "$((Get-Date).ToString('o')) | $Src | $($req.ToastType -or 'Info') | $($req.Progress -or -1)% | `"$($req.Title)`" | `"$($req.Message)`"" | Out-File $RequestLog -Append
        if ($Src -eq "Pipe") { $script:Stats.PipeToasts++ }
        Log "RECEIVED [$Src]: $($req.Title -or 'Note')"
    } catch { Log "BAD JSON: $_" "ERROR" }
}

Start-Job -ScriptBlock {
    param($name,$dir,$log)
    Add-Type -AssemblyName System.Core
    while ($true) {
        try {
            $pipe = [System.IO.Pipes.NamedPipeServerStream]::new($name,[System.IO.Pipes.PipeDirection]::In,1,[System.IO.Pipes.PipeTransmissionMode]::Byte)
            $pipe.WaitForConnection()
            $r = [System.IO.StreamReader]::new($pipe)
            $json = $r.ReadToEnd()
            $r.Close(); $pipe.Disconnect(); $pipe.Dispose()
            if ($json) {
                $json | Out-File "$dir\Pipe_$(Get-Date -f 'yyyyMMddHHmmssfff').json" -Encoding UTF8
                $json | Out-File $log -Append -Encoding UTF8
            }
        } catch { Start-Sleep -Milliseconds 100 }
    }
} -ArgumentList $PipeName,$TempDir,$RequestLog | Out-Null

#=====================================================================
# WEB DASHBOARD
#=====================================================================
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$DashboardPort/")
try { $listener.Start() } catch { Log "Failed to start web server on port $DashboardPort" "ERROR"; exit 1 }
Log "Dashboard: $WebDashboardUrl"

#=====================================================================
# STARTUP TOASTS SEQUENCE
#=====================================================================
$startupSteps = @(
    "Initializing Environment",
    "Creating Temp Directories",
    "Loading Modules",
    "Starting Pipe Listener",
    "Starting Web Dashboard",
    "Finalizing"
)

for ($i=0; $i -lt $startupSteps.Count; $i++) {
    $pct = [math]::Round((($i+1)/$startupSteps.Count)*100)
    Send-StartupToast $startupSteps[$i] $pct
    Start-Sleep -Milliseconds 500
}

# WinRT toast at 100%
Send-Toast -Title "KPop Listening" -Message "Listener is ready" -AppId "KPopListener"

# BurntToast dashboard link toasts
$dashboardUrls = @($WebDashboardUrl)
foreach ($url in $dashboardUrls) {
    if (Get-Module -Name BurntToast -ListAvailable) {
        New-BurntToastNotification -Text "Dashboard Available",$url | Out-Null
    }
}

#=====================================================================
# TRAY ICON
#=====================================================================
if ($EnableTray) {
    Add-Type -AssemblyName System.Windows.Forms
    $notify = New-Object System.Windows.Forms.NotifyIcon
    $notify.Icon = [System.Drawing.SystemIcons]::Information
    $notify.Visible = $true
    $notify.Text = "KPopListener v$ScriptVersion"

    $menu = New-Object System.Windows.Forms.ContextMenu
    $menu.MenuItems.Add("Restore Console",{ [Win32]::ShowWindow($hwnd,5) })
    $menu.MenuItems.Add("Show Stats",{ [System.Windows.Forms.MessageBox]::Show("Total: $($script:Stats.TotalToasts)`nLast: $($script:Stats.LastToastTitle)","Stats") })
    $menu.MenuItems.Add("Show Dashboard",{ Start-Process $WebDashboardUrl -ErrorAction SilentlyContinue })
    $menu.MenuItems.Add("Restart Listener",{ Stop-Process -Id $PID -Force })
    $menu.MenuItems.Add("Exit Listener",{ Stop-Process -Id $PID -Force })
    $notify.ContextMenu = $menu
}

#=====================================================================
# SPINNER / HEALTH LOOP
#=====================================================================
$spinner = @('⠋','⠙','⠹','⠸','⠼','⠴','⠦','⠧','⠇','⠏')
$i=0; $last=""; $lastActivity=Get-Date

while ($true) {
    # WEB
    try {
        if ($listener.IsListening -and $listener.GetContextAsync().Wait(0)) {
            $ctx = $listener.GetContext()
            $res = $ctx.Response
            $res.ContentType = "text/html"
            $html = "<html><body><h1>KPopListener v$ScriptVersion</h1></body></html>"
            $buf = [Text.Encoding]::UTF8.GetBytes($html)
            $res.ContentLength64 = $buf.Length
            $res.OutputStream.Write($buf,0,$buf.Length)
            $res.Close()
        }
    } catch {}

    # HEALTH FILE
    (Get-Date).ToString("o") | Out-File $SentinelFile -Force
    "OK`n$([math]::Round((Get-Process -Id $PID).PrivateMemorySize64/1MB,1)) MB" | Out-File $HealthFile -Force

    # JSON FILES
    $files = Get-ChildItem "$TempDir\*Request*.json" -Exclude "Pipe*" -ErrorAction SilentlyContinue
    foreach ($f in $files) {
        $json = Get-Content $f.FullName -Raw
        Remove-Item $f.FullName -Force
        Process-Json $json "File"
        $lastActivity=Get-Date
    }

    # AUTO-MINIMIZE TRAY
    if ($EnableTray -and $hwnd -ne [IntPtr]::Zero) {
        $idleSec = (New-TimeSpan -Start $lastActivity -End (Get-Date)).TotalMinutes
        if ($idleSec -ge $TrayIdleMinutes) { [Win32]::ShowWindow($hwnd,0) }
    }

    # SPINNER DISPLAY
    $up = (Get-Date)-$script:Stats.StartTime
    $upStr = "{0:D2}h {1:D2}m {2:D2}s" -f $up.Hours,$up.Minutes,$up.Seconds
    $lastAgo = if ($script:Stats.LastToastTime) {[int]((Get-Date)-$script:Stats.LastToastTime).TotalSeconds} else {"never"}
    $frame = $spinner[$i % $spinner.Length]
    $status = "KPopListener v$ScriptVersion | UP: $upStr | Toasts: $($script:Stats.TotalToasts) | Last: $lastAgo`s ago '$($script:Stats.LastToastTitle)' $frame"
    if ($status -ne $last) {
        Write-Host "`r$(' '*$last.Length)`r$status" -NoNewline -ForegroundColor Cyan
        $last=$status
    }
    $i++
    Start-Sleep -Milliseconds 100
}
