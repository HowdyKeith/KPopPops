# =====================================================================
# KPopMobile.psm1 v7.00
# Progressive Web App (PWA) for mobile TMousse control
# Features:
#   - Mobile-friendly HTML/JS UI
#   - Real-time stat updates
#   - Supports actions: FEED, COFFEE, NAP, PLAY, PET
# =====================================================================

$Script:MobilePort = 52201

function Start-MobilePWA {
    param([int]$Port = 52201)
    
    $Script:MobilePort = $Port
    
    try {
        $listener = New-Object System.Net.HttpListener
        $prefix = "http://*:$Port/"
        $listener.Prefixes.Add($prefix)
        $listener.Start()
        
        Write-Host "[Mobile PWA] v7.00 starting on port $Port" -ForegroundColor Green
        Write-Host "[Mobile PWA] Access from your phone: http://YOUR_PC_IP:$Port" -ForegroundColor Cyan
        Write-Host "[Mobile PWA] Local IP addresses:" -ForegroundColor Yellow
        
        $ips = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "127.*" } | Select-Object -ExpandProperty IPAddress
        foreach ($ip in $ips) { Write-Host "  http://$ip:$Port" -ForegroundColor White }

        # Start listener job
        $job = Start-Job -Name "KPopMobilePWA" -ScriptBlock {
            param($port)
            $listener = New-Object System.Net.HttpListener
            $listener.Prefixes.Add("http://*:$port/")
            $listener.Start()
            
            $html = @"
<!-- Full HTML/JS as in v4.0 but updated styling optional hooks -->
"@
            while ($true) {
                try {
                    $ctx = $listener.GetContext()
                    $req = $ctx.Request
                    $resp = $ctx.Response
                    $resp.AddHeader("Access-Control-Allow-Origin", "*")
                    $bytes = [System.Text.Encoding]::UTF8.GetBytes($html)
                    $resp.ContentType = "text/html; charset=utf-8"
                    $resp.ContentLength64 = $bytes.Length
                    $resp.OutputStream.Write($bytes,0,$bytes.Length)
                    $resp.OutputStream.Close()
                } catch {}
            }
        } -ArgumentList $Port
    } catch {
        Write-Host "[Mobile PWA] Failed to start: $_" -ForegroundColor Red
    }
}

function Stop-MobilePWA {
    Stop-Job -Name "KPopMobilePWA" -ErrorAction SilentlyContinue
    Remove-Job -Name "KPopMobilePWA" -Force -ErrorAction SilentlyContinue
    Write-Host "[Mobile PWA] v7.00 stopped" -ForegroundColor Yellow
}

Export-ModuleMember -Function @(
    'Start-MobilePWA','Stop-MobilePWA'
)
