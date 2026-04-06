# ─────────────────────────────────────────────────────────────────────
# KPopStatus.psm1 v7.00
# TMousse system status and stats
# ─────────────────────────────────────────────────────────────────────

Import-Module "$PSScriptRoot\KPopTMousse.psm1"
Import-Module "$PSScriptRoot\..\KPopCommon.psm1"

$Script:StatusDataPath = Join-Path $PSScriptRoot "TMousseData"
if (-not (Test-Path $Script:StatusDataPath)) { New-Item -ItemType Directory -Path $Script:StatusDataPath | Out-Null }

function Get-TMousseStatus {
    $statsFile = Join-Path $Script:StatusDataPath "TMousseStats.json"
    if (Test-Path $statsFile) {
        try { return Get-Content $statsFile -Raw | ConvertFrom-Json } catch { Write-Log "Failed to read TMousse stats: $_" -Level WARN }
    }
    return @{ M1=@{}; M2=@{}; Relationships=@{} }
}

function Show-TMousseStatus {
    $status = Get-TMousseStatus
    Write-Log "TMousse Status: M1 Mood=$($status.M1.Mood) M2 Mood=$($status.M2.Mood)" -Level INFO
    return $status
}

Export-ModuleMember -Function Get-TMousseStatus,Show-TMousseStatus
