# =========================================================
#  TMousseStartup.ps1 v600
#  Main Startup Script for KPopTMousse
# =========================================================

# --- LOAD MODULES ---
$modules = @(
    "KPopTMousseEnvirons",
    "KPopWebDashboard",
    "MsgBoxWinRT"
)

foreach ($mod in $modules) {
    try { Import-Module "$PSScriptRoot\$mod.psm1" -Force -ErrorAction Stop } catch { Write-Host "Failed to load $mod: $_" }
}

# --- INIT STATE ---
if (-not (Get-Variable -Name TMousseState -Scope Global -ErrorAction SilentlyContinue)) {
    $Global:TMousseState = @{
        M1 = @{ Energy=50; Hunger=50; Happiness=50; Mood="Neutral"; LastActivity=Get-Date }
        M2 = @{ Energy=50; Hunger=50; Happiness=50; Mood="Neutral"; LastActivity=Get-Date }
    }
}

# --- START ENVIRONMENTS POLLER ---
Start-EnvironsPoller -minutes 15

# --- START WEB DASHBOARD ---
Start-WebDashboard -Port 8080

# --- SHOW STARTUP TOASTS ---
if (Get-Command Show-TMousseToast -ErrorAction SilentlyContinue) {
    Show-TMousseToast -Title "Startup" -Message "KPopTMousse listener initializing..." -ProgressStyle
    Show-TMousseToast -Title "WebDashboard" -Message "Dashboard available on http://localhost:8080" -Link "http://localhost:8080"
    Show-TMousseToast -Title "Listener Live" -Message "TMousse listener is live!" -Native
}

# --- OPTIONAL DISCORD INTEGRATION ---
$envCfg = Get-EnvConfig
if ($envCfg.discord.enabled -and $envCfg.discord.token) {
    try {
        Write-Host "[Discord] Sending startup message to channel $($envCfg.discord.channel_id)"
        # Placeholder: actual Discord bot message call here
    } catch { Write-Host "Discord startup message failed: $_" }
}

Write-Host "TMousse startup complete. Environment poller and web dashboard running."
