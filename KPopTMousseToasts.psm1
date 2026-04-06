# ==============================================================
# KPopTMousseToasts.psm1 v7.00
# Mousse-specific toast helpers (only Mousse stuff)
# - Startup progress toasts (BurntToast-style)
# - Action toasts (Feed/Coffee/Nap/Play/Pet)
# - Listener-live native WinRT toast + BurntToast link fallback
# - Uses KPopToast or AppIDManager when available, falls back to BurntToast
# ==============================================================

$Script:ModuleVersion = "7.00"
$Script:DefaultAppID = "KPop.Pop"
$Script:DefaultDisplayName = "KPop Pop!"
$Script:DefaultDashboardUrl = "http://localhost:52200/"   # default landing (overridden at runtime)
$Script:DefaultMobileUrl = "http://localhost:52201/"

# --- Utility: detect engines and helpers ---
function Test-ModuleAvailable { param([string]$Name) (Get-Module -ListAvailable -Name $Name -ErrorAction SilentlyContinue) -ne $null }

function Get-PreferredNotificationFunc {
    # Priority: KPopToast.Send-KPopToast -> AppIDManager.New-AppNotification -> BurntToast directly
    if (Get-Command -Name Send-KPopToast -ErrorAction SilentlyContinue) { return "KPopToast" }
    if (Get-Command -Name New-AppNotification -ErrorAction SilentlyContinue) { return "AppIDManager" }
    if (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue) { return "BurntToastDirect" }
    return $null
}

