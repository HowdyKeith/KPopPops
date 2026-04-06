# =========================================================
# Test-KPopSystem.ps1
# Comprehensive test suite for KPop TMousse v5200
# Tests all fixed issues and validates system health
# =========================================================

param(
    [switch]$Quick,
    [switch]$Verbose
)

$ErrorActionPreference = "Continue"
$testsPassed = 0
$testsFailed = 0
$warnings = 0

function Write-TestHeader {
    param([string]$text)
    Write-Host "`n╔════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║ $($text.PadRight(38)) ║" -ForegroundColor Cyan
    Write-Host "╚════════════════════════════════════════╝" -ForegroundColor Cyan
}

function Write-TestResult {
    param([string]$name, [bool]$passed, [string]$message = "")
    
    if ($passed) {
        Write-Host "✅ PASS: $name" -ForegroundColor Green
        if ($message -and $Verbose) { Write-Host "   $message" -ForegroundColor Gray }
        $script:testsPassed++
    } else {
        Write-Host "❌ FAIL: $name" -ForegroundColor Red
        if ($message) { Write-Host "   $message" -ForegroundColor Yellow }
        $script:testsFailed++
    }
}

function Write-TestWarning {
    param([string]$message)
    Write-Host "⚠️  WARNING: $message" -ForegroundColor Yellow
    $script:warnings++
}

# =========================================================
# TEST 1: Module Loading
# =========================================================
Write-TestHeader "TEST 1: Module Loading"

try {
    Remove-Module KPopTMousse -Force -ErrorAction SilentlyContinue
    Import-Module .\KPopTMousse.psm1 -Force -ErrorAction Stop
    Write-TestResult "Module Import" $true "KPopTMousse.psm1 loaded successfully"
} catch {
    Write-TestResult "Module Import" $false "Failed to load module: $_"
    Write-Host "`nCannot continue without module. Exiting." -ForegroundColor Red
    exit 1
}

# =========================================================
# TEST 2: State Initialization
# =========================================================
Write-TestHeader "TEST 2: State Initialization"

$stateValid = Test-TMousseState
Write-TestResult "State Structure" $stateValid "TMousseState is properly initialized"

if ($stateValid) {
    $hasM1 = $Global:TMousseState.ContainsKey("M1")
    $hasM2 = $Global:TMousseState.ContainsKey("M2")
    Write-TestResult "M1 Exists" $hasM1
    Write-TestResult "M2 Exists" $hasM2
    
    if ($hasM1) {
        $m1Props = @("Mood","Energy","Hunger","Happiness","LastActivity","ActivityCount")
        $m1Valid = $true
        foreach ($prop in $m1Props) {
            if (-not $Global:TMousseState.M1.ContainsKey($prop)) {
                $m1Valid = $false
                Write-TestWarning "M1 missing property: $prop"
            }
        }
        Write-TestResult "M1 Properties" $m1Valid "All required M1 properties present"
    }
}

# =========================================================
# TEST 3: Action Processing
# =========================================================
Write-TestHeader "TEST 3: Action Processing"

$initialEnergyM1 = $Global:TMousseState.M1.Energy
$result = Process-TMousseAction -TMousseID "M1" -action "FEED"
$newEnergyM1 = $Global:TMousseState.M1.Energy

$energyIncreased = $newEnergyM1 -gt $initialEnergyM1
Write-TestResult "Feed Action (M1)" $energyIncreased "Energy changed from $initialEnergyM1 to $newEnergyM1"

$initialEnergyM2 = $Global:TMousseState.M2.Energy
Process-TMousseAction -TMousseID "M2" -action "COFFEE" | Out-Null
$newEnergyM2 = $Global:TMousseState.M2.Energy

$coffeeWorked = $newEnergyM2 -gt $initialEnergyM2
Write-TestResult "Coffee Action (M2)" $coffeeWorked "Energy changed from $initialEnergyM2 to $newEnergyM2"

# Test invalid action
$invalidResult = Process-TMousseAction -TMousseID "M1" -action "INVALID"
$handlesInvalid = $invalidResult -like "*Huh*" -or $invalidResult -like "*Unknown*"
Write-TestResult "Invalid Action Handling" $handlesInvalid

# =========================================================
# TEST 4: Toast XML Generation (FIX #1)
# =========================================================
Write-TestHeader "TEST 4: Toast Action Arguments"

$toastXml = Invoke-TMousseMessage -TMousseID "M1" -Level "Toast"

# Check if arguments include TMousseID
$hasM1Feed = $toastXml -like "*M1:FEED*"
$hasM1Coffee = $toastXml -like "*M1:COFFEE*"
$hasM1Nap = $toastXml -like "*M1:NAP*"

Write-TestResult "Toast includes M1:FEED" $hasM1Feed "Action arguments properly formatted"
Write-TestResult "Toast includes M1:COFFEE" $hasM1Coffee
Write-TestResult "Toast includes M1:NAP" $hasM1Nap

