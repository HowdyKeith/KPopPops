<#
.SYNOPSIS
    KPopListener.ps1 v9.9 – FINAL: Persistent Pipe + Instant Connect + No Timeouts
#>
[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$Background,
    [switch]$NoStartupToast,
    [int]$DashboardPort = 8080
)

#=====================================================================
# PowerShell 7 Check
#=====================================================================
$RequiredVersion = [Version]"7.0"
if ($PSVersionTable.PSVersion -lt $RequiredVersion) {
    $pwsh7 = (Get-Command pwsh -ErrorAction SilentlyContinue)?.Source
    if (-not $pwsh7) { $pwsh7 = "C:\Program Files\PowerShell\7\pwsh.exe" }
    if (Test-Path $pwsh7) {
        $args = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath)
        if ($Force) { $args += "-Force" }
        if ($Background) { $args += "-Background" }
        if ($NoStartupToast) { $args += "-NoStartupToast" }
        if ($DashboardPort -ne 8080) { $args += "-DashboardPort"; $args += $DashboardPort }
        Start-Process $pwsh7 -ArgumentList $args
        exit 0
    }
    Write-Host "Install PowerShell 7: winget install Microsoft.PowerShell" -ForegroundColor Red
    exit 1
}

#=====================================================================
# Config
#=====================================================================
$ScriptVersion = "9.9"
$TempDir = "$env:TEMP\ExcelToasts"
$PidFile = "$TempDir\ToastWatcher.pid"
$StatusFile = "$TempDir\ListenerStatus.json"
$BasePipeName = "ExcelToastPipe"
$DashboardUrl = "http://localhost:$DashboardPort"

if (-not (Test-Path $TempDir)) { New-Item -Path $TempDir -ItemType Directory -Force | Out-Null }

#=====================================================================
# Logging
#=====================================================================
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    if ($Background) { return }
    $color = @{"ERROR"="Red";"WARN"="Yellow";"INFO"="Cyan";"SUCCESS"="Green"}[$Level]
    $ts = (Get-Date).ToString("HH:mm:ss")
    Write-Host "[$ts][$Level] $Message" -ForegroundColor $color
}

#=====================================================================
# PERSISTENT TOAST
#=====================================================================
function Send-Toast {
    param([string]$Title, [string]$Message, [string]$Type = "Info", [int]$Progress = -1)
    try {
        Import-Module BurntToast -ErrorAction Stop -Force
        $dismiss = New-BTButton -Content "Dismiss" -Dismiss
        $params = @{
            Text = "$Title`n$Message"
            Button = $dismiss
            Snooze = $true
            SnoozeInterval = 0
        }
        if ($Progress -ge 0) { $params.ProgressBar = New-BTProgressBar -Status "Processing" -Value ($Progress/100.0) }
        New-BurntToastNotification @params | Out-Null
        $global:Stats.TotalToasts++
        $global:Stats.LastToastTime = Get-Date
        $global:Stats.LastToastTitle = $Title
        Write-Log "Toast: $Title" "INFO"
    } catch {
        Write-Host "$Title`: $Message"
    }
}

#=====================================================================
# Global Stats
#=====================================================================
$global:Stats = @{
    StartTime = Get-Date
    TotalToasts = 0
    LastToastTime = $null
    LastToastTitle = "None"
}

#=====================================================================
# Check Existing
#=====================================================================
$existing = $null
if (Test-Path $StatusFile) {
    try {
        $status = Get-Content $StatusFile -Raw | ConvertFrom-Json
        if ($status.Version -eq $ScriptVersion -and $status.Status -eq "Running") {
            $existing = $status
        }
    } catch {}
}

if ($existing) {
    if (-not $Force) {
        Write-Host "KPopListener v$ScriptVersion already running (PID: $($existing.PID))" -ForegroundColor Green
        if (-not $NoStartupToast) {
            Send-Toast "KPopListener v$ScriptVersion" "Reusing existing listener`nPID: $($existing.PID)`nPipe: $($existing.PipeName)" "Info"
        }
        exit 0
    } else {
        Write-Host "Force restart: Killing PID $($existing.PID)..." -ForegroundColor Yellow
        try { Stop-Process -Id $existing.PID -Force } catch {}
        Start-Sleep -Seconds 3
        Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
    }
}

