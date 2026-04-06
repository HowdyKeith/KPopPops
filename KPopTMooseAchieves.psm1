# KPopTMooseAchieves.psm1 v7.20
# Achievements and presets for TMousse

$script:ModuleVersion = "7.20"
$script:AchievesPath = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "tm_achievements.json"

if (-not (Test-Path $script:AchievesPath)) {
    $default = @(
        @{ id = "first_feed"; name="First Feed"; desc="Fed a TMousse for the first time"; unlocked=$false },
        @{ id = "streak_day"; name="Daily Streak"; desc="Interacted for 7 consecutive days"; unlocked=$false }
    )
    $default | ConvertTo-Json -Depth 4 | Out-File $script:AchievesPath -Encoding UTF8
}

function Get-Achievements {
    return (Get-Content $script:AchievesPath -Raw | ConvertFrom-Json)
}

function Unlock-Achievement {
    param([string]$Id)
    $arr = Get-Achievements
    $found = $false
    foreach ($a in $arr) {
        if ($a.id -eq $Id) { $a.unlocked = $true; $found = $true }
    }
    if ($found) { $arr | ConvertTo-Json -Depth 4 | Out-File $script:AchievesPath -Encoding UTF8 }
    return $found
}

Export-ModuleMember -Function Get-Achievements, Unlock-Achievement
