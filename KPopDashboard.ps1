# =========================================================
# KPopDashboard.psm1 v701
# Web Dashboard for KPopListener + TMousse
# =========================================================

Import-Module "$PSScriptRoot\..\KPopCommon.psm1"
Import-Module "$PSScriptRoot\..\TMousse\KPopTMousseStatus.psm1"

$Script:DashboardPort = 8080
$Script:DashboardListener = $null

function Start-KPopDashboard {
    param([int]$Port=8080)

    if ($Script:DashboardListener) {
        Write-Log "Dashboard already running." "WARN"
        return
    }

    $listener = [System.Net.HttpListener]::new()
    $listener.Prefixes.Add("http://*:$Port/")
    try { $listener.Start(); Write-Log "Dashboard started on port $Port" "INFO" } catch { Write-Log "Failed to start listener: $_" "ERROR"; return }

    $Script:DashboardListener = $listener

    $ps = [powershell]::Create()
    $sb = {
        param($listener)
        while ($listener.IsListening) {
            try {
                $ctx = $listener.GetContext()
                $req = $ctx.Request
                $res = $ctx.Response
                $res.Headers.Add("Content-Type","text/html; charset=utf-8")

                # Generate full HTML
                $TMousseStats = Get-TMousseStats | ConvertTo-Json -Depth 6
                $html = @"
<!DOCTYPE html>
<html lang='en'>
<head>
<meta charset='UTF-8'>
<title>KPop TMousse Dashboard</title>
<style>
body { font-family:Segoe UI,sans-serif; margin:20px; }
nav { margin-bottom:20px; }
nav button { margin-right:10px; padding:8px; }
.tab { display:none; }
.tab.active { display:block; }
.card { border:1px solid #ccc; padding:10px; margin:10px 0; border-radius:6px; box-shadow:1px 1px 5px rgba(0,0,0,0.1); }
</style>
</head>
<body>
<h1>KPop TMousse Dashboard</h1>
<nav>
<button onclick='showTab("listener")'>Listener</button>
<button onclick='showTab("tmousse")'>TMousse</button>
<button onclick='showTab("relationships")'>Relationships</button>
</nav>

<div id='listener' class='tab active'>
<h2>Listener Stats</h2>
<pre id='listenerStats'>Loading...</pre>
</div>

<div id='tmousse' class='tab'>
<h2>TMousse Stats</h2>
<pre id='tmousseStats'>$TMousseStats</pre>
</div>

<div id='relationships' class='tab'>
<h2>M1/M2 Relationships</h2>
<pre id='relationships'>Loading...</pre>
</div>

<script>
function showTab(name){
    document.querySelectorAll('.tab').forEach(t=>t.classList.remove('active'));
    document.getElementById(name).classList.add('active');
}

async function fetchStats(){
    try {
        const resp = await fetch('/tmousse.json');
        const data = await resp.json();
        document.getElementById('tmousseStats').innerText = JSON.stringify(data, null,2);
    } catch(e){ console.log(e); }
}

setInterval(fetchStats,3000);
</script>

</body>
</html>
"@

                $buf = [Text.Encoding]::UTF8.GetBytes($html)
                $res.ContentLength64 = $buf.Length
                $res.OutputStream.Write($buf,0,$buf.Length)
                $res.Close()
            } catch { Start-Sleep -Milliseconds 100 }
        }
    }
    $ps.AddScript($sb).AddArgument($listener) | Out-Null
    $Script:DashboardRunspace = $ps.BeginInvoke()
}

function Stop-KPopDashboard {
    if ($Script:DashboardListener) {
        try { $Script:DashboardListener.Stop(); $Script:DashboardListener.Close(); Write-Log "Dashboard stopped." "INFO" } catch {}
        $Script:DashboardListener = $null
    }
}

Export-ModuleMember -Function Start-KPopDashboard,Stop-KPopDashboard
Write-Log "KPopDashboard v701 loaded." "INFO"
