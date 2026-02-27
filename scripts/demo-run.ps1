# ===========================================================================
# demo-run.ps1 — Interactive Presenter Demo Script
# Azure App Insights + App Service Observability Demo
#
# Usage:
#   .\scripts\demo-run.ps1
#   .\scripts\demo-run.ps1 -BaseUrlWin "https://appinsights-demo-win.azurewebsites.net"
#   .\scripts\demo-run.ps1 -SkipTo 4   # Jump to section 4 (Tracing)
#
# Sections:
#   0 - Intro & Setup
#   1 - Live Metrics Stream
#   2 - Request Telemetry & Performance
#   3 - Custom Events & Metrics
#   4 - Distributed Tracing
#   5 - Failure Analysis
#   6 - Application Map
#   7 - Alerts in Action
#   8 - Windows vs Linux Comparison
# ===========================================================================

[CmdletBinding()]
param(
    [string]$BaseUrlWin   = "https://appinsights-demo-win.azurewebsites.net",
    [string]$BaseUrlLinux = "https://appinsights-demo-linux.azurewebsites.net",
    [string]$ResourceGroup = "rg-appinsights-demo2",
    [string]$AppInsightsName = "appinsights-demo-ai",
    [int]$SkipTo = 0
)

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Write-Banner {
    param([string]$Text, [ConsoleColor]$Color = 'Cyan')
    $line = "═" * 70
    Write-Host ""
    Write-Host "╔$line╗" -ForegroundColor $Color
    $pad = [math]::Max(0, 68 - $Text.Length)
    $lpad = [math]::Floor($pad / 2)
    $rpad = [math]::Ceiling($pad / 2)
    Write-Host "║$(' ' * $lpad)$Text$(' ' * $rpad)║" -ForegroundColor $Color
    Write-Host "╚$line╝" -ForegroundColor $Color
    Write-Host ""
}

function Write-Section {
    param([int]$Num, [string]$Title)
    Write-Host ""
    Write-Host "─────────────────────────────────────────────────────────────────────" -ForegroundColor DarkCyan
    Write-Host "  SECTION $Num — $Title" -ForegroundColor Cyan
    Write-Host "─────────────────────────────────────────────────────────────────────" -ForegroundColor DarkCyan
    Write-Host ""
}

function Write-Talk {
    param([string[]]$Points)
    Write-Host "💬 TALKING POINTS:" -ForegroundColor Yellow
    foreach ($p in $Points) {
        Write-Host "   • $p" -ForegroundColor White
    }
    Write-Host ""
}

function Write-Step {
    param([string]$Text)
    Write-Host "  ▶ $Text" -ForegroundColor Green
}

function Write-Portal {
    param([string]$Path)
    Write-Host "  🌐 PORTAL → $Path" -ForegroundColor Magenta
}

function Write-Cmd {
    param([string]$Cmd)
    Write-Host "  ⚡ $Cmd" -ForegroundColor DarkYellow
}

function Pause-Demo {
    param([string]$Prompt = "Press ENTER to continue to the next step...")
    Write-Host ""
    Write-Host "  ⏸  $Prompt" -ForegroundColor DarkGray
    $null = Read-Host
}

function Invoke-Api {
    param([string]$Method, [string]$Url, [object]$Body, [string]$Label)
    try {
        $params = @{ Method = $Method; Uri = $Url; ContentType = 'application/json'; TimeoutSec = 30 }
        if ($Body) { $params.Body = ($Body | ConvertTo-Json -Depth 5) }
        $result = Invoke-RestMethod @params
        Write-Host "  [✓] $Label" -ForegroundColor Green
        return $result
    } catch {
        $code = $_.Exception.Response.StatusCode.value__
        Write-Host "  [✗] $Label  →  HTTP $code (expected for error demos)" -ForegroundColor Red
    }
}

function Open-Portal {
    param([string]$Url)
    Write-Host "  → Opening: $Url" -ForegroundColor DarkMagenta
    Start-Process $Url
}

# ---------------------------------------------------------------------------
# Get App Insights resource URL for portal deep-links
# ---------------------------------------------------------------------------
$subscriptionId = (az account show --query id -o tsv 2>$null).Trim()
$aiResourceId   = "/subscriptions/$subscriptionId/resourceGroups/$ResourceGroup/providers/microsoft.insights/components/$AppInsightsName"
$portalBase     = "https://portal.azure.com/#resource$aiResourceId"

