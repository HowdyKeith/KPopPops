# ==============================================================
# KPopTMousse.psm1 v7.00
# Core TMousse module - integrated with KPopListener, MobilePWA, Discord
# ==============================================================
$Script:ModuleVersion = "7.00"

# --- Load Dependencies ---
$requiredModules = @('KPopLog','KPopListener','KPopMobile','KPopDiscordBot')
foreach ($mod in $requiredModules) {
    if (-not (Get-Module -Name $mod)) {
        Import-Module "$PSScriptRoot\$mod.psm1" -ErrorAction Stop
    }
}

# --- TMousse State ---
if (-not $Global:TMousseState) {
    $Global:TMousseState = @{
        M1 = @{
            Mood="Happy"; Energy=100; Hunger=0; Happiness=100;
            ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0
        }
        M2 = @{
            Mood="Happy"; Energy=100; Hunger=0; Happiness=100;
            ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0
        }
        Relationship = 100
        TotalInteractions = 0
        ConsecutiveDays = 1
    }
}

# --- Internal Helpers ---
function Update-TMousseStats {
    param([string]$ID, [string]$Action)
    $mousse = $Global:TMousseState[$ID]
    if (-not $mousse) { return }

    switch ($Action) {
        "FEED" { $mousse.Hunger = [math]::Max(0, $mousse.Hunger - 20); $mousse.FeedCount++; $mousse.ActivityCount++ }
        "COFFEE" { $mousse.Energy = [math]::Min(100, $mousse.Energy + 25); $mousse.CoffeeCount++; $mousse.ActivityCount++ }
        "NAP" { $mousse.Energy = [math]::Min(100, $mousse.Energy + 40); $mousse.NapCount++; $mousse.ActivityCount++ }
        "PLAY" { $mousse.Happiness = [math]::Min(100, $mousse.Happiness + 30); $mousse.ActivityCount++ }
        "PET" { $mousse.Happiness = [math]::Min(100, $mousse.Happiness + 20); $mousse.ActivityCount++ }
    }

    # Update overall stats
    $Global:TMousseState.TotalInteractions++
    Update-Mood -TMousseID $ID
    # Notify listener
    if (Get-Command Send-TMousseEvent -ErrorAction SilentlyContinue) {
        Send-TMousseEvent -Message "$Action performed on $ID" -Level INFO -Toast
    }
}

function Update-Mood {
    param([string]$TMousseID)
    $mousse = $Global:TMousseState[$TMousseID]
    if (-not $mousse) { return }

    if ($mousse.Hunger -ge 80) { $mousse.Mood="Hungry" }
    elseif ($mousse.Energy -le 30) { $mousse.Mood="Sleepy" }
    elseif ($mousse.Happiness -ge 80) { $mousse.Mood="Excited" }
    else { $mousse.Mood="Happy" }
}

# --- Public Action Handler ---
function Process-TMousseAction {
    param([string]$TMousseID, [string]$action)
    Update-TMousseStats -ID $TMousseID -Action $action
}

# --- Reset Daily Stats ---
function Reset-TMousseDaily {
    foreach ($id in @("M1","M2")) {
        $m = $Global:TMousseState[$id]
        $m.ActivityCount = 0
        $m.FeedCount = 0
        $m.CoffeeCount = 0
        $m.NapCount = 0
    }
    $Global:TMousseState.ConsecutiveDays++
    if (Get-Command Send-TMousseEvent -ErrorAction SilentlyContinue) {
        Send-TMousseEvent -Message "Daily reset complete" -Level INFO -Toast
    }
}

# --- Integration Helpers ---
function TMousse-StatusReport {
    return $Global:TMousseState
}

function TMousse-ExportState {
    param([string]$Path)
    $Global:TMousseState | ConvertTo-Json -Depth 5 | Out-File -FilePath $Path -Encoding UTF8
}

# --- Startup Routine ---
function Start-TMousse {
    param([switch]$Listener, [switch]$Mobile, [switch]$Discord)

    if ($Listener) { Start-KPopListener -ShowToasts -ShowConsole }
    if ($Mobile) { Start-MobilePWA -Port 52201 }
    if ($Discord) { 
        if (-not $Script:DiscordWebhookUrl) {
            Write-Warning "Discord webhook not set. Call Set-DiscordWebhook first."
        }
    }

    if (Get-Command Send-TMousseEvent -ErrorAction SilentlyContinue) {
        Send-TMousseEvent -Message "TMousse v$Script:ModuleVersion started" -Level INFO -Toast
    }
}

function Stop-TMousse {
    if (Get-Command Stop-KPopListener -ErrorAction SilentlyContinue) { Stop-KPopListener }
    if (Get-Command Stop-MobilePWA -ErrorAction SilentlyContinue) { Stop-MobilePWA }
    if (Get-Command Send-TMousseEvent -ErrorAction SilentlyContinue) {
        Send-TMousseEvent -Message "TMousse v$Script:ModuleVersion stopped" -Level INFO -Toast
    }
}

# --- Export Functions ---
Export-ModuleMember -Function @(
    'Process-TMousseAction',
    'TMousse-StatusReport',
    'TMousse-ExportState',
    'Start-TMousse',
    'Stop-TMousse',
    'Reset-TMousseDaily'
)

Write-Host "KPopTMousse v$Script:ModuleVersion loaded" -ForegroundColor Cyan
