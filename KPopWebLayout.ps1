# =====================================================================
# KPopWebLayout.ps1 v10.0
# Full HTML layout for KPop TMousse Dashboard
# Serves 3 DHTML tabs: Live View, TMousse, Listener
# Editable via script; no standalone files required
# =====================================================================

$Script:DashboardHTML = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>KPop TMousse Dashboard v10.0</title>
<style>
body { font-family: Segoe UI, sans-serif; background:#f0f0f0; margin:0; padding:0; }
header { background:#333; color:#fff; padding:10px; text-align:center; }
nav { display:flex; background:#444; }
nav button { flex:1; padding:10px; cursor:pointer; background:#444; color:#fff; border:none; outline:none; }
nav button.active { background:#666; }
section.tabcontent { display:none; padding:15px; }
.card { background:#fff; padding:15px; margin:10px; border-radius:8px; box-shadow:0 0 5px #aaa; }
.stat-grid { display:grid; grid-template-columns: repeat(auto-fit,minmax(200px,1fr)); gap:10px; }
</style>
</head>
<body>
<header><h1>KPop TMousse Dashboard v10.0</h1></header>
<nav>
<button class="tablink active" onclick="openTab(event,'Live')">Live View</button>
<button class="tablink" onclick="openTab(event,'TMousse')">TMousse</button>
<button class="tablink" onclick="openTab(event,'Listener')">Listener</button>
</nav>

<section id="Live" class="tabcontent" style="display:block;">
<h2>Live View</h2>
<div class="stat-grid" id="liveStats"></div>
</section>

<section id="TMousse" class="tabcontent">
<h2>TMousse Stats</h2>
<div class="stat-grid" id="tmousseStats"></div>
</section>

<section id="Listener" class="tabcontent">
<h2>Listener Stats</h2>
<div class="stat-grid" id="listenerStats"></div>
</section>

<script>
function openTab(evt, tabName) {
    const tabs = document.getElementsByClassName("tabcontent");
    for (let t of tabs) t.style.display="none";
    const buttons = document.getElementsByClassName("tablink");
    for (let b of buttons) b.classList.remove("active");
    document.getElementById(tabName).style.display="block";
    evt.currentTarget.classList.add("active");
}

async function fetchStats() {
    try {
        const live = await fetch('/LiveStats').then(r=>r.json());
        const tm = await fetch('/TMousseStats').then(r=>r.json());
        const listener = await fetch('/ListenerStats').then(r=>r.json());

        function renderGrid(containerId,obj) {
            const container=document.getElementById(containerId);
            container.innerHTML='';
            for (let k in obj) {
                const card=document.createElement('div'); card.className='card';
                card.innerHTML=`<b>${k}</b>: ${JSON.stringify(obj[k])}`;
                container.appendChild(card);
            }
        }

        renderGrid('liveStats',live);
        renderGrid('tmousseStats',tm);
        renderGrid('listenerStats',listener);

    } catch(err) { console.error(err); }
}

// Auto-refresh every 3s
setInterval(fetchStats,3000);
fetchStats();
</script>
</body>
</html>
'@