# ---------------------------------------------------------------------------
# INTRO
# ---------------------------------------------------------------------------
Clear-Host
Write-Banner "Azure App Insights Demo" Cyan
Write-Banner ".NET 8 on App Service (Windows + Linux)" DarkCyan

Write-Host "  Windows : $BaseUrlWin" -ForegroundColor White
Write-Host "  Linux   : $BaseUrlLinux" -ForegroundColor White
Write-Host "  RG      : $ResourceGroup" -ForegroundColor White
Write-Host "  AI      : $AppInsightsName" -ForegroundColor White
Write-Host ""

Write-Talk @(
    "Customer migrated a .NET 8 app to Azure App Service — both Windows and Linux plans."
    "Question: 'How do I know if my app is healthy? How do I debug issues in production?'"
    "Answer: Application Insights — end-to-end observability with zero infrastructure to manage."
)

if ($SkipTo -le 0) { Pause-Demo "Ready to start the demo? Press ENTER..." }

# ===========================================================================
# SECTION 1 — LIVE METRICS STREAM
# ===========================================================================
if ($SkipTo -le 1) {
    Write-Section 1 "Live Metrics Stream"

    Write-Talk @(
        "Live Metrics Stream shows real-time request rates, latency, and failures with ~1 second delay."
        "No log queries needed — this is a direct push connection from the SDK to the portal."
        "Perfect for monitoring a deployment in real-time or during an incident."
    )

    Write-Portal "App Insights → Live Metrics (left menu)"
    Open-Portal "$portalBase/quickPulse"

    Pause-Demo "Open Live Metrics in the portal, then press ENTER to fire requests..."

    Write-Step "Sending mixed traffic — watch Live Metrics light up..."
    Write-Host ""

    $jobs = @()
    1..5 | ForEach-Object {
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/weatherforecast" -TimeoutSec 15 2>$null }
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/1" -TimeoutSec 15 2>$null }
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/health" -TimeoutSec 15 2>$null }
        try { $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/error" -TimeoutSec 15 2>$null } } catch {}
    }
    $jobs | Wait-Job | Remove-Job -Force

    Write-Host "  [✓] 20 requests fired — check Live Metrics for the spike" -ForegroundColor Green
    Write-Host ""

    Write-Host "  📌 SHOW: Incoming Requests chart spike" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Red failure dots from /api/orders/error" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Server instance list at the bottom" -ForegroundColor Yellow

    Pause-Demo
}

# ===========================================================================
# SECTION 2 — REQUEST TELEMETRY & PERFORMANCE
# ===========================================================================
if ($SkipTo -le 2) {
    Write-Section 2 "Request Telemetry & Performance"

    Write-Talk @(
        "Every HTTP request is automatically tracked — no code change needed."
        "The Performance blade aggregates P50/P95/P99 latencies per endpoint."
        "You can drill from the aggregated view all the way to a specific request's trace."
    )

    Write-Portal "App Insights → Performance"
    Open-Portal "$portalBase/performance"

    Write-Step "Generating slow requests to make them stand out in the Performance blade..."
    Write-Host ""

    1..6 | ForEach-Object {
        $j = Start-Job { 
            try { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/slow" -TimeoutSec 30 2>$null } catch {}
        }
        Write-Host "  ⏳ Slow request #$_ fired (3-8s delay)" -ForegroundColor DarkYellow
    }
    Get-Job | Wait-Job | Remove-Job -Force

    Write-Host ""
    Write-Host "  📌 SHOW: Operations tab — GET /api/orders/slow at the top by duration" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click an operation → p50/p95 distribution" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click 'Drill into Samples' → pick a request → End-to-end transaction view" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: operation_Id tying the request and its children together" -ForegroundColor Yellow

    Pause-Demo
}

# ===========================================================================
# SECTION 3 — CUSTOM EVENTS & METRICS
# ===========================================================================
if ($SkipTo -le 3) {
    Write-Section 3 "Custom Events & Custom Metrics"

    Write-Talk @(
        "App Insights isn't just HTTP — you can track any business event with TelemetryClient.TrackEvent()."
        "Properties = dimensions you can filter/group by. Measurements = numeric values you can aggregate."
        "Pre-aggregated metrics via GetMetric() are efficient even at thousands of events/second."
    )

    Write-Step "Placing orders across different customer tiers..."
    Write-Host ""

    $tiers   = @("Gold","Gold","Silver","Standard","Standard","Gold","Silver")
    $methods = @("CreditCard","PayPal","CreditCard","BankTransfer","CreditCard","PayPal","BankTransfer")
    $totals  = @(299.99, 149.50, 89.00, 499.00, 19.99, 750.00, 55.75)

    for ($i = 0; $i -lt $tiers.Length; $i++) {
        $body = @{
            customerTier  = $tiers[$i]
            paymentMethod = $methods[$i]
            total         = $totals[$i]
            itemCount     = (Get-Random -Min 1 -Max 8)
        }
        Invoke-Api "POST" "$BaseUrlWin/api/orders" $body "$($tiers[$i]) order — `$$($totals[$i])"
        Start-Sleep -Milliseconds 300
    }

    Write-Host ""
    Write-Portal "App Insights → Logs"
    Open-Portal "$portalBase/logs"

    Write-Host ""
    Write-Host "  📌 PASTE this KQL query:" -ForegroundColor Yellow
    Write-Host @"
customEvents
| where name == "OrderPlaced"
| extend tier  = tostring(customDimensions["CustomerTier"]),
         total = todouble(customMeasurements["OrderTotal"])
| summarize orderCount = count(), revenue = round(sum(total),2) by tier
| order by revenue desc
"@ -ForegroundColor DarkCyan

    Write-Host ""
    Write-Host "  📌 ALSO SHOW: Metrics blade → Namespace: azure.applicationinsights → OrdersByTier" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Split by CustomerTier → bar chart" -ForegroundColor Yellow

    Pause-Demo
}

# ===========================================================================
# SECTION 4 — DISTRIBUTED TRACING & DEPENDENCY TRACKING
# ===========================================================================
if ($SkipTo -le 4) {
    Write-Section 4 "Distributed Tracing & Dependency Tracking"

    Write-Talk @(
        "When the app calls an external API or SQL, App Insights auto-tracks it as a Dependency."
        "Every dependency carries the same operation_Id as its parent request — W3C TraceContext."
        "In Transaction Search you see the full chain: inbound request → outbound HTTP → logs."
    )

    Write-Step "Calling GET /api/orders/{id} — this triggers an outbound HTTP call to jsonplaceholder.typicode.com..."
    Write-Host ""

    1..5 | ForEach-Object {
        $result = Invoke-Api "GET" "$BaseUrlWin/api/orders/$_" $null "GET /api/orders/$_ (with HTTP dependency)"
        Start-Sleep -Milliseconds 500
    }

    Write-Host ""
    Write-Portal "App Insights → Transaction search"
    Open-Portal "$portalBase/searchV1"

    Write-Host ""
    Write-Host "  📌 SHOW: Filter by operation name 'GET /api/orders/{id}'" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click a result → End-to-end transaction details" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: The timeline — request at top, HTTP dependency below it indented" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Both share the SAME operation_Id (distributed trace)" -ForegroundColor Yellow
    Write-Host "  📌 PASTE this KQL in Logs blade:" -ForegroundColor Yellow
    Write-Host @"
requests
| where name contains "orders" and timestamp > ago(15m)
| take 1
| project operation_Id
// Then replace <OP_ID> below with the value above:
union requests, dependencies, traces
| where operation_Id == "<OP_ID>"
| order by timestamp asc
| project timestamp, itemType, name, duration, success
"@ -ForegroundColor DarkCyan

    Pause-Demo
}

# ===========================================================================
# SECTION 5 — FAILURE ANALYSIS & EXCEPTIONS
# ===========================================================================
if ($SkipTo -le 5) {
    Write-Section 5 "Failure Analysis & Exception Telemetry"

    Write-Talk @(
        "The Failures blade is the starting point for production incident triage."
        "App Insights captures unhandled exceptions automatically — no try/catch needed."
        "TrackException() adds custom properties for richer context: OrderId, Severity, RetryCount."
        "Drill path: Failure rate chart → failing operation → exception type → stack trace."
    )

    Write-Step "Generating exceptions and intermittent failures..."
    Write-Host ""

    $jobs = @()
    1..15 | ForEach-Object {
        $n = $_
        $jobs += Start-Job {
            try { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/error" -TimeoutSec 10 2>$null } catch {}
            try { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/random-error" -TimeoutSec 10 2>$null } catch {}
        }
    }
    Write-Host "  ⚡ 30 requests fired (15x /error + 15x /random-error)" -ForegroundColor DarkYellow
    $jobs | Wait-Job | Remove-Job -Force
    Write-Host "  [✓] Done" -ForegroundColor Green

    Write-Host ""
    Write-Portal "App Insights → Failures"
    Open-Portal "$portalBase/failures"

    Write-Host ""
    Write-Host "  📌 SHOW: The failure rate spike in the chart" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Top failing operations — GET /api/orders/error at 100%" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click the operation → Exception Types panel" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click InvalidOperationException → Suggested samples → pick one" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Exception details — message, stack trace, custom properties (Severity=Critical)" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  📌 PASTE this KQL:" -ForegroundColor Yellow
    Write-Host @"
exceptions
| where timestamp > ago(30m)
| summarize count() by type, outerMessage
| order by count_ desc
"@ -ForegroundColor DarkCyan

    Pause-Demo
}

# ===========================================================================
# SECTION 6 — APPLICATION MAP
# ===========================================================================
if ($SkipTo -le 6) {
    Write-Section 6 "Application Map"

    Write-Talk @(
        "The Application Map is auto-generated from telemetry — no configuration needed."
        "It shows every component your app talks to, with health indicators (request rate, latency, failures)."
        "In a microservices system this becomes a full service topology — invaluable during incidents."
        "Click any node or edge to drill into the detailed performance and failure data."
    )

    Write-Step "Firing a burst of requests to populate the map with fresh data..."
    Write-Host ""

    $jobs = @()
    1..10 | ForEach-Object {
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/1" -TimeoutSec 15 2>$null }
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/2" -TimeoutSec 15 2>$null }
        $jobs += Start-Job { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/weatherforecast" -TimeoutSec 15 2>$null }
    }
    $jobs | Wait-Job | Remove-Job -Force
    Write-Host "  [✓] 30 requests with dependency calls fired" -ForegroundColor Green

    Write-Host ""
    Write-Portal "App Insights → Application map"
    Open-Portal "$portalBase/applicationMap"

    Write-Host ""
    Write-Host "  📌 SHOW: Central node = the .NET 8 API" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: jsonplaceholder.typicode.com as an external dependency node" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Hover each node — request count, avg duration, failure rate badge" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click the dependency node → 'Investigate performance'" -ForegroundColor Yellow
    Write-Host "  📌 POINT OUT: In production with multiple services, this becomes a full mesh map" -ForegroundColor Yellow

    Pause-Demo
}

# ===========================================================================
# SECTION 7 — ALERTS IN ACTION
# ===========================================================================
if ($SkipTo -le 7) {
    Write-Section 7 "Alerts & Action Groups"

    Write-Talk @(
        "Three metric alerts were deployed via Bicep: response time, failure rate, exception spike."
        "Alerts are defined as code — version-controlled, repeatable, environment-consistent."
        "Action Groups route alerts to email, SMS, webhook, Logic App, or Azure Function."
        "Alert evaluation happens every 5 minutes over a 5-minute window."
    )

    Write-Portal "Azure Monitor → Alerts (to show the alert rules)"
    Open-Portal "https://portal.azure.com/#view/Microsoft_Azure_Monitoring/AzureMonitoringBrowseBlade/~/alertsV2"

    Write-Host ""
    Write-Step "Triggering exception spike alert (>5 exceptions in 5 min)..."
    Write-Host ""

    $jobs = @()
    1..20 | ForEach-Object {
        $jobs += Start-Job { try { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/error" -TimeoutSec 10 2>$null } catch {} }
    }
    $jobs | Wait-Job | Remove-Job -Force
    Write-Host "  [✓] 20 exception-generating requests fired" -ForegroundColor Green

    Write-Host ""
    Write-Step "Triggering high response time alert (>3s average)..."
    Write-Host ""

    $jobs = @()
    1..10 | ForEach-Object {
        $jobs += Start-Job { try { Invoke-RestMethod -Uri "$using:BaseUrlWin/api/orders/slow" -TimeoutSec 30 2>$null } catch {} }
    }
    $jobs | Wait-Job | Remove-Job -Force
    Write-Host "  [✓] 10 slow requests fired (5-8s each)" -ForegroundColor Green

    Write-Host ""
    Write-Host "  ⏱  Wait ~5 minutes for the alert evaluation window, then:" -ForegroundColor DarkYellow
    Write-Host "  📌 SHOW: Azure Monitor → Alerts → fired alerts list" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Click the fired alert → metric chart with threshold line" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Alert rule detail — severity, frequency, window size, action group" -ForegroundColor Yellow
    Write-Host "  📌 SHOW: Action Group — email receiver configured" -ForegroundColor Yellow
    Write-Host "  📌 POINT OUT: All three rules deployed from Bicep — infra/modules/alerts.bicep" -ForegroundColor Yellow

    Pause-Demo
}

# ===========================================================================
# SECTION 8 — WINDOWS vs LINUX COMPARISON
# ===========================================================================
if ($SkipTo -le 8) {
    Write-Section 8 "Windows vs Linux — Observability Parity"

    Write-Talk @(
        "Same codebase, same SDK, deployed to both Windows and Linux App Service plans."
        "SDK-based telemetry is 100% feature-equivalent on both platforms."
        "Key difference: Windows supports the Profiler and Snapshot Debugger."
        "Linux is lighter, faster to start — ideal for containerized / microservices workloads."
    )

    Write-Step "Calling both Windows and Linux endpoints side by side..."
    Write-Host ""

    $winHealth   = Invoke-Api "GET" "$BaseUrlWin/api/health"   $null "Windows  → /api/health"
    $linuxHealth = Invoke-Api "GET" "$BaseUrlLinux/api/health" $null "Linux    → /api/health"

    Write-Host ""
    if ($winHealth)   { Write-Host "  Windows machine: $($winHealth.machineName)  OS: Windows" -ForegroundColor White }
    if ($linuxHealth) { Write-Host "  Linux   machine: $($linuxHealth.machineName)  OS: Linux container" -ForegroundColor White }

    Write-Host ""
    Write-Host "  Both instances report to the SAME Application Insights resource." -ForegroundColor Green
    Write-Host "  Filter telemetry by cloud_RoleName or machine name to compare platforms." -ForegroundColor Green

    Write-Host ""
    Write-Host "  📌 PASTE in Logs blade to compare platforms:" -ForegroundColor Yellow
    Write-Host @"
requests
| where timestamp > ago(1h)
| extend platform = iif(cloud_RoleName contains "linux", "Linux", "Windows")
| summarize avgDuration = round(avg(duration),2), requestCount = count()
  by platform
"@ -ForegroundColor DarkCyan

    Write-Host ""
    Write-Host "  Feature comparison:" -ForegroundColor Yellow
    Write-Host "  ┌──────────────────────────────────┬─────────┬───────┐" -ForegroundColor DarkGray
    Write-Host "  │ Feature                          │ Windows │ Linux │" -ForegroundColor DarkGray
    Write-Host "  ├──────────────────────────────────┼─────────┼───────┤" -ForegroundColor DarkGray
    Write-Host "  │ SDK Telemetry (requests/deps/exc) │   ✅    │  ✅   │" -ForegroundColor White
    Write-Host "  │ Live Metrics                      │   ✅    │  ✅   │" -ForegroundColor White
    Write-Host "  │ Custom Events & Metrics           │   ✅    │  ✅   │" -ForegroundColor White
    Write-Host "  │ Application Map                   │   ✅    │  ✅   │" -ForegroundColor White
    Write-Host "  │ ILogger capture                   │   ✅    │  ✅   │" -ForegroundColor White
    Write-Host "  │ Profiler                          │   ✅    │  ❌   │" -ForegroundColor White
    Write-Host "  │ Snapshot Debugger                 │   ✅    │  ❌   │" -ForegroundColor White
    Write-Host "  └──────────────────────────────────┴─────────┴───────┘" -ForegroundColor DarkGray

    Pause-Demo
}

# ===========================================================================
# CLOSING
# ===========================================================================
Write-Banner "Demo Complete!" Green

Write-Host "  Resources deployed to: $ResourceGroup" -ForegroundColor White
Write-Host "  Windows: $BaseUrlWin/swagger" -ForegroundColor White
Write-Host "  Linux:   $BaseUrlLinux/swagger" -ForegroundColor White
Write-Host ""
Write-Host "  App Insights portal shortcut:" -ForegroundColor White
Write-Host "  $portalBase/overview" -ForegroundColor DarkCyan
Write-Host ""

Write-Talk @(
    "Application Insights = zero-infrastructure observability for .NET apps on App Service."
    "Automatic telemetry: requests, dependencies, exceptions, traces — no code changes."
    "Custom telemetry: TrackEvent / GetMetric / TrackException for business-level insights."
    "Alerts as code via Bicep — consistent, reviewable, deployable to any environment."
    "Same SDK works on Windows and Linux — no rewrite needed when changing platform."
)

Write-Host "  🔗 Cleanup: az group delete --name $ResourceGroup --yes --no-wait" -ForegroundColor DarkGray
Write-Host ""
