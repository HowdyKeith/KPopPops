# KPopTMousseCore.psm1 v4001 (updated)
# Core logic for the Dual TMousse system - state, persistence, moods, action processing

# --- SAFE SCRIPT DIR HANDLING ---
if ($MyInvocation.MyCommand.Path) {
    $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    $mod = Get-Module -Name KPopTMousseCore -ListAvailable | Select-Object -First 1
    $ScriptDir = if ($mod) { Split-Path -Parent $mod.Path } else { (Get-Location).Path }
}
$Script:StatePath  = Join-Path $ScriptDir "KPopTMousse.state.json"
$Script:BackupPath = Join-Path $ScriptDir "KPopTMousse.backup.json"

# --- STATE INITIALIZATION ---
if (-not $Global:TMousseState) {
    $Global:TMousseState = @{
        M1 = @{ Mood="Happy"; Energy=92; Hunger=10; Happiness=85; LastActivity=Get-Date; ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0; MoodDuration=0; Nickname="M1" }
        M2 = @{ Mood="Happy"; Energy=80; Hunger=15; Happiness=80; LastActivity=Get-Date; ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0; MoodDuration=0; Nickname="M2" }
        Relationship = 50
        LastInteractionDate = (Get-Date).Date
        ConsecutiveDays = 0
        TotalInteractions = 0
    }
    $Global:LastMooseMsg = @{ M1=""; M2="" }
    Write-Host "[TMousseCore] State initialized." -ForegroundColor Green
}

# --- GUARANTEE GLOBAL VISIBILITY ---
if (-not (Test-Path Variable:\TMousseState)) {
    Set-Variable -Name TMousseState -Value $Global:TMousseState -Scope Global -Force
}

# --- PERSONALITY TRAITS ---
$Global:PersonalityTraits = @{
    M1 = @{ Type="Energetic"; Chattiness=8; Loyalty=9; Patience=5; Humor=7 }
    M2 = @{ Type="Quirky";    Chattiness=7; Loyalty=8; Patience=8; Humor=9 }
}

# --- MESSAGES ---
$Global:MooseMessages = @{
    Happy = @("Dance break! 💃","Loading… patience is a virtue","Coffee consumption rate: 9000%","Virtual hugs dispatched","✨ Sparkle mode activated ✨")
    Hungry = @("Feed me! 🍔","Hunger level: Critical","My stomach is growling in binary","Emergency snack required!")
    Sleepy = @("Mousse yawning…","Nap taken. Zzz…","Five more minutes...","😴 Dreamland awaits...")
    Grumpy = @("Not in the mood","Grumble grumble...","Everything is terrible today","Harrumph!")
    Playful = @("Let's play!","Boop! Gotcha!","Race you to the recycle bin!","Wheeeee! 🎢")
    Excited = @("OMG OMG OMG!","YESSSSS! 🎉","Best day EVER!","⭐ STELLAR! ⭐")
    Loving = @("You're the best!","Sending virtual hugs 🤗","You complete my code","💕 Best human ever! 💕")
}

# --- DIALOGUE ---
$Global:DialogueLines = @{
    M1toM2 = @(
        "Hey M2, race you to 100 energy!",
        "You're looking extra quirky today!",
        "Let's do a duet! 🎤",
        "M2, stop hogging the coffee!"
    )
    M2toM1 = @(
        "M1, you're too hyper! Calm down!",
        "I just invented a new dance move~",
        "Only 3 coffees? Amateur.",
        "M1, pet me first!"
    )
}

# --- SAVE / LOAD STATE ---
function Save-TMousseState {
    try {
        foreach ($id in "M1","M2") { $Global:TMousseState[$id].LastActivity = Get-Date }
        $Global:TMousseState | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $Script:StatePath -Encoding UTF8
        Write-Host "[TMousseCore] State saved to $Script:StatePath" -ForegroundColor Cyan
    } catch {
        Write-Host "[TMousseCore] Save failed: $_" -ForegroundColor Red
    }
}

