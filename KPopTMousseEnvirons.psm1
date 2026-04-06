# =========================================================
#  KPopTMousseEnvirons.psm1 v600
#  Real Weather & Discord Environment Module for KPopTMousse
# =========================================================

# --- SAFE SCRIPT DIR HANDLING ---
if ($MyInvocation.MyCommand.Path) {
    $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
} else {
    $mod = Get-Module -Name KPopTMousseEnvirons -ListAvailable | Select-Object -First 1
    $ScriptDir = if ($mod) { Split-Path -Parent $mod.Path } else { (Get-Location).Path }
}

$Script:EnvironsConfigPath  = Join-Path $ScriptDir "KPopTMousse.environs.json"
$Script:EnvironsPollerHandle = $null
$Script:EnvironsPollerToken  = $null
$Script:EnvironsPollerRunspace = $null
$Script:EnvironsVersion = "600"

# Default configuration
$Script:DefaultEnvConfig = @{
    latitude  = $null
    longitude = $null
    location_name = ""
    weather_poll_minutes = 15
    mood_influence = @{
        rain_hunger_modifier = 5
        rain_energy_modifier = -2
        hot_temp_threshold = 30
        hot_energy_modifier = -3
        wind_threshold_kph = 40
        wind_happiness_modifier = -4
        clear_happiness_modifier = 3
        night_energy_decay_bonus = -1
    }
    discord = @{
        enabled = $true
        token   = ""
        channel_id = ""
    }
}

# --- LOGGING ---
function Write-EnvironsLog {
    param([string]$Text)
    $prefix = "[ENV v$Script:EnvironsVersion]"
    if (Get-Command Write-TMousseLog -ErrorAction SilentlyContinue) {
        try { Write-TMousseLog "$prefix $Text" } catch { Write-Host "$prefix $Text" }
    } else { Write-Host "$prefix $Text" }
}

# --- CONFIG LOADING/SAVING ---
function Load-EnvironsConfig {
    if (Test-Path $Script:EnvironsConfigPath) {
        try { return (Get-Content -Raw -LiteralPath $Script:EnvironsConfigPath | ConvertFrom-Json) } catch { Write-EnvironsLog "Failed to load config: $_" }
    }
    return $Script:DefaultEnvConfig
}

function Save-EnvironsConfig {
    param([hashtable]$cfg)
    try { $cfg | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $Script:EnvironsConfigPath -Encoding UTF8; Write-EnvironsLog "Environs config saved." } catch { Write-EnvironsLog "Failed to save config: $_" }
}

# --- GEOLOCATION ---
function Get-GeoFromIP {
    try {
        $resp = Invoke-RestMethod -Uri "https://ipinfo.io/json" -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
        if ($resp -and $resp.loc) {
            $parts = $resp.loc -split ','
            return @{ latitude = [double]$parts[0]; longitude = [double]$parts[1]; name = ("{0}{1}{2}" -f ($resp.city ? "$($resp.city), " : ""), ($resp.region ? "$($resp.region), " : ""), $resp.country) }
        }
    } catch { Write-EnvironsLog "IP geolocation failed: $_" }
    return $null
}

# --- OPEN-METEO API ---
function Get-OpenMeteoUrl { param([double]$lat,[double]$lon,[string]$tz="auto") ; "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true&hourly=temperature_2m,precipitation,windspeed_10m,weathercode&timezone=$tz" }

function Get-CurrentWeather {
    $cfg = Load-EnvironsConfig
    if (-not $cfg.latitude -or -not $cfg.longitude) {
        $geo = Get-GeoFromIP
        if ($geo) { $cfg.latitude=$geo.latitude; $cfg.longitude=$geo.longitude; $cfg.location_name=$geo.name; Save-EnvironsConfig -cfg $cfg; Write-EnvironsLog "Using IP coords: $($cfg.latitude),$($cfg.longitude) ($($cfg.location_name))" } else { Write-EnvironsLog "No coords configured and IP geolocation failed."; return $null }
    }

    try {
        $url = Get-OpenMeteoUrl -lat $cfg.latitude -lon $cfg.longitude
        Write-EnvironsLog "Querying weather: $url"
        $resp = Invoke-RestMethod -Uri $url -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
        if ($resp -and $resp.current_weather) {
            $cw = $resp.current_weather
            $wind = $cw.windspeed
            if ($wind -lt 50 -and $wind -gt 0) { $wind *= 3.6 }
            return @{ latitude=$cfg.latitude; longitude=$cfg.longitude; location_name=$cfg.location_name; fetched=(Get-Date); current=@{ temperature_c=[math]::Round($cw.temperature,1); windspeed_kph=[math]::Round($wind,1); weathercode=$cw.weathercode; time=$cw.time }; raw=$resp }
        } else { Write-EnvironsLog "Open-Meteo response missing current_weather." }
    } catch { Write-EnvironsLog "Get-CurrentWeather failed: $_" }
    return $null
}