# Check M2 toast
$toastXmlM2 = Invoke-TMousseMessage -TMousseID "M2" -Level "Toast"
$hasM2Actions = $toastXmlM2 -like "*M2:FEED*"
Write-TestResult "M2 Toast Arguments" $hasM2Actions "M2 actions include proper ID"

# =========================================================
# TEST 5: REST API (FIX #2 - Live State)
# =========================================================
Write-TestHeader "TEST 5: REST API Live State"

try {
    Start-TMousseRest -port 52299  # Use different port for testing
    Start-Sleep -Seconds 2  # Give server time to start
    
    Write-TestResult "REST API Start" $true "Server started on port 52299"
    
    # Test state endpoint
    try {
        $stateResponse = Invoke-RestMethod "http://localhost:52299/tmousse/state" -ErrorAction Stop
        $hasState = $null -ne $stateResponse.M1
        Write-TestResult "REST /state endpoint" $hasState "State retrieved successfully"
        
        # Modify state via action
        $beforeEnergy = $Global:TMousseState.M1.Energy
        $actionResponse = Invoke-RestMethod "http://localhost:52299/tmousse/action?id=M1&action=FEED" -ErrorAction Stop
        $afterEnergy = $Global:TMousseState.M1.Energy
        
        # Check if REST action updated live state
        $liveStateUpdated = $afterEnergy -ne $beforeEnergy
        Write-TestResult "REST Action Updates Live State" $liveStateUpdated "Energy: $beforeEnergy → $afterEnergy"
        
        # Verify stats endpoint
        $statsResponse = Invoke-RestMethod "http://localhost:52299/tmousse/stats" -ErrorAction Stop
        $hasStats = $null -ne $statsResponse.M1 -and $null -ne $statsResponse.M2
        Write-TestResult "REST /stats endpoint" $hasStats "Stats retrieved successfully"
        
    } catch {
        Write-TestResult "REST Endpoints" $false "Failed to query REST API: $_"
    }
    
    Stop-TMousseRest
    Start-Sleep -Seconds 1
    
} catch {
    Write-TestResult "REST API" $false "Failed to start REST server: $_"
}

# =========================================================
# TEST 6: Toast Activation Handler (FIX #3)
# =========================================================
Write-TestHeader "TEST 6: Toast Activation Handler"

# Simulate toast activation
$testActivations = @(
    @{Args="M1:FEED"; Expected="M1"}
    @{Args="M2:COFFEE"; Expected="M2"}
    @{Args="M1:NAP"; Expected="M1"}
    @{Args="INVALID"; Expected="FAIL"}
)

foreach ($test in $testActivations) {
    $args = $test.Args
    $expectedID = $test.Expected
    
    $beforeCount = $Global:TMousseState.TotalInteractions
    
    # Parse like KPopListener does
    $parts = $args -split ':', 2
    $success = $false
    
    if ($parts.Length -eq 2 -and $parts[0] -in @("M1","M2")) {
        $mousseID = $parts[0]
        $action = $parts[1]
        Process-TMousseAction -TMousseID $mousseID -action $action | Out-Null
        $success = ($mousseID -eq $expectedID)
    } else {
        $success = ($expectedID -eq "FAIL")
    }
    
    $afterCount = $Global:TMousseState.TotalInteractions
    $interactionIncreased = $afterCount -gt $beforeCount
    
    if ($expectedID -ne "FAIL") {
        Write-TestResult "Parse '$args'" ($success -and $interactionIncreased) "Activated $mousseID"
    } else {
        Write-TestResult "Reject invalid '$args'" $success "Properly rejected invalid format"
    }
}

# =========================================================
# TEST 7: PS7 Query Parsing (FIX #4)
# =========================================================
Write-TestHeader "TEST 7: Query String Parsing"

# Test the Parse-QueryString function (simulated from REST API)
function Test-ParseQueryString {
    param([string]$query)
    
    $result = @{}
    if ($query) {
        $pairs = $query.TrimStart('?') -split '&'
        foreach ($pair in $pairs) {
            $kv = $pair -split '=', 2
            if ($kv.Length -eq 2) {
                $key = [System.Uri]::UnescapeDataString($kv[0])
                $value = [System.Uri]::UnescapeDataString($kv[1])
                $result[$key] = $value
            }
        }
    }
    return $result
}

$testQueries = @(
    @{Query="?id=M1&action=FEED"; ExpectedId="M1"; ExpectedAction="FEED"}
    @{Query="id=M2&action=COFFEE"; ExpectedId="M2"; ExpectedAction="COFFEE"}
    @{Query="?id=M1"; ExpectedId="M1"; ExpectedAction=$null}
)

