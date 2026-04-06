# ─────────────────────────────────────────────────────────────────────
# KPopCommon.psm1 v10.0
# ─────────────────────────────────────────────────────────────────────
$global:UseRawStream = $true
$global:RaiseEventMode = $false

$global:Stats = @{
    StartTime      = Get-Date
    TotalToasts    = 0
    PipeToasts     = 0
    FileToasts     = 0
    Failures       = 0
    LastToastTitle = "None"
    LastToastTime  = $null
    Uptime         = "00:00:00"
}
$global:MessageQueue = [System.Collections.Concurrent.ConcurrentQueue[object]]::new()
$global:IsRunning   = $true

function Get-FreePort {
    param([int]$StartPort=9000,[int]$EndPort=9100)
    for ($p=$StartPort;$p -le $EndPort;$p++) {
        try {
            $l = [System.Net.Sockets.TcpListener]::new('127.0.0.1',$p)
            $l.Start();$l.Stop();return $p
        } catch { }
    }
    Write-Warning "No free ports in $StartPort-$EndPort"
    return $null
}

function Write-Log {
    param(
        [string]$Message,
        [ValidateSet("INFO","SUCCESS","WARN","ERROR","DEBUG")][string]$Level="INFO"
    )
    $ts   = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss.fff")
    $line = "[$ts][$Level] $Message"
    $color = switch($Level){ "SUCCESS"{"Green"} "WARN"{"Yellow"} "ERROR"{"Red"} "DEBUG"{"DarkGray"} default{"White"} }
    Write-Host $line -ForegroundColor $color
    $log = Join-Path $env:TEMP ("KPopCommon_{0:yyyyMMdd}.log" -f (Get-Date))
    try { Add-Content -Path $log -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
}

function Update-ListenerStatus {
    param([string]$Status="Running")
    $up = (Get-Date) - $global:Stats.StartTime
    $global:Stats.Uptime = "{0:D2}:{1:D2}:{2:D2}" -f $up.Hours,$up.Minutes,$up.Seconds
    $data = @{
        StartTime   = $global:Stats.StartTime.ToString("o")
        Uptime      = $global:Stats.Uptime
        Status      = $Status
        TotalToasts = $global:Stats.TotalToasts
        PipeToasts  = $global:Stats.PipeToasts
        Failures    = $global:Stats.Failures
        UseRawStream= $global:UseRawStream
        RaiseEventMode = $global:RaiseEventMode
        LastUpdate  = (Get-Date).ToString("o")
        ProcessId   = $PID
        MachineName = $env:COMPUTERNAME
    }
    $f = Join-Path $env:TEMP "KPopStatus.json"
    try { $data | ConvertTo-Json -Depth 3 | Out-File $f -Encoding UTF8 -Force } catch {}
    return $data
}

function Send-Toast {
    param(
        [string]$Title   = "KPop Pop!",
        [string]$Message = "",
        [int]   $Progress = -1,
        [string[]]$Buttons = @(),
        [string]$AppId    = "KPopListener"
    )
    $global:Stats.TotalToasts++
    $global:Stats.LastToastTitle = $Title
    $global:Stats.LastToastTime  = Get-Date
    Write-Log "Toast: $Title - $Message" -Level INFO

    $xml = @"
<toast launch='action=kpop'>
  <visual>
    <binding template='ToastGeneric'>
      <text>$([System.Security.SecurityElement]::Escape($Title))</text>
      <text>$([System.Security.SecurityElement]::Escape($Message))</text>
"@
    if ($Progress -ge 0) { $xml += "<progress value='$($Progress/100.0)' status='$Progress%'/>`n" }
    $xml += @"
    </binding>
  </visual>
"@
    if ($Buttons.Count) {
        $xml += " <actions>`n"
        foreach ($b in $Buttons) {
            $xml += "  <action content='$([System.Security.SecurityElement]::Escape($b))' arguments='BUTTON:$b' activationType='background'/>`n"
        }
        $xml += " </actions>`n"
    }
    $xml += "  <audio src='ms-winsoundevent:Notification.Default'/></toast>"
    return $xml
}

function Get-SystemInfo {
    return @{
        PSVersion    = $PSVersionTable.PSVersion.ToString()
        OS           = [Environment]::OSVersion.VersionString
        MachineName  = $env:COMPUTERNAME
        UserName     = $env:USERNAME
        ProcessorCount = [Environment]::ProcessorCount
        WorkingSet   = [Math]::Round((Get-Process -Id $PID).WorkingSet64/1MB,2)
        Stats        = $global:Stats
    }
}

Export-ModuleMember -Function Get-FreePort,Write-Log,Update-ListenerStatus,Send-Toast,Get-SystemInfo
