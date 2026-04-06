<#
.SYNOPSIS
    KPopSender.ps1 v23.0
    Sends interactive toasts to KPopListener
#>

param(
    [string]$Title = "KPop Toast",
    [string]$Message = "Hello from KPop!",
    [string[]]$Buttons = @(),
    [switch]$Force
)

# ------------------------------
# Function: Send-ToastRequest
# ------------------------------
function Send-ToastRequest {
    param(
        [string]$Title,
        [string]$Message,
        [string[]]$Buttons,
        [switch]$Force
    )

    # Build payload
    $payload = @{
        Title   = $Title
        Message = $Message
        Buttons = $Buttons
        Force   = $Force.IsPresent
    }

    # Convert to JSON
    $json = $payload | ConvertTo-Json -Compress

    # Send to listener via named pipe
    $pipeName = "\\.\pipe\KPopListenerPipe_$($PID)"
    try {
        $pipe = new-object System.IO.Pipes.NamedPipeClientStream(".", $pipeName, [System.IO.Pipes.PipeDirection]::Out)
        $pipe.Connect(1000)
        $writer = new-object System.IO.StreamWriter($pipe)
        $writer.AutoFlush = $true
        $writer.WriteLine($json)
        $writer.Dispose()
        $pipe.Dispose()
        Write-Host "✅ Toast sent: $Title"
    } catch {
        Write-Warning "⚠ Could not connect to listener at $pipeName"
    }
}

# ------------------------------
# Execute
# ------------------------------
Send-ToastRequest -Title $Title -Message $Message -Buttons $Buttons -Force:$Force