#=====================================================================
# Instance Lock
#=====================================================================
if (Test-Path $PidFile) {
    $oldPid = Get-Content $PidFile -ErrorAction SilentlyContinue
    if ($oldPid -and $oldPid -ne $PID -and (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) {
        if (-not $Force) {
            Write-Host "Another listener running (PID: $oldPid)" -ForegroundColor Yellow
            exit 0
        } else {
            Stop-Process -Id $oldPid -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 3
        }
    }
}
$PID | Out-File $PidFile -Encoding UTF8 -Force

#=====================================================================
# Hide Console
#=====================================================================
if ($Background) {
    Add-Type @"
using System; using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
"@
    $hwnd = [Win32]::GetConsoleWindow()
    if ($hwnd -ne [IntPtr]::Zero) { [Win32]::ShowWindow($hwnd, 0) | Out-Null }
}

#=====================================================================
# Find Pipe
#=====================================================================
function Find-AvailablePipe {
    param([string]$BaseName, [int]$Max = 10)
    for ($i = 0; $i -lt $Max; $i++) {
        $name = if ($i -eq 0) { $BaseName } else { "$BaseName$i" }
        try {
            $test = [System.IO.Pipes.NamedPipeServerStream]::new($name, [System.IO.Pipes.PipeDirection]::In, 1)
            $test.Dispose()
            return $name
        } catch {}
    }
    return $null
}

#=====================================================================
# Startup
#=====================================================================
if (-not $NoStartupToast) {
    Send-Toast "KPopListener v$ScriptVersion" "Initializing..." "Info" 10
    Start-Sleep -Milliseconds 500
    Send-Toast "KPopListener v$ScriptVersion" "Finding pipe..." "Info" 30
}

$pipeName = Find-AvailablePipe -BaseName $BasePipeName
if (-not $pipeName) {
    Write-Log "No pipe available" "ERROR"
    exit 1
}

#=====================================================================
# Web Dashboard
#=====================================================================
$listener = New-Object System.Net.HttpListener
$port = $DashboardPort
while ($port -le 8090) {
    try {
        $listener.Prefixes.Clear()
        $listener.Prefixes.Add("http://localhost:$port/")
        $listener.Start()
        $DashboardUrl = "http://localhost:$port"
        break
    } catch { $port++ }
}
if (-not $listener.IsListening) {
    Write-Log "No port available" "ERROR"
    exit 1
}

#=====================================================================
# Status
#=====================================================================
$status = @{
    Version = $ScriptVersion
    StartTime = $global:Stats.StartTime.ToString("o")
    PipeName = $pipeName
    Status = "Running"
    PID = $PID
    DashboardUrl = $DashboardUrl
}
$status | ConvertTo-Json | Out-File $StatusFile -Encoding UTF8 -Force

if (-not $NoStartupToast) {
    Send-Toast "KPopListener v$ScriptVersion" "Ready!`nPipe: $pipeName`nDashboard: $DashboardUrl" "Success" 100
}

Write-Log "Listener active - Pipe: $pipeName" "SUCCESS"

#=====================================================================
# PERSISTENT PIPE SERVER (NO RECREATE)
#=====================================================================
$pipeServer = [System.IO.Pipes.NamedPipeServerStream]::new(
    $pipeName,
    [System.IO.Pipes.PipeDirection]::In,
    1,
    [System.IO.Pipes.PipeTransmissionMode]::Byte,
    [System.IO.Pipes.PipeOptions]::Asynchronous
)

function Wait-ForClient {
    try {
        $pipeServer.BeginWaitForConnection({
            param($async)
            try {
                $pipeServer.EndWaitForConnection($async)
                $reader = [System.IO.StreamReader]::new($pipeServer)
                $json = $reader.ReadToEnd().Trim()
                $reader.Close()
                if ($json) {
                    $req = $json | ConvertFrom-Json
                    Send-Toast ($req.Title ?? "Toast") ($req.Message ?? "") ($req.ToastType ?? "Info") ($req.Progress ?? -1)
                }
            } catch { Write-Log "Pipe error: $_" "ERROR" }
            finally {
                try { $pipeServer.Disconnect() } catch {}
                Wait-ForClient  # RECONNECT
            }
        }, $null)
    } catch { Write-Log "Pipe init failed: $_" "ERROR" }
}

Wait-ForClient

#=====================================================================
# MAIN LOOP
#=====================================================================
$spinner = @('spinning1','spinning2','spinning3','spinning4','spinning5','spinning6','spinning7','spinning8','spinning9','spinning10')
$i = 0; $last = ""

try {
    while ($true) {
        # Files
        $files = Get-ChildItem "$TempDir\ToastRequest*.json" -ErrorAction SilentlyContinue
        foreach ($f in $files) {
            try {
                $json = Get-Content $f.FullName -Raw
                Remove-Item $f.FullName -Force
                $req = $json | ConvertFrom-Json
                Send-Toast ($req.Title ?? "Toast") ($req.Message ?? "") ($req.ToastType ?? "Info") ($req.Progress ?? -1)
            } catch {}
        }

        # Dashboard
        if ($listener.IsListening) {
            $ctxTask = $listener.GetContextAsync()
            if ($ctxTask.Wait(0)) {
                $ctx = $ctxTask.Result
                $res = $ctx.Response
                $res.ContentType = "text/html"
                $up = (Get-Date) - $global:Stats.StartTime
                $html = @"
<!DOCTYPE html><html><head><title>KPopListener v$ScriptVersion</title><meta http-equiv='refresh' content='3'>
<style>body{font-family:Segoe UI;background:#1e1e1e;color:#ddd;padding:20px}.box{background:#2d2d2d;padding:15px;margin:10px 0;border-radius:8px}</style>
</head><body><h1>KPopListener v$ScriptVersion</h1>
<div class='box'><p><strong>Pipe:</strong> $pipeName</p><p><strong>Uptime:</strong> $($up.ToString('hh\:mm\:ss'))</p>
<p><strong>Toasts:</strong> $($global:Stats.TotalToasts)</p></div></body></html>
"@
                $buf = [Text.Encoding]::UTF8.GetBytes($html)
                $res.ContentLength64 = $buf.Length
                $res.OutputStream.Write($buf,0,$buf.Length)
                $res.Close()
            }
        }

        # Spinner
        $up = (Get-Date) - $global:Stats.StartTime
        $upStr = "{0:D2}h {1:D2}m {2:D2}s" -f $up.Hours,$up.Minutes,$up.Seconds
        $frame = $spinner[$i % $spinner.Length]
        $line = "KPopListener v$ScriptVersion | UP: $upStr | Toasts: $($global:Stats.TotalToasts) | $frame"
        if ($line -ne $last) {
            Write-Host "`r$(' ' * $last.Length)`r$line" -NoNewline -ForegroundColor Cyan
            $last = $line
        }
        $i++

        Start-Sleep -Milliseconds 100
    }
} finally {
    if ($pipeServer) { try { $pipeServer.Dispose() } catch {} }
    if ($listener) { try { $listener.Stop(); $listener.Close() } catch {} }
    if (Test-Path $StatusFile) { Remove-Item $StatusFile -Force }
}