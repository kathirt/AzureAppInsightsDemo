# ===========================================================================
# generate-load.ps1 — Load Generator for App Insights Demo
#
# Sends a burst of requests to all demo API endpoints in parallel to
# populate Application Insights with meaningful telemetry. Includes a mix
# of successful calls, slow calls, and error calls to light up all blades.
#
# Usage:
#   .\scripts\generate-load.ps1 -BaseUrl "https://appinsights-demo-win.azurewebsites.net"
#   .\scripts\generate-load.ps1 -BaseUrl "https://appinsights-demo-linux.azurewebsites.net" -DurationSeconds 120
#
# Prerequisites: PowerShell 7+ (cross-platform)
# ===========================================================================

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BaseUrl,

    [Parameter()]
    [int]$DurationSeconds = 60,

    [Parameter()]
    [int]$ConcurrentRequests = 5,

    [Parameter()]
    [switch]$IncludeLinux
)

$BaseUrl = $BaseUrl.TrimEnd('/')
$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# Helper: Call endpoint and report result
# ---------------------------------------------------------------------------
function Invoke-Endpoint {
    param([string]$Method, [string]$Url, [object]$Body)

    try {
        $params = @{
            Method      = $Method
            Uri         = $Url
            ContentType = 'application/json'
            TimeoutSec  = 30
        }
        if ($Body) {
            $params.Body = ($Body | ConvertTo-Json -Depth 5)
        }
        $response = Invoke-RestMethod @params
        Write-Host "  [OK]  $Method $Url" -ForegroundColor Green
        return $response
    }
    catch {
        $status = $_.Exception.Response.StatusCode.value__
        Write-Host "  [ERR] $Method $Url → $status" -ForegroundColor Red
    }
}

# ---------------------------------------------------------------------------
# Endpoint definitions
# ---------------------------------------------------------------------------
$endpoints = @(
    @{ Method = 'GET';  Path = '/api/weatherforecast' }
    @{ Method = 'GET';  Path = '/api/health' }
    @{ Method = 'GET';  Path = '/api/orders/1' }
    @{ Method = 'GET';  Path = '/api/orders/2' }
    @{ Method = 'GET';  Path = '/api/orders/3' }
    @{ Method = 'GET';  Path = '/api/orders/slow' }
    @{ Method = 'GET';  Path = '/api/orders/error' }
    @{ Method = 'GET';  Path = '/api/orders/random-error' }
    @{ Method = 'POST'; Path = '/api/orders'; Body = @{ customerTier = 'Gold';     paymentMethod = 'CreditCard';   total = 199.99; itemCount = 3 } }
    @{ Method = 'POST'; Path = '/api/orders'; Body = @{ customerTier = 'Silver';   paymentMethod = 'PayPal';       total = 49.50;  itemCount = 1 } }
    @{ Method = 'POST'; Path = '/api/orders'; Body = @{ customerTier = 'Standard'; paymentMethod = 'BankTransfer'; total = 299.00; itemCount = 5 } }
    @{ Method = 'POST'; Path = '/api/orders'; Body = @{ customerTier = 'Gold';     paymentMethod = 'CreditCard';   total = 75.25;  itemCount = 2 } }
)

# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║        App Insights Demo — Load Generator                    ║" -ForegroundColor Cyan
Write-Host "╠═══════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
Write-Host "║  Target:   $BaseUrl" -ForegroundColor Cyan
Write-Host "║  Duration: $DurationSeconds seconds" -ForegroundColor Cyan
Write-Host "║  Workers:  $ConcurrentRequests concurrent" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
$totalRequests = 0
$iteration = 0

while ($stopwatch.Elapsed.TotalSeconds -lt $DurationSeconds) {
    $iteration++
    $remaining = [math]::Max(0, $DurationSeconds - [math]::Floor($stopwatch.Elapsed.TotalSeconds))
    Write-Host "─── Iteration $iteration (${remaining}s remaining) ───" -ForegroundColor Yellow

    # Fire requests in parallel batches
    $jobs = @()
    foreach ($ep in $endpoints) {
        $url = "$BaseUrl$($ep.Path)"
        $jobs += Start-Job -ScriptBlock {
            param($method, $url, $body)
            try {
                $params = @{ Method = $method; Uri = $url; ContentType = 'application/json'; TimeoutSec = 30 }
                if ($body) { $params.Body = ($body | ConvertTo-Json -Depth 5) }
                Invoke-RestMethod @params | Out-Null
                return @{ Status = 'OK'; Url = $url }
            }
            catch {
                return @{ Status = 'ERR'; Url = $url }
            }
        } -ArgumentList $ep.Method, $url, $ep.Body

        $totalRequests++

        # Throttle to ConcurrentRequests at a time
        if ($jobs.Count -ge $ConcurrentRequests) {
            $results = $jobs | Wait-Job | Receive-Job
            foreach ($r in $results) {
                $color = if ($r.Status -eq 'OK') { 'Green' } else { 'Red' }
                Write-Host "  [$($r.Status)] $($r.Url)" -ForegroundColor $color
            }
            $jobs | Remove-Job -Force
            $jobs = @()
        }
    }

    # Wait for remaining jobs
    if ($jobs.Count -gt 0) {
        $results = $jobs | Wait-Job | Receive-Job
        foreach ($r in $results) {
            $color = if ($r.Status -eq 'OK') { 'Green' } else { 'Red' }
            Write-Host "  [$($r.Status)] $($r.Url)" -ForegroundColor $color
        }
        $jobs | Remove-Job -Force
    }

    # Brief pause between iterations
    Start-Sleep -Milliseconds 500
}

$stopwatch.Stop()

Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║  Load generation complete!                                   ║" -ForegroundColor Cyan
Write-Host "║  Total requests: $totalRequests" -ForegroundColor Cyan
Write-Host "║  Elapsed time:   $([math]::Round($stopwatch.Elapsed.TotalSeconds, 1))s" -ForegroundColor Cyan
Write-Host "╠═══════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
Write-Host "║  Wait 2-3 minutes for telemetry ingestion, then check:      ║" -ForegroundColor Cyan
Write-Host "║  • Live Metrics Stream (immediate)                           ║" -ForegroundColor Cyan
Write-Host "║  • Performance blade                                         ║" -ForegroundColor Cyan
Write-Host "║  • Failures blade                                            ║" -ForegroundColor Cyan
Write-Host "║  • Application Map                                           ║" -ForegroundColor Cyan
Write-Host "║  • Logs → run KQL queries from docs/KQL-QUERIES.md           ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
