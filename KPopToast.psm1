# ==============================================================
# KPopToast.psm1 v7.00
# General-purpose toast engine for KPop modules
# - Native WinRT preferred, BurntToast fallback
# - Progress bars, link buttons, attribution, multi-step sequences
# - Fully compatible with KPopTMousseToasts
# ==============================================================

$Script:ModuleVersion = "7.00"

# --- Initialize Toast Engines ---
function Initialize-ToastEngines {
    # Ensure BurntToast installed for fallback
    if (-not (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue)) {
        try { Install-Module -Name BurntToast -Scope CurrentUser -Force -Confirm:$false; Import-Module BurntToast } catch {}
    }
    # Optionally register default AppID if AppIDManager exists
    if (Get-Command -Name Register-AppID -ErrorAction SilentlyContinue) {
        try { Register-AppID -AppId "KPop.Pop" -DisplayName "KPop Pop!" -CreateShortcut:$true | Out-Null } catch {}
    }
    Write-Host "KPopToast v$Script:ModuleVersion initialized" -ForegroundColor Cyan
}

# --- Toast Config Object ---
class ToastConfig {
    [string]$Title
    [string]$Message
    [string]$AppID
    [string]$Attribution
    [int]$Progress = -1
    [string]$ProgressStatus
    [System.Collections.ArrayList]$Buttons
    [string]$Group
    [string]$Tag
    ToastConfig() {
        $this.Buttons = @()
        $this.Group = "KPop"
        $this.Tag = [guid]::NewGuid().Guid
    }
}

# --- Low-level toast sender ---
function Send-KPopToast {
    param(
        [Parameter(Mandatory)][ToastConfig]$Config,
        [ValidateSet("Auto","WinRT","BurntToast")] [string]$Engine = "Auto"
    )

    $engine = $Engine
    if ($Engine -eq "Auto") {
        if (Get-Command -Name Send-WinRTToast -ErrorAction SilentlyContinue) { $engine = "WinRT" }
        elseif (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue) { $engine = "BurntToast" }
        else { $engine = "Fallback" }
    }

    switch ($engine) {
        "WinRT" {
            try {
                Send-WinRTToast -AppId $Config.AppID -Title $Config.Title -Message $Config.Message -Attribution $Config.Attribution -Sound "ms-winsoundevent:Notification.Default"
                return $true
            } catch { $engine = "BurntToast" }
        }
        "BurntToast" {
            if (-not (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue)) { return $false }
            $btParams = @{
                Text = @($Config.Title, $Config.Message)
                AppId = $Config.AppID
                Group = $Config.Group
                Tag = $Config.Tag
            }
            if ($Config.Progress -ge 0) {
                $btParams.ProgressBar = New-BTProgressBar -Status ($Config.ProgressStatus ?? "$($Config.Progress)%") -Value ($Config.Progress / 100.0)
            }
            if ($Config.Buttons.Count -gt 0) {
                $btParams.Button = @()
                foreach ($b in $Config.Buttons) {
                    $btParams.Button += New-BTButton -Content $b.Content -Arguments $b.Arguments
                }
            }
            try { New-BurntToastNotification @btParams -ErrorAction Stop } catch {}
            return $true
        }
        default {
            Write-Host "[KPopToast Fallback] $($Config.Title) - $($Config.Message)" -ForegroundColor Cyan
            return $false
        }
    }
}

# --- Convenience helpers ---
function New-KPopToastConfig {
    param(
        [string]$Title,
        [string]$Message,
        [string]$AppID = "KPop.Pop",
        [string]$Attribution = "",
        [int]$Progress = -1,
        [string]$ProgressStatus = "",
        [string]$Group = "KPop"
    )
    $cfg = [ToastConfig]::new()
    $cfg.Title = $Title
    $cfg.Message = $Message
    $cfg.AppID = $AppID
    $cfg.Attribution = $Attribution
    $cfg.Progress = $Progress
    $cfg.ProgressStatus = $ProgressStatus
    $cfg.Group = $Group
    return $cfg
}

function Add-KPopToastButton {
    param(
        [ToastConfig]$Config,
        [string]$Text,
        [string]$Url
    )
    $Config.Buttons += @{ Content = $Text; Arguments = $Url }
}

# --- Exported functions ---
Export-ModuleMember -Function @(
    'Initialize-ToastEngines',
    'Send-KPopToast',
    'New-KPopToastConfig',
    'Add-KPopToastButton'
)

Write-Host "KPopToast v$Script:ModuleVersion loaded (general toast engine)" -ForegroundColor Cyan