# --- WEATHER → MOOD ---
function Get-WeatherMoodInfluence { param([hashtable]$weather,[hashtable]$modifiers)
    $influence=@{ energy_delta=0; hunger_delta=0; happiness_delta=0; direct_mood=$null; notes=@() }
    if (-not $weather) { return $influence }
    $temp=[double]($weather.temperature_c); $wind=[double]($weather.windspeed_kph); $precip=if ($weather.ContainsKey('precipitation')) {[double]$weather.precipitation}else{0}
    if ($precip -gt 0.5) { $influence.hunger_delta+=$modifiers.rain_hunger_modifier; $influence.energy_delta+=$modifiers.rain_energy_modifier; $influence.happiness_delta+=-1; $influence.direct_mood="Sleepy"; $influence.notes+="Precipitation detected" } else { $influence.happiness_delta+=$modifiers.clear_happiness_modifier; $influence.notes+="Clear weather" }
    if ($temp -ge $modifiers.hot_temp_threshold) { $influence.energy_delta+=$modifiers.hot_energy_modifier; $influence.happiness_delta+=-1; $influence.notes+="Hot temperature" }
    if ($wind -ge $modifiers.wind_threshold_kph) { $influence.happiness_delta+=$modifiers.wind_happiness_modifier; $influence.notes+="High wind" }
    $hour=(Get-Date).Hour; if ($hour -lt 6 -or $hour -ge 22) { $influence.energy_delta+=$modifiers.night_energy_decay_bonus; $influence.notes+="Night-time decay" }
    return $influence
}

# --- APPLY ENVIRONMENTAL EFFECTS ---
function Update-TMousseEnvironment {
    param([switch]$Force)
    if (-not (Get-Variable -Name TMousseState -Scope Global -ErrorAction SilentlyContinue)) { Write-EnvironsLog "TMousseState not present."; return $null }
    $cfg=Load-EnvironsConfig; $mods=$cfg.mood_influence; if (-not $mods) { $mods=$Script:DefaultEnvConfig.mood_influence }
    $weatherBundle=Get-CurrentWeather; if (-not $weatherBundle) { Write-EnvironsLog "Weather fetch failed."; return $null }
    $current=$weatherBundle.current; $influence=Get-WeatherMoodInfluence -weather $current -modifiers $mods
    foreach ($id in "M1","M2") {
        try { $state=$Global:TMousseState[$id]; if (-not $state) { continue }; $state.Energy=[math]::Clamp($state.Energy+$influence.energy_delta,0,100); $state.Hunger=[math]::Clamp($state.Hunger+$influence.hunger_delta,0,100); $state.Happiness=[math]::Clamp($state.Happiness+$influence.happiness_delta,0,100); if ($influence.direct_mood -and $state.Mood -notin @("Panicked","Excited")) { $state.Mood=$influence.direct_mood }; $state.LastActivity=Get-Date } catch { Write-EnvironsLog "Failed to apply environment to $id: $_" }
    }
    if (Get-Command Save-TMousseState -ErrorAction SilentlyContinue) { try { Save-TMousseState } catch { Write-EnvironsLog "Save error: $_" } }
    $result=@{ fetched=$weatherBundle.fetched; location=$weatherBundle.location_name; coords=@{lat=$weatherBundle.latitude;lon=$weatherBundle.longitude}; current=$current; influence=$influence; applied_to=@("M1","M2") }
    Write-EnvironsLog "Environment update applied: $($influence|ConvertTo-Json -Compress)"
    return $result
}

# --- CONFIG HELPERS ---
function Set-EnvLocation { param([double]$latitude,[double]$longitude,[string]$name) ; if (-not $latitude -or -not $longitude) { throw "Latitude and Longitude required." }; $cfg=Load-EnvironsConfig; $cfg.latitude=$latitude; $cfg.longitude=$longitude; if ($name) { $cfg.location_name=$name }; Save-EnvironsConfig -cfg $cfg; Write-EnvironsLog "Location set: $latitude,$longitude ($name)"; return $cfg }
function Get-EnvConfig { Load-EnvironsConfig }

# --- POLLER ---
function Start-EnvironsPoller { param([int]$minutes=15)
    if ($Script:EnvironsPollerHandle) { Write-EnvironsLog "Poller already running."; return }
    $cfg=Load-EnvironsConfig; if ($minutes -and $minutes -ne $cfg.weather_poll_minutes) { $cfg.weather_poll_minutes=$minutes; Save-EnvironsConfig -cfg $cfg }
    $Script:EnvironsPollerToken=[System.Threading.CancellationTokenSource]::new()
    $ps=[powershell]::Create()
    $sb={ param($minutes,$token) while (-not $token.IsCancellationRequested) { try { Update-TMousseEnvironment -Force } catch { Write-Host "[PollerError] $_" }; for ($i=0;$i -lt ($minutes*6);$i++) { if ($token.IsCancellationRequested) { break }; Start-Sleep -Seconds 10 } } }
    $ps.AddScript($sb).AddArgument($cfg.weather_poll_minutes).AddArgument($Script:EnvironsPollerToken.Token)|Out-Null
    $Script:EnvironsPollerHandle=$ps.BeginInvoke(); $Script:EnvironsPollerRunspace=$ps
    Write-EnvironsLog "Started environs poller (every $($cfg.weather_poll_minutes) min)."
}

function Stop-EnvironsPoller {
    if (-not $Script:EnvironsPollerToken) { Write-EnvironsLog "No poller running."; return }
    try { $Script:EnvironsPollerToken.Cancel(); Start-Sleep -Milliseconds 200; if ($Script:EnvironsPollerRunspace) { try { $Script:EnvironsPollerRunspace.Stop(); $Script:EnvironsPollerRunspace.Dispose() } catch {} }; $Script:EnvironsPollerHandle=$null; $Script:EnvironsPollerToken=$null; Write-EnvironsLog "Stopped environs poller." } catch { Write-EnvironsLog "Failed to stop poller: $_" }
}

# --- EXPORTS ---
Export-ModuleMember -Function @(
    'Get-EnvConfig','Set-EnvLocation','Get-CurrentWeather','Update-TMousseEnvironment','Start-EnvironsPoller','Stop-EnvironsPoller'
)

Write-EnvironsLog "KPopTMousseEnvirons v$Script:EnvironsVersion loaded successfully."
