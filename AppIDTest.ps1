# KPopListener v34 – Full Feature with Status HUD

param(
[string]$AppID = "KPop.Pop",
[string]$AppDisplayName = "KPop Pop!",
[int]$DashboardPort = 9000
)

# --- Global Queues ---

$global:PipeMessages = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
$global:PipeACKs = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()

# --- Status HUD ---

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$hudForm = New-Object System.Windows.Forms.Form
$hudForm.Text = "$AppDisplayName Startup"
$hudForm.Size = New-Object System.Drawing.Size(300,80)
$hudForm.StartPosition = "CenterScreen"
$hudForm.FormBorderStyle = "FixedToolWindow"
$hudForm.TopMost = $true

$hudLabel = New-Object System.Windows.Forms.Label
$hudLabel.Size = New-Object System.Drawing.Size(280,50)
$hudLabel.Location = New-Object System.Drawing.Point(10,10)
$hudLabel.Font = New-Object System.Drawing.Font("Consolas",12,[System.Drawing.FontStyle]::Bold)
$hudForm.Controls.Add($hudLabel)

$spinnerChars = @("|","/","-","\")
$global:hudIndex = 0

$hudJob = Start-Job -ScriptBlock {
param($form,$label,$spinnerChars)
while ($form.Visible) {
$step = $form.Tag
if (-not $step) { $step = "Starting..." }
$label.Text = "$($spinnerChars[$global:hudIndex % $spinnerChars.Length]) $step"
$global:hudIndex++
Start-Sleep -Milliseconds 150
}
} -ArgumentList $hudForm,$hudLabel,$spinnerChars

$hudForm.Tag = "Initializing..."
$hudForm.Show()

# --- Function: Show-Toast ---

function Show-Toast {
param([string]$Title,[string]$Message,[int]$Percent=0)
try {
Add-Type -AssemblyName Windows.UI.Notifications
Add-Type -AssemblyName Windows.Data.Xml.Dom
$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
$xml.LoadXml(@" <toast> <visual> <binding template="ToastGeneric"> <text>$Title</text> <text>$Message</text> </binding> </visual> <progress
     title=""
     value="$([math]::Min($Percent,100)/100)"
     valueStringOverride="$Percent%"
     status="Processing"/> </toast>
"@)
$toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
$notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($AppID)
$notifier.Show($toast)
} catch {
if (Get-Module -ListAvailable -Name BurntToast) {
Import-Module BurntToast -Force
New-BurntToastNotification -Text "$Title","$Message" -AppId $AppID
} else {
Write-Warning "Toast failed and BurntToast not available: $_"
}
}
}

# --- Startup Steps with Progress and HUD ---

$startupSteps = @(
"Initializing Named Pipe",
"Starting Dashboard",
"Preparing WinRT Toasts",
"Loading Message Queue",
"Ready"
)

for ($i=0; $i -lt $startupSteps.Count; $i++) {
$percent = [int](%28$i+1%29/$startupSteps.Count*100)
$hudForm.Tag = $startupSteps[$i]
Show-Toast -Title "$AppDisplayName Startup" -Message $startupSteps[$i] -Percent $percent
Start-Sleep -Milliseconds 400
}

# Close HUD once startup complete

$hudForm.Invoke({$hudForm.Close()})
Stop-Job $hudJob
Remove-Job $hudJob

# --- Named Pipe Listener (same as v33) ---

$PipeName = "KPopListenerPipe_$PID"
function Start-KPopPipeListener { ... }  # Same as previous code

$PipeServer = Start-KPopPipeListener -PipeName $PipeName

# --- Dashboard Listener (same as v33) ---

function Start-Dashboard { ... }  # Same as previous code
$listener = Start-Dashboard -Port $DashboardPort

# --- Main Loop ---

try {
while ($true) {
Start-Sleep -Milliseconds 100
while ($global:PipeMessages.TryDequeue([ref]$msg)) {
for ($p=0; $p -le 100; $p+=25) {
Show-Toast -Title $AppDisplayName -Message $msg -Percent $p
Start-Sleep -Milliseconds 150
}
$global:PipeACKs.Enqueue($msg)
}
}
} finally {
Write-Host "Listener stopping..."
if ($PipeServer) { $PipeServer.Dispose() }
if ($listener) { $listener.Stop() }
$job = Get-Job -Name DashboardListener -ErrorAction SilentlyContinue
if ($job) { Stop-Job $job; Remove-Job $job }
Write-Host "✓ Listener stopped gracefully"
}
