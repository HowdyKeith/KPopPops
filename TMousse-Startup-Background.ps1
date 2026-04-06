# ==============================================================
# TMousse-Startup-Background.ps1 - v7.00
# Fully backgrounded, hands-free startup
# ==============================================================

# Load loader module
$ModulePath = "C:\Path\To\Modules\KPopTMousse.Loader.psm1"
Import-Module $ModulePath -Force

# Configure Discord Webhook (optional)
$DiscordWebhook = "https://discord.com/api/webhooks/XXXXXXXXX/XXXXXXXXX"
if (Get-Command Set-DiscordWebhook -ErrorAction SilentlyContinue) {
    Set-DiscordWebhook -WebhookUrl $DiscordWebhook
}

# Start TMousse in background job
$JobName = "TMousseBackground"

# Stop any existing job with the same name
Stop-Job -Name $JobName -ErrorAction SilentlyContinue
Remove-Job -Name $JobName -Force -ErrorAction SilentlyContinue

# Start new background job
Start-Job -Name $JobName -ScriptBlock {
    param($DiscordWebhookUrl)

    # Re-import loader inside job
    $ModulePath = "C:\Path\To\Modules\KPopTMousse.Loader.psm1"
    Import-Module $ModulePath -Force

    # Initialize TMousse with all optional features
    Init-TMousse `
        -EnableConsoleLog:$false ` # console off in background
        -StartMobilePWA -MobilePort 52201 `
        -EnableDiscordAutoStats -DiscordIntervalSec 3600 `
        -EnableAutoMood -MoodIntervalSec 10 `
        -EnableHotkeys `
        -EnableAutoSave -AutoSaveIntervalSec 300

    # Initial Discord stats
    if ($DiscordWebhookUrl -and (Get-Command Send-TMousseStatsToDiscord -ErrorAction SilentlyContinue)) {
        Send-TMousseStatsToDiscord
    }

    # Keep background job alive
    while ($true) {
        Start-Sleep -Seconds 60
    }
} -ArgumentList $DiscordWebhook

Write-Host "[Background] TMousse v7.00 started in background job '$JobName'" -ForegroundColor Cyan
Write-Host "[Background] Mobile PWA on port 52201 accessible from your phone" -ForegroundColor Green
Write-Host "[Background] Use Stop-Job -Name $JobName to stop" -ForegroundColor Yellow
