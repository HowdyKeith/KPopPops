# KPopTMousseExtras.psm1
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Script:SoundDir = Join-Path $ScriptDir "sounds"
if (-not (Test-Path $Script:SoundDir)) { New-Item -ItemType Directory -Path $Script:SoundDir -Force | Out-Null }

# === SOUND SYSTEM ===
$Global:WindowsSounds = @{
    Feed="Notification.Mail"; Coffee="Notification.IM"; Nap="Notification.Sleep"
    Play="Notification.Loops"; Pet="Notification.SMS"; Achievement="Windows Unlock"
    MoodChange="Windows Ding"; Relationship="Windows Notify Calendar"
}

function Play-TMousseSound {
    param([string]$Name,[switch]$Async=$true)
    $custom = Join-Path $Script:SoundDir "$Name.wav"
    if (Test-Path $custom) {
        try { $p = New-Object System.Media.SoundPlayer $custom; if($Async){$p.Play()}else{$p.PlaySync()}; return } catch {}
    }
    $win = $Global:WindowsSounds[$Name]
    if ($win) {
        try {
            $sound = [System.Media.SystemSounds]::($win.Split('.')[-1])
            if($Async){$sound.Play()}else{$sound.PlaySync()}
        } catch {}
    }
}

# === SPEECH ===
function Invoke-TMousseSpeak {
    param([string]$text,[string]$TMousseID="M1")
    try {
        Add-Type -AssemblyName System.Speech
        $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
        $voices = $synth.GetInstalledVoices()
        if ($TMousseID -eq "M1" -and $voices.Count -gt 0) {
            $male = $voices | Where-Object { $_.VoiceInfo.Gender -eq 'Male' } | Select-Object -First 1
            if ($male) { $synth.SelectVoice($male.VoiceInfo.Name) }
        } elseif ($TMousseID -eq "M2" -and $voices.Count -gt 1) {
            $female = $voices | Where-Object { $_.VoiceInfo.Gender -eq 'Female' } | Select-Object -First 1
            if ($female) { $synth.SelectVoice($female.VoiceInfo.Name) }
        }
        $synth.SpeakAsync($text) | Out-Null
    } catch { Write-Host "[$TMousseID] $text" }
}

# === REST API (auto port) ===
function Start-TMousseRest {
    $port = Get-FreePort -StartPort 52199 -EndPort 52299
    if (-not $port) { Write-Host "[REST] No free port!" -ForegroundColor Red; return }

    try {
        $listener = New-Object System.Net.HttpListener
        $prefix = "http://localhost:$port/"
        $listener.Prefixes.Add($prefix)
        $listener.Start()

        $job = Start-Job -ScriptBlock {
            param($prefix, $statePath)
            $l = New-Object System.Net.HttpListener
            $l.Prefixes.Add($prefix); $l.Start()
            while ($true) {
                $ctx = $l.GetContext()
                $resp = $ctx.Response
                $resp.Headers.Add("Access-Control-Allow-Origin","*")
                $out = @{ service="KPopTMousse API"; port=$prefix.Split(':')[-1]; time=(Get-Date).ToString("o") } | ConvertTo-Json
                $bytes = [Text.Encoding]::UTF8.GetBytes($out)
                $resp.ContentLength64 = $bytes.Length
                $resp.OutputStream.Write($bytes,0,$bytes.Length)
                $resp.Close()
            }
        } -ArgumentList $prefix, $Script:StatePath

        Write-Host "[TMousse REST] API → $prefix" -ForegroundColor Green
    } catch { Write-Host "[TMousse REST] Failed: $_" -ForegroundColor Red }
}

# === DASHBOARD (minimal, uses core) ===
function Show-TMousseDashboard {
    Add-Type -AssemblyName System.Windows.Forms,System.Drawing
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "KPop TMousse Dashboard"
    $form.Size = [System.Drawing.Size]::new(700,500)
    $form.StartPosition = "CenterScreen"

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 2000
    $timer.Add_Tick({
        # Update logic here if needed
    })
    $timer.Start()

    $form.Add_Shown({ $form.Activate() })
    [void]$form.ShowDialog()
    $timer.Stop()
}

Export-ModuleMember -Function Play-TMousseSound, Invoke-TMousseSpeak, Start-TMousseRest, Show-TMousseDashboard