# =====================================================================
# KPopDiscordBot.psm1 v7.00
# Discord Bot Integration for KPop TMousse
# Features:
#   - Webhook-based messaging
#   - Embeds for stats
#   - Bot command handler
# =====================================================================

$Script:DiscordWebhookUrl = $null

function Set-DiscordWebhook { param([string]$WebhookUrl) $Script:DiscordWebhookUrl = $WebhookUrl; Write-Host "[Discord] Webhook configured" -ForegroundColor Green }

function Send-DiscordMessage {
    param([string]$Message,[string]$Username="TMousse Bot",[string]$AvatarUrl="https://i.imgur.com/4M34hi2.png")
    if (-not $Script:DiscordWebhookUrl) { Write-Warning "Discord webhook not configured."; return }
    $payload = @{username=$Username; avatar_url=$AvatarUrl; content=$Message} | ConvertTo-Json
    try { Invoke-RestMethod -Uri $Script:DiscordWebhookUrl -Method Post -Body $payload -ContentType "application/json"; Write-Host "[Discord] Message sent" -ForegroundColor Green } catch { Write-Warning "[Discord] Failed: $_" }
}

function Send-DiscordEmbed {
    param([string]$Title,[string]$Description,[string]$Color="7506394",[hashtable[]]$Fields)
    if (-not $Script:DiscordWebhookUrl) { Write-Warning "Discord webhook not configured."; return }
    $embed = @{title=$Title; description=$Description; color=[int]$Color; timestamp=(Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffZ")}
    if ($Fields) { $embed.fields = $Fields }
    $payload = @{embeds=@($embed)} | ConvertTo-Json -Depth 5
    try { Invoke-RestMethod -Uri $Script:DiscordWebhookUrl -Method Post -Body $payload -ContentType "application/json"; Write-Host "[Discord] Embed sent" -ForegroundColor Green } catch { Write-Warning "[Discord] Failed: $_" }
}

function Send-TMousseStatsToDiscord {
    $m1=$Global:TMousseState.M1;$m2=$Global:TMousseState.M2
    $fields=@(
        @{name="M1 Status"; value="Mood: $($m1.Mood)`nEnergy: $($m1.Energy)%`nHappiness: $($m1.Happiness)%"; inline=$true},
        @{name="M2 Status"; value="Mood: $($m2.Mood)`nEnergy: $($m2.Energy)%`nHappiness: $($m2.Happiness)%"; inline=$true},
        @{name="Relationship"; value="$($Global:TMousseState.Relationship)% 💕"; inline=$false},
        @{name="Total Interactions"; value=$Global:TMousseState.TotalInteractions.ToString(); inline=$true},
        @{name="Streak Days"; value=$Global:TMousseState.ConsecutiveDays.ToString(); inline=$true}
    )
    Send-DiscordEmbed -Title "🎵 KPop TMousse Status Report" -Description "Current status of M1 and M2" -Color "7506394" -Fields $fields
}

function Invoke-DiscordCommand {
    param([string]$Command,[string[]]$Args)
    switch ($Command.ToLower()) {
        "stats" { Send-TMousseStatsToDiscord }
        "feed" { $id=if($Args.Count){$Args[0]}else{"M1"}; Process-TMousseAction -TMousseID $id -action "FEED"; Send-DiscordMessage -Message "🍔 Fed $id!" }
        "coffee" { $id=if($Args.Count){$Args[0]}else{"M1"}; Process-TMousseAction -TMousseID $id -action "COFFEE"; Send-DiscordMessage -Message "☕ $id energized!" }
        "nap" { $id=if($Args.Count){$Args[0]}else{"M1"}; Process-TMousseAction -TMousseID $id -action "NAP"; Send-DiscordMessage -Message "😴 $id napping..." }
        "play" { $id=if($Args.Count){$Args[0]}else{"M1"}; Process-TMousseAction -TMousseID $id -action "PLAY"; Send-DiscordMessage -Message "🎮 Played with $id!" }
        "help" { $helpMsg="**KPop TMousse Bot Commands:**`n`!stats - View status`n`!feed [M1|M2] - Feed a Mousse`n`!coffee [M1|M2] - Coffee`n`!nap [M1|M2] - Nap`n`!play [M1|M2] - Play`n`!help - Show this message"; Send-DiscordMessage -Message $helpMsg }
        default { Send-DiscordMessage -Message "Unknown command. Use `!help`" }
    }
}

Export-ModuleMember -Function @(
    'Set-DiscordWebhook','Send-DiscordMessage','Send-DiscordEmbed',
    'Send-TMousseStatsToDiscord','Invoke-DiscordCommand'
)