# --- Ensure BurntToast available if we will need fallback buttons etc. ---
function Ensure-BurntToast {
    param([switch]$Silent)
    if (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue) { return $true }
    if (Get-Command -Name Install-BurntToastIfMissing -ErrorAction SilentlyContinue) {
        try { Install-BurntToastIfMissing -Silent:$Silent | Out-Null ; return $true } catch {}
    }
    try {
        Install-Module -Name BurntToast -RequiredVersion "1.2.0" -Scope CurrentUser -Force -AllowClobber -Confirm:$false -ErrorAction Stop
        Import-Module BurntToast -Force -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

# --- Build action button array for BurntToast / AppNotification ---
function Build-LinkButton {
    param(
        [Parameter(Mandatory)][string]$Url,
        [string]$Text = "Open"
    )
    # For BurntToast: New-BTButton -Content $Text -Arguments $Url
    return @{ Url = $Url; Text = $Text }
}

# --- Initialize Mousse toasts (register AppID if possible, init templates) ---
function Initialize-MousseToasts {
    param(
        [string]$AppID = $Script:DefaultAppID,
        [string]$DisplayName = $Script:DefaultDisplayName,
        [string]$DashboardUrl = $Script:DefaultDashboardUrl,
        [string]$MobileUrl = $Script:DefaultMobileUrl
    )

    $Script:DefaultAppID = $AppID
    $Script:DefaultDisplayName = $DisplayName
    $Script:DefaultDashboardUrl = $DashboardUrl
    $Script:DefaultMobileUrl = $MobileUrl

    # Register AppID if AppIDManager present
    if (Get-Command -Name Register-AppID -ErrorAction SilentlyContinue) {
        try { Register-AppID -AppId $AppID -DisplayName $DisplayName -CreateShortcut:$true | Out-Null } catch {}
    }

    # Ensure toast engines initialized (KPopToast if present)
    if (Get-Command -Name Initialize-ToastEngines -ErrorAction SilentlyContinue) {
        try { Initialize-ToastEngines } catch {}
    }

    # Ensure BurntToast is available for link/progress fallbacks
    Ensure-BurntToast -Silent | Out-Null

    Write-Host "KPopTMousseToasts v$Script:ModuleVersion initialized (AppID: $AppID)" -ForegroundColor Cyan
}

# --- Low-level send wrapper: uses preferred engine, falls back safely ---
function Send-MousseNotification {
    param(
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Message,
        [string]$Attribution = "",
        [int]$Progress = -1,            # 0-100 or -1
        [string]$LinkUrl = "",
        [string]$LinkText = "Open",
        [string]$Group = "TMousse",
        [string]$Tag = (New-Guid).Guid,
        [switch]$ForceBurntToast
    )

    $engine = Get-PreferredNotificationFunc

    # prefer KPopToast's advanced send
    if ($engine -eq "KPopToast") {
        try {
            $cfg = [pscustomobject]@{}
            $cfgObj = [KPopToast.ToastConfig]::new() 2>$null
            if ($cfgObj) {
                $cfgObj.Title = $Title
                $cfgObj.Message = $Message
                $cfgObj.AppID = $Script:DefaultAppID
                $cfgObj.Attribution = $Attribution
                $cfgObj.Group = $Group
                $cfgObj.Tag = $Tag
                if ($Progress -ge 0) { $cfgObj.Progress = [double]($Progress / 100.0); $cfgObj.ProgressStatus = "$Progress%" }
                if ($LinkUrl) {
                    $cfgObj.Buttons += ,@{ Content = $LinkText; Arguments = $LinkUrl; ActivationType = "protocol" }
                }
                return Send-KPopToast -Config $cfgObj -Engine 'Auto'
            }
        } catch {
            # fall through to other engines
        }
    }

    # Try AppIDManager.New-AppNotification
    if (-not $ForceBurntToast -and (Get-Command -Name New-AppNotification -ErrorAction SilentlyContinue)) {
        try {
            $progressVal = if ($Progress -ge 0) { $Progress } else { -1 }
            $success = New-AppNotification -AppId $Script:DefaultAppID -DisplayName $Script:DefaultDisplayName `
                        -Title $Title -Message $Message -Attribution $Attribution -Progress $progressVal `
                        -LinkUrl $LinkUrl -LinkText $LinkText -Group $Group -Tag $Tag -Silent:$false
            if ($success) { return $true }
        } catch {}
    }

    # Fallback to BurntToast direct
    if (Get-Command -Name New-BurntToastNotification -ErrorAction SilentlyContinue -and (Ensure-BurntToast)) {
        try {
            $btParams = @{
                Text = @($Title, $Message)
                AppId = $Script:DefaultAppID
                Silent = $false
                Tag = $Tag
                Group = $Group
            }
            if ($Progress -ge 0) {
                $btParams.ProgressBar = New-BTProgressBar -Status "$Progress% complete" -Value ($Progress/100.0)
            }
            if ($LinkUrl) {
                $btParams.Button = New-BTButton -Content $LinkText -Arguments $LinkUrl
            }
            New-BurntToastNotification @btParams -ErrorAction Stop
            return $true
        } catch {
            Write-Host "KPopTMousseToasts: BurntToast send failed: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    # final best-effort: simple Write-Host
    Write-Host "[TOAST Fallback] $Title - $Message" -ForegroundColor Cyan
    return $false
}

# --- Startup progress sequence (BurntToast-like) ---
function Show-MousseStartupSequence {
    param(
        [string]$DashboardUrl = $null,
        [string]$MobileUrl = $null,
        [int]$StepDelayMs = 600
    )

    if (-not $DashboardUrl) { $DashboardUrl = $Script:DefaultDashboardUrl }
    if (-not $MobileUrl)    { $MobileUrl = $Script:DefaultMobileUrl }

    # Sequence steps
    $steps = @(
        @{Text="Initializing Named Pipe"; Percent=10},
        @{Text="Starting Dashboard"; Percent=40; Url=$DashboardUrl; UrlText="Open Dashboard"},
        @{Text="Preparing WinRT Toasts"; Percent=65},
        @{Text="Loading Message Queue"; Percent=85},
        @{Text="Listener is Ready"; Percent=100; Url=$DashboardUrl; UrlText="Open Dashboard"}
    )

    # For BurntToast progress to appear nicely, send sequential progress toasts
    foreach ($s in $steps) {
        $title = "$($Script:DefaultDisplayName) Startup"
        $msg = $s.Text
        $percent = $s.Percent
        $link = if ($s.ContainsKey('Url')) { $s.Url } else { "" }
        $linkText = if ($s.ContainsKey('UrlText')) { $s.UrlText } else { "Open" }

        Send-MousseNotification -Title $title -Message $msg -Progress $percent -LinkUrl $link -LinkText $linkText -Group "Startup" -Tag ("startup-" + $percent)
        Start-Sleep -Milliseconds $StepDelayMs
    }

    # Final native WinRT toast "Listener is Live" if possible
    Notify-ListenerLive -DashboardUrl $DashboardUrl -MobileUrl $MobileUrl
}

# --- Notify actions for M1/M2 (feed/coffee/nap/play/pet) ---
function Notify-MousseAction {
    param(
        [ValidateSet("M1","M2")][string]$MousseID,
        [ValidateSet("FEED","COFFEE","NAP","PLAY","PET")][string]$Action,
        [string]$ExtraMessage = "",
        [string]$DashboardUrl = $null
    )

    if (-not $DashboardUrl) { $DashboardUrl = $Script:DefaultDashboardUrl }

    $actionEmoji = @{
        FEED = "🍔"
        COFFEE = "☕"
        NAP = "😴"
        PLAY = "🎮"
        PET = "❤️"
    }

    $title = "Action: $Action"
    $msg = "$($actionEmoji[$Action]) $MousseID — $Action"
    if ($ExtraMessage) { $msg += " — $ExtraMessage" }

    # Prefer progress style for actions that are multi-step (simulate)
    if ($Action -in @("FEED","COFFEE","NAP")) {
        for ($p=20; $p -le 100; $p += 40) {
            Send-MousseNotification -Title $title -Message $msg -Progress $p -LinkUrl $DashboardUrl -LinkText "Dashboard"
            Start-Sleep -Milliseconds 200
        }
    } else {
        Send-MousseNotification -Title $title -Message $msg -LinkUrl $DashboardUrl -LinkText "Dashboard"
    }

    return $true
}

# --- Notify that the listener is live (native WinRT when possible, BurntToast with URL button otherwise) ---
function Notify-ListenerLive {
    param(
        [string]$DashboardUrl = $null,
        [string]$MobileUrl = $null,
        [string]$Title = "$($Script:DefaultDisplayName) Listener is Live",
        [string]$Message = "Listener is running and ready to receive messages."
    )

    if (-not $DashboardUrl) { $DashboardUrl = $Script:DefaultDashboardUrl }
    if (-not $MobileUrl)    { $MobileUrl = $Script:DefaultMobileUrl }

    # Try to send native WinRT toast with attribution
    $sentNative = $false
    if (Get-Command -Name Send-WinRTToast -ErrorAction SilentlyContinue) {
        try {
            Send-WinRTToast -AppId $Script:DefaultAppID -Title $Title -Message $Message -Attribution "KPop Listener" -Sound "ms-winsoundevent:Notification.Default"
            $sentNative = $true
        } catch {}
    } elseif (Get-Command -Name Send-KPopToast -ErrorAction SilentlyContinue) {
        # KPopToast wrapper will choose WinRT if available
        try {
            $cfgObj = [KPopToast.ToastConfig]::new() 2>$null
            if ($cfgObj) {
                $cfgObj.Title = $Title
                $cfgObj.Message = $Message
                $cfgObj.AppID = $Script:DefaultAppID
                $cfgObj.Attribution = "KPop Listener"
                $cfgObj.Buttons += ,@{ Content = "Open Dashboard"; Arguments = $DashboardUrl; ActivationType = "protocol" }
                Send-KPopToast -Config $cfgObj -Engine 'Auto' | Out-Null
                $sentNative = $true
            }
        } catch {}
    }

    if ($sentNative) {
        # Also send BurntToast quick link toast for clickable dashboard (helps PWAs)
        if (Ensure-BurntToast) {
            try {
                $btParams = @{
                    Text = @("Listener is Live","Click to open dashboard")
                    AppId = $Script:DefaultAppID
                    Button = New-BTButton -Content "Dashboard" -Arguments $DashboardUrl
                }
                New-BurntToastNotification @btParams -ErrorAction SilentlyContinue
            } catch {}
        }
        return $true
    }

    # Fallback to BurntToast-only message with dashboard/mobile links combined
    if (Ensure-BurntToast) {
        try {
            $lines = @($Message)
            if ($DashboardUrl) { $lines += "Dashboard: $DashboardUrl" }
            if ($MobileUrl)    { $lines += "Mobile: $MobileUrl" }
            $buttons = @()
            if ($DashboardUrl) { $buttons += New-BTButton -Content "Dashboard" -Arguments $DashboardUrl }
            if ($MobileUrl)    { $buttons += New-BTButton -Content "Mobile"    -Arguments $MobileUrl }
            $btParams = @{
                Text = $lines
                AppId = $Script:DefaultAppID
            }
            if ($buttons.Count -gt 0) { $btParams.Button = $buttons }
            New-BurntToastNotification @btParams -ErrorAction Stop
            return $true
        } catch {
            # continue to final fallback
        }
    }

    # Final fallback: console line
    Write-Host "[KPopTMousseToasts] Listener is Live — $DashboardUrl $MobileUrl" -ForegroundColor Cyan
    return $false
}

# --- Module exports ---
Export-ModuleMember -Function @(
    'Initialize-MousseToasts',
    'Show-MousseStartupSequence',
    'Notify-MousseAction',
    'Notify-ListenerLive',
    'Send-MousseNotification'
)

Write-Host "KPopTMousseToasts v$Script:ModuleVersion loaded (Mousse-only toast helpers)" -ForegroundColor Cyan