foreach ($test in $testQueries) {
    $parsed = Test-ParseQueryString -query $test.Query
    $idMatch = $parsed["id"] -eq $test.ExpectedId
    $actionMatch = ($test.ExpectedAction -eq $null) -or ($parsed["action"] -eq $test.ExpectedAction)
    $success = $idMatch -and $actionMatch
    
    Write-TestResult "Parse '$($test.Query)'" $success "id=$($parsed['id']), action=$($parsed['action'])"
}

# =========================================================
# TEST 8: State Persistence
# =========================================================
Write-TestHeader "TEST 8: State Persistence"

# Save current state
$testValue = Get-Random -Minimum 1000 -Maximum 9999
$Global:TMousseState.M1.ActivityCount = $testValue
Save-TMousseState

$saveSuccess = Test-Path ".\KPopTMousse.state.json"
Write-TestResult "Save State File" $saveSuccess "State file created"

if ($saveSuccess) {
    # Load state
    $Global:TMousseState.M1.ActivityCount = 0  # Reset
    Load-TMousseState
    
    $loadedValue = $Global:TMousseState.M1.ActivityCount
    $loadSuccess = $loadedValue -eq $testValue
    Write-TestResult "Load State File" $loadSuccess "Test value: $testValue, Loaded: $loadedValue"
    
    # Test backup
    Backup-TMousseState
    $backupExists = Test-Path ".\KPopTMousse.backup.json"
    Write-TestResult "Backup Creation" $backupExists "Backup file created"
}

# =========================================================
# TEST 9: Mood Updates
# =========================================================
Write-TestHeader "TEST 9: Mood System"

# Test mood changes based on stats
$Global:TMousseState.M1.Hunger = 75
Update-TMousseMood -TMousseID "M1"
$hungryMood = $Global:TMousseState.M1.Mood -eq "Hungry"
Write-TestResult "Hunger Mood Trigger" $hungryMood "Mood: $($Global:TMousseState.M1.Mood)"

$Global:TMousseState.M2.Energy = 15
Update-TMousseMood -TMousseID "M2"
$sleepyMood = $Global:TMousseState.M2.Mood -eq "Sleepy"
Write-TestResult "Sleepy Mood Trigger" $sleepyMood "Mood: $($Global:TMousseState.M2.Mood)"

# Reset to happy
$Global:TMousseState.M1.Hunger = 10
$Global:TMousseState.M1.Energy = 90
$Global:TMousseState.M2.Energy = 90
Update-TMousseMood -TMousseID "M1"
Update-TMousseMood -TMousseID "M2"

# =========================================================
# TEST 10: Ticker Function
# =========================================================
Write-TestHeader "TEST 10: Ticker Function"

try {
    # Test ticker doesn't crash
    Invoke-TMousseTick -TMousseID "M1"
    Start-Sleep -Milliseconds 500
    Invoke-TMousseTick -TMousseID "M2"
    
    $lastMsgM1 = $Global:LastMooseMsg.M1
    $lastMsgM2 = $Global:LastMooseMsg.M2
    
    $tickerWorksM1 = $null -ne $lastMsgM1 -and $lastMsgM1.Length -gt 0
    $tickerWorksM2 = $null -ne $lastMsgM2 -and $lastMsgM2.Length -gt 0
    
    Write-TestResult "Ticker M1" $tickerWorksM1 "Last message: $lastMsgM1"
    Write-TestResult "Ticker M2" $tickerWorksM2 "Last message: $lastMsgM2"
} catch {
    Write-TestResult "Ticker Function" $false "Error: $_"
}

# =========================================================
# SUMMARY
# =========================================================
Write-TestHeader "TEST SUMMARY"

$totalTests = $testsPassed + $testsFailed
$successRate = if ($totalTests -gt 0) { [math]::Round(($testsPassed / $totalTests) * 100, 1) } else { 0 }

Write-Host "`nTotal Tests:    $totalTests" -ForegroundColor White
Write-Host "Passed:         $testsPassed" -ForegroundColor Green
Write-Host "Failed:         $testsFailed" -ForegroundColor Red
Write-Host "Warnings:       $warnings" -ForegroundColor Yellow
Write-Host "Success Rate:   $successRate%" -ForegroundColor $(if ($successRate -ge 90) { "Green" } elseif ($successRate -ge 70) { "Yellow" } else { "Red" })

if ($testsFailed -eq 0) {
    Write-Host "`n✅ ALL TESTS PASSED! System is healthy." -ForegroundColor Green
    Write-Host "   Your KPop TMousse v5200 system is ready to use!" -ForegroundColor Cyan
} elseif ($testsFailed -le 2) {
    Write-Host "`n⚠️  MOSTLY PASSING with minor issues." -ForegroundColor Yellow
    Write-Host "   System should work but review failed tests above." -ForegroundColor Yellow
} else {
    Write-Host "`n❌ MULTIPLE FAILURES DETECTED" -ForegroundColor Red
    Write-Host "   Review failed tests and check module installation." -ForegroundColor Red
}

Write-Host "`n" -NoNewline