function Load-TMousseState {
    if (Test-Path $Script:StatePath) {
        try {
            $s = Get-Content -Raw -LiteralPath $Script:StatePath | ConvertFrom-Json
            foreach ($id in "M1","M2") {
                if ($s.$id) {
                    foreach ($k in $s.$id.PSObject.Properties.Name) {
                        $Global:TMousseState[$id][$k] = $s.$id.$k
                    }
                    # Re-cast LastActivity to DateTime if it was saved as string
                    if ($s.$id.LastActivity) {
                        try { $Global:TMousseState[$id].LastActivity = [datetime]$s.$id.LastActivity } catch { $Global:TMousseState[$id].LastActivity = Get-Date }
                    }
                }
            }
            foreach ($k in "Relationship","LastInteractionDate","ConsecutiveDays","TotalInteractions") {
                if ($s.$k) {
                    if ($k -eq "LastInteractionDate") {
                        try { $Global:TMousseState[$k] = [datetime]$s.$k } catch { $Global:TMousseState[$k] = (Get-Date).Date }
                    } else {
                        $Global:TMousseState[$k] = $s.$k
                    }
                }
            }
            Write-Host "[TMousseCore] State loaded." -ForegroundColor Green
        } catch {
            Write-Host "[TMousseCore] Load failed: $_" -ForegroundColor Yellow
        }
    } else {
        Write-Host "[TMousseCore] No saved state found; using defaults." -ForegroundColor DarkYellow
    }
}
Load-TMousseState

# --- ACTIONS ---
function Process-TMousseAction {
    param([string]$TMousseID="M1",[string]$action)
    $state = $Global:TMousseState[$TMousseID]
    if (-not $state) {
        Write-Host "[TMousseCore] ERROR: Invalid TMousse ID '$TMousseID'." -ForegroundColor Red
        return
    }

    $text = ""
    switch ($action.ToUpper()) {
        "FEED"  { $state.Hunger=[Math]::Max(0,$state.Hunger-30); $state.Energy=[Math]::Min(100,$state.Energy+12); $state.Happiness=[Math]::Min(100,$state.Happiness+5); $state.FeedCount++; $text="Yum! +12 Energy" }
        "COFFEE"{ $state.Energy=[Math]::Min(100,$state.Energy+25); $state.Happiness=[Math]::Min(100,$state.Happiness+10); $state.CoffeeCount++; $text="☕ POWER! +25 Energy" }
        "NAP"   { $state.Energy=[Math]::Min(100,$state.Energy+30); $state.Hunger=[Math]::Min(100,$state.Hunger+10); $state.NapCount++; $text="Zzz… +30 Energy" }
        "PLAY"  { $state.Energy=[Math]::Max(0,$state.Energy-10); $state.Happiness=[Math]::Min(100,$state.Happiness+15); $text="Wheee! +15 Happiness" }
        "PET"   { $state.Happiness=[Math]::Min(100,$state.Happiness+5); $text="*purrs*" }
        default { $text="Huh?" }
    }

    # Dialogue chance
    if ($action -notin "PET") {
        $other = if ($TMousseID -eq "M1") { "M2" } else { "M1" }
        if ((Get-Random -Max 100) -lt 30) {
            $line = if ($TMousseID -eq "M1") { ($Global:DialogueLines.M1toM2 | Get-Random) } else { ($Global:DialogueLines.M2toM1 | Get-Random) }
            Write-Host "[$other] $line" -ForegroundColor Magenta
        }
    }

    $Global:TMousseState.TotalInteractions++
    $state.ActivityCount++
    Save-TMousseState
    return $text
}

# --- TICK (MOOD DECAY + MESSAGE UPDATE) ---
function Invoke-TMousseTick {
    param([string]$TMousseID="M1")
    $state = $Global:TMousseState[$TMousseID]
    if (-not $state) {
        Write-Host "[TMousseCore] WARNING: State not found for $TMousseID." -ForegroundColor Yellow
        return
    }

    $timeSince = (Get-Date) - $state.LastActivity
    if ($timeSince.TotalMinutes -gt 5) {
        $state.Energy = [Math]::Max(0, $state.Energy - 1)
        $state.Hunger = [Math]::Min(100, $state.Hunger + 2)
        $state.LastActivity = Get-Date
    }

    $mood = if ($state.Mood -and $Global:MooseMessages.ContainsKey($state.Mood)) { $state.Mood } else { "Happy" }
    $msg  = ($Global:MooseMessages[$mood] | Get-Random)
    $Global:LastMooseMsg[$TMousseID] = $msg
    Write-Host -NoNewline ("`r[$TMousseID] " + $msg).PadRight(60)
}

# --- VALIDATION HELPER ---
function Test-TMousseState {
    if (-not $Global:TMousseState) { return $false }
    foreach ($id in "M1","M2") {
        if (-not $Global:TMousseState.ContainsKey($id)) { return $false }
    }
    return $true
}

# --- EXPORTS ---
Export-ModuleMember -Function Process-TMousseAction, Invoke-TMousseTick, Save-TMousseState, Load-TMousseState, Test-TMousseState
