# =====================================================================
# KPopTMousseAPITest.ps1
# TMousse stub API for dashboard v4004
# =====================================================================

$Port = 52199
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "[TMousseStub] Listening on http://localhost:$Port"

$global:M1 = @{Energy=92; Hunger=10; Happiness=85; ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0; Mood="Happy"; LastMessage="Ready!"}
$global:M2 = @{Energy=80; Hunger=15; Happiness=80; ActivityCount=0; FeedCount=0; CoffeeCount=0; NapCount=0; Mood="Curious"; LastMessage="Hi there!"}
$global:Relationship = 50
$global:TotalInteractions = 0
$global:ConsecutiveDays = 3

function RandomFluctuation([int]$value,[int]$min=0,[int]$max=100){
    $change = Get-Random -Minimum -5 -Maximum 6
    $new = $value + $change
    if($new -lt $min){$new=$min}
    if($new -gt $max){$new=$max}
    return $new
}

while($true){
    try{
        $ctx = $listener.GetContext()
        $req = $ctx.Request
        $resp = $ctx.Response
        $resp.AddHeader("Access-Control-Allow-Origin","*")

        if($req.Url.AbsolutePath -eq "/tmousse/stats"){
            $global:M1.Energy = RandomFluctuation $global:M1.Energy
            $global:M1.Hunger = RandomFluctuation $global:M1.Hunger
            $global:M1.Happiness = RandomFluctuation $global:M1.Happiness
            $global:M2.Energy = RandomFluctuation $global:M2.Energy
            $global:M2.Hunger = RandomFluctuation $global:M2.Hunger
            $global:M2.Happiness = RandomFluctuation $global:M2.Happiness
            $global:Relationship = RandomFluctuation $global:Relationship

            $data=@{M1=$global:M1; M2=$global:M2; Relationship=$global:Relationship; TotalInteractions=$global:TotalInteractions; ConsecutiveDays=$global:ConsecutiveDays}
            $json = $data | ConvertTo-Json -Compress
            $bytes=[System.Text.Encoding]::UTF8.GetBytes($json)
            $resp.ContentType="application/json"
            $resp.ContentLength64 = $bytes.Length
            $resp.OutputStream.Write($bytes,0,$bytes.Length)
            $resp.OutputStream.Close()
        }
        elseif($req.Url.AbsolutePath -eq "/tmousse/action"){
            $qs=[System.Web.HttpUtility]::ParseQueryString($req.Url.Query)
            $id=$qs["id"]; $action=$qs["action"]
            $m = if($id -eq "M1"){ $global:M1 } elseif($id -eq "M2"){ $global:M2 } else { $null }
            if($m){
                switch($action){
                    "FEED" {$m.Hunger=[math]::Max(0,$m.Hunger-15); $m.FeedCount++; $m.LastMessage="Yum! 🍔"}
                    "COFFEE" {$m.Energy=[math]::Min(100,$m.Energy+10); $m.CoffeeCount++; $m.LastMessage="☕ Boost!"}
                    "NAP" {$m.Energy=[math]::Min(100,$m.Energy+20); $m.NapCount++; $m.LastMessage="Zzz... 😴"}
                    "PLAY" {$m.Happiness=[math]::Min(100,$m.Happiness+15); $m.ActivityCount++; $m.LastMessage="Yay! 🎮"}
                    "PET" {$m.Happiness=[math]::Min(100,$m.Happiness+10); $m.ActivityCount++; $m.LastMessage="❤️ Thanks!"}
                }
                $global:TotalInteractions++
            }
            $resp.ContentType="application/json"
            $resp.ContentLength64 = 2
            $resp.OutputStream.WriteByte(123); $resp.OutputStream.WriteByte(125)
            $resp.OutputStream.Close()
        }
        else{$resp.StatusCode=404; $resp.OutputStream.Close()}
    } catch { Write-Host "[TMousseStub] Error: $_" }
}
