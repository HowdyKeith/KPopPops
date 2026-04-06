# ==============================================================
# KPopTMousse.Optional.psm1 v7.00
# Optional enhancements and plugins for TMousse
# ==============================================================
$Script:ModuleVersion = "7.00-Optional"

# -------------------------------
# 1. Custom Emoji Sets
# -------------------------------
$Global:TMousseEmojiSets = @{
    Happy     = @('😄','😃','😀','😊')
    Hungry    = @('🍔','🍕','🥪')
    Sleepy    = @('😴','😪','💤')
    Grumpy    = @('😠','😤')
    Playful   = @('🎮','🎨','⚽')
    Excited   = @('🎉','🥳','⭐')
    Loving    = @('❤️','💕','💖')
    Curious   = @('🤔','🔍')
    Caffeinated = @('☕','⚡','💪')
}

function Get-TMousseEmoji {
    param([string]$Mood)
    $set = $Global:TMousseEmojiSets[$Mood] 
    if (-not $set) { $set = @('😊') }
    return $set | Get-Random
}

# -------------------------------
# 2. Auto-Stats to Discord
# -------------------------------
$Script:AutoDiscordIntervalSec = 3600  # default 1 hour
$Script:AutoDiscordJobName = "TMousseAutoDiscord"

function Start-AutoDiscordStats {
    param([int]$IntervalSec = 3600)
    $Script:AutoDiscordIntervalSec = $IntervalSec
    if (Get-Job -Name $Script:AutoDiscordJobName -ErrorAction SilentlyContinue) { Stop-Job -Name $Script:AutoDiscordJobName -Force }
    
    Start-Job -Name $Script:AutoDiscordJobName -ScriptBlock {
        param($Interval)
        while ($true) {
            try {
                if (Get-Module -Name KPopDiscordBot) {
                    Import-Module KPopDiscordBot -Force
                    Send-TMousseStatsToDiscord
                }
            } catch {}
            Start-Sleep -Seconds $Interval
        }
    } -ArgumentList $IntervalSec
}

function Stop-AutoDiscordStats {
    Stop-Job -Name $Script:AutoDiscordJobName -Force -ErrorAction SilentlyContinue
    Remove-Job -Name $Script:AutoDiscordJobName -Force -ErrorAction SilentlyContinue
}

# -------------------------------
# 3. Extended Toast Notifications
# -------------------------------
$Script:ExtendedToastsEnabled = $true

function Send-TMousseToast {
    param(
        [string]$Message,
        [string]$Title = "TMousse",
        [int]$DurationSec = 3,
        [string]$Type = "INFO"  # INFO/WARN/ERROR
    )
    if ($Script:ExtendedToastsEnabled -and (Get-Command Send-KPopToast -ErrorAction SilentlyContinue)) {
        Send-KPopToast -Title $Title -Message $Message -Type $Type -DurationSec $DurationSec
    }
}

# -------------------------------
# 4. Auto-Mood Updates
# -------------------------------
$Script:AutoMoodIntervalSec = 10
$Script:AutoMoodJobName = "TMousseAutoMood"

function Start-AutoMood {
    param([int]$IntervalSec = 10)
    $Script:AutoMoodIntervalSec = $IntervalSec
    if (Get-Job -Name $Script:AutoMoodJobName -ErrorAction SilentlyContinue) { Stop-Job -Name $Script:AutoMoodJobName -Force }
    
    Start-Job -Name $Script:AutoMoodJobName -ScriptBlock {
        param($Interval)
        while ($true) {
            try {
                foreach ($id in @("M1","M2")) {
                    if (Get-Command Update-Mood -ErrorAction SilentlyContinue) {
                        Update-Mood -TMousseID $id
                    }
                }
            } catch {}
            Start-Sleep -Seconds $Interval
        }
    } -ArgumentList $IntervalSec
}

function Stop-AutoMood {
    Stop-Job -Name $Script:AutoMoodJobName -Force -ErrorAction SilentlyContinue
    Remove-Job -Name $Script:AutoMoodJobName -Force -ErrorAction SilentlyContinue
}

# -------------------------------
# 5. Quick Actions via Hotkeys
# -------------------------------
$Script:HotkeysEnabled = $false
$Script:HotkeyMap = @{
    'F1' = @{ID="M1"; Action="FEED"}
    'F2' = @{ID="M1"; Action="COFFEE"}
    'F3' = @{ID="M1"; Action="NAP"}
    'F4' = @{ID="M1"; Action="PLAY"}
    'F5' = @{ID="M1"; Action="PET"}
    'F6' = @{ID="M2"; Action="FEED"}
    'F7' = @{ID="M2"; Action="COFFEE"}
    'F8' = @{ID="M2"; Action="NAP"}
    'F9' = @{ID="M2"; Action="PLAY"}
    'F10'= @{ID="M2"; Action="PET"}
}

function Enable-TMousseHotkeys {
    $Script:HotkeysEnabled = $true
    if (-not (Get-Command Register-HotKey -ErrorAction SilentlyContinue)) { return }
    foreach ($key in $Script:HotkeyMap.Keys) {
        $map = $Script:HotkeyMap[$key]
        Register-HotKey -Key $key -ScriptBlock { Process-TMousseAction -TMousseID $map.ID -Action $map.Action }
    }
}

function Disable-TMousseHotkeys {
    $Script:HotkeysEnabled = $false
    if (-not (Get-Command Unregister-HotKey -ErrorAction SilentlyContinue)) { return }
    foreach ($key in $Script:HotkeyMap.Keys) {
        Unregister-HotKey -Key $key
    }
}

# -------------------------------
# 6. Auto-Save State
# -------------------------------
$Script:AutoSavePath = Join-Path $env:TEMP "TMousseState.json"
$Script:AutoSaveIntervalSec = 300
$Script:AutoSaveJobName = "TMousseAutoSave"

function Start-AutoSaveState {
    param([string]$Path=$Script:AutoSavePath,[int]$IntervalSec=300)
    $Script:AutoSavePath = $Path
    $Script:AutoSaveIntervalSec = $IntervalSec
    if (Get-Job -Name $Script:AutoSaveJobName -ErrorAction SilentlyContinue) { Stop-Job -Name $Script:AutoSaveJobName -Force }

    Start-Job -Name $Script:AutoSaveJobName -ScriptBlock {
        param($Path,$Interval)
        while ($true) {
            try {
                if (Get-Command TMousse-ExportState -ErrorAction SilentlyContinue) {
                    TMousse-ExportState -Path $Path
                }
            } catch {}
            Start-Sleep -Seconds $Interval
        }
    } -ArgumentList $Path, $IntervalSec
}

function Stop-AutoSaveState {
    Stop-Job -Name $Script:AutoSaveJobName -Force -ErrorAction SilentlyContinue
    Remove-Job -Name $Script:AutoSaveJobName -Force -ErrorAction SilentlyContinue
}

# -------------------------------
# Export Optional Functions
# -------------------------------
Export-ModuleMember -Function @(
    'Get-TMousseEmoji',
    'Start-AutoDiscordStats','Stop-AutoDiscordStats',
    'Send-TMousseToast',
    'Start-AutoMood','Stop-AutoMood',
    'Enable-TMousseHotkeys','Disable-TMousseHotkeys',
    'Start-AutoSaveState','Stop-AutoSaveState'
)

Write-Host "KPopTMousse.Optional v$Script:ModuleVersion loaded" -ForegroundColor Cyan
