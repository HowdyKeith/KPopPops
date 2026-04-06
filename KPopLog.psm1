# KPopLog.psm1 v7.1
# Async, robust logging for KPopListener v7.1

$script:LogDir = Join-Path $env:TEMP "KPopLogs"
if (-not (Test-Path $script:LogDir)) { New-Item -Path $script:LogDir -ItemType Directory -Force | Out-Null }
$script:LogPath = Join-Path $script:LogDir ("KPop_" + (Get-Date -Format yyyyMMdd) + ".log")

$script:LogBuffer = New-Object System.Collections.Queue
$script:LogConfig = @{
    Enabled = $true
    MinLevel = "DEBUG"
    Async = $true
    FlushIntervalSec = 5
}

$script:LogLevels = @{"DEBUG"=0; "INFO"=1; "WARN"=2; "ERROR"=3; "FATAL"=4}

# Background flush job
if ($null -eq $script:LogFlushJob) {
    $script:LogFlushJob = Start-Job -Name "KPopLogFlush" -ScriptBlock {
        param($Queue, $Path, $Config, $Levels)
        while ($Config.Enabled) {
            Start-Sleep -Seconds $Config.FlushIntervalSec
            while ($Queue.Count -gt 0) {
                try {
                    $line = $Queue.Dequeue()
                    Add-Content -Path $Path -Value $line -Encoding UTF8
                } catch {}
            }
        }
    } -ArgumentList $script:LogBuffer, $script:LogPath, $script:LogConfig, $script:LogLevels
}

function Write-KPopLog {
    param(
        [Parameter(Mandatory)][ValidateSet('DEBUG','INFO','WARN','ERROR','FATAL')][string]$Level,
        [Parameter(Mandatory)][string]$Message,
        [string]$Category = "General"
    )
    if (-not $script:LogConfig.Enabled) { return }

    # MinLevel check
    if ($script:LogLevels[$Level] -lt $script:LogLevels[$script:LogConfig.MinLevel]) { return }

    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss.fff")
    $line = "$ts | $Level | $Category | $Message"

    # Console write
    switch ($Level) {
        "ERROR" { Write-Host $line -ForegroundColor Red }
        "FATAL" { Write-Host $line -ForegroundColor Red }
        "WARN"  { Write-Host $line -ForegroundColor Yellow }
        default { Write-Host $line -ForegroundColor DarkGray }
    }

    # Queue for async write
    if ($script:LogConfig.Async) {
        $script:LogBuffer.Enqueue($line)
    } else {
        try { Add-Content -Path $script:LogPath -Value $line -Encoding UTF8 } catch {}
    }
}

function Start-KPopLog {
    param([switch]$EnableConsole)
    $script:LogConfig.Enabled = $true
    if ($EnableConsole) { Write-Host "KPopLog v7.1 started (console enabled)" -ForegroundColor Cyan }
    else { Write-Host "KPopLog v7.1 started" -ForegroundColor Cyan }
}

function Stop-KPopLog {
    Write-KPopLog -Level INFO -Message "Stopping log" -Category "System"
    $script:LogConfig.Enabled = $false

    # Flush remaining buffer
    while ($script:LogBuffer.Count -gt 0) {
        try { Add-Content -Path $script:LogPath -Value $script:LogBuffer.Dequeue() -Encoding UTF8 } catch {}
    }

    # Stop flush job
    Stop-Job -Name "KPopLogFlush" -Force -ErrorAction SilentlyContinue
    Remove-Job -Name "KPopLogFlush" -Force -ErrorAction SilentlyContinue
}

# Convenience functions
function Write-KPopDebug { param($Message,$Category='Debug') Write-KPopLog -Level DEBUG -Message $Message -Category $Category }
function Write-KPopInfo  { param($Message,$Category='Info')  Write-KPopLog -Level INFO  -Message $Message -Category $Category }
function Write-KPopWarn  { param($Message,$Category='Warn')  Write-KPopLog -Level WARN  -Message $Message -Category $Category }
function Write-KPopError { param($Message,$Category='Error') Write-KPopLog -Level ERROR -Message $Message -Category $Category }
function Write-KPopFatal { param($Message,$Category='Fatal') Write-KPopLog -Level FATAL -Message $Message -Category $Category }

function Write-KPopEvent {
    param([string]$Message, [string]$Level='INFO', [switch]$Ticker)
    Write-KPopLog -Level $Level -Message $Message -Category "Event"
    if ($Ticker) {
        if (Get-Command Update-StatusLine -ErrorAction SilentlyContinue) {
            try { Update-StatusLine -msg $Message } catch {}
        }
    }
}

Export-ModuleMember -Function @(
    'Write-KPopLog','Start-KPopLog','Stop-KPopLog',
    'Write-KPopDebug','Write-KPopInfo','Write-KPopWarn','Write-KPopError','Write-KPopFatal',
    'Write-KPopEvent'
)
