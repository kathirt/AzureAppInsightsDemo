# App Insights Demo — Presenter Guide

> **Scenario**: A .NET 8 Web API has been migrated to Azure App Service (both Windows and Linux plans). This demo shows how Application Insights and Azure Monitor provide end-to-end observability.

---

## Prerequisites

| Requirement | Details |
|---|---|
| Azure subscription | With Contributor access |
| Resources deployed | Run the Bicep template (see below) |
| App deployed | Use the GitHub Actions pipeline or `az webapp deploy` |
| Azure Portal access | [https://portal.azure.com](https://portal.azure.com) |
| Load generator | `scripts/generate-load.ps1` (PowerShell 7+) |

### Quick Deploy

```bash
# Create resource group
az group create --name rg-appinsights-demo --location eastus

# Deploy infrastructure
az deployment group create \
  --resource-group rg-appinsights-demo \
  --template-file infra/main.bicep \
  --parameters infra/main.bicepparam

# Publish and deploy the app
dotnet publish src/AppInsightsDemo.Api -c Release -o ./publish
az webapp deploy --resource-group rg-appinsights-demo --name appinsights-demo-win --src-path ./publish --type zip
az webapp deploy --resource-group rg-appinsights-demo --name appinsights-demo-linux --src-path ./publish --type zip
```

---

## Demo Section 1: Live Metrics Stream

**Goal**: Show real-time request rates, latency, and failures as they happen.

### Steps

1. **Open Azure Portal** → navigate to your Application Insights resource (`appinsights-demo-ai`).
2. Click **Live Metrics** in the left menu.
3. In a separate terminal, run the load generator:
   ```powershell
   .\scripts\generate-load.ps1 -BaseUrl "https://appinsights-demo-win.azurewebsites.net" -DurationSeconds 60
   ```
4. **Observe in the portal**:
   - **Incoming Requests** chart — shows request rate and latency in real time
   - **Request Duration** — spikes when `/api/orders/slow` is called
   - **Failed Requests** — red spikes when `/api/orders/error` is hit
   - **Server** section — shows connected server instances

### Talking Points
- Live Metrics has **~1 second latency** — no sampling, no delay
- Works with both Windows and Linux App Service
- Shows dependency calls, exceptions, and traces in real time
- No Log Analytics query needed — this is streaming telemetry directly from the SDK

---

## Demo Section 2: Request Telemetry & Performance

**Goal**: Drill into request performance data, identify slow endpoints, and view end-to-end transaction details.

### Steps

1. Navigate to **Performance** blade in Application Insights.
2. Set time range to **Last 30 minutes**.
3. **Overall view**: Show the server response time chart and request count.
4. Click on **Operations** tab — observe the list of endpoints sorted by duration.
5. Click on `GET /api/orders/slow` — show the p50/p95/p99 percentile breakdown.
6. Click **Drill into... → Samples** at the bottom — pick a specific request.
7. **End-to-end transaction view**:
   - Show the timeline with the request and any dependency calls
   - Point out the `operation_Id` that ties everything together
   - Show the request properties: URL, status code, duration, client IP

### Talking Points
- App Insights **automatically captures** every HTTP request — no code changes needed
- Performance blade shows aggregated percentiles — great for spotting regressions
- End-to-end transaction view is the **killer feature** for debugging slow requests
- All telemetry is queryable via KQL in Log Analytics (see Section 7)

---

## Demo Section 3: Custom Events & Custom Metrics

**Goal**: Show how business-specific telemetry (order placed, revenue, customer tier) flows into App Insights.

### Steps

1. Generate some orders:
   ```powershell
   # Place several orders with different tiers
   $tiers = @("Gold", "Silver", "Standard", "Gold", "Standard")
   foreach ($tier in $tiers) {
       $body = @{ customerTier = $tier; paymentMethod = "CreditCard"; total = (Get-Random -Minimum 10 -Maximum 500); itemCount = (Get-Random -Minimum 1 -Maximum 10) } | ConvertTo-Json
       Invoke-RestMethod -Uri "https://appinsights-demo-win.azurewebsites.net/api/orders" -Method Post -Body $body -ContentType "application/json"
   }
   ```

2. Wait 2-3 minutes for telemetry ingestion.

3. **Navigate to Logs** blade → run:
   ```kusto
   customEvents
   | where name == "OrderPlaced"
   | extend tier = tostring(customDimensions["CustomerTier"]),
            total = todouble(customMeasurements["OrderTotal"])
   | summarize orderCount = count(), revenue = sum(total) by tier
   ```

4. **Navigate to Metrics** blade:
   - Namespace: **azure.applicationinsights**
   - Metric: **OrdersByTier** (custom)
   - Split by: **CustomerTier**
   - Show the bar chart of orders by tier

### Talking Points
- Custom events capture **business-meaningful actions** (not just HTTP requests)
- Properties = dimensions (filterable), Measurements = numeric values (aggregatable)
- Pre-aggregated metrics (`GetMetric()`) are efficient even at high throughput
- Business metrics in the same tool as infrastructure metrics = single pane of glass

---

## Demo Section 4: Distributed Tracing & Dependency Tracking

**Goal**: Show how App Insights correlates an inbound request with its outgoing HTTP dependency call using W3C TraceContext.

### Steps

1. Call the order lookup endpoint:
   ```powershell
   Invoke-RestMethod -Uri "https://appinsights-demo-win.azurewebsites.net/api/orders/1"
   ```

2. Navigate to **Transaction search** → filter by `GET /api/orders/{id}`.
3. Click on a request — open the **end-to-end transaction details**.
4. **Show the timeline**:
   - The inbound `GET /api/orders/1` request
   - The outgoing HTTP dependency to `jsonplaceholder.typicode.com`
   - Both share the same `operation_Id`
5. Click the dependency row — show the target URL, duration, status code.
6. Run KQL query:
   ```kusto
   requests
   | where name == "GET /api/orders/{id}"
   | take 1
   | project operation_Id
   ```
   Then:
   ```kusto
   union requests, dependencies, traces, exceptions
   | where operation_Id == "<paste operation_Id>"
   | order by timestamp asc
   | project timestamp, itemType, name, duration, success
   ```

### Talking Points
- **Distributed tracing is automatic** — the SDK injects W3C `traceparent` headers
- Every piece of telemetry (request, dependency, log, exception) shares the same `operation_Id`
- Works across microservices — if the external service also uses App Insights, the trace spans both
- This is how you answer "where did the time go?" for any slow request

---

## Demo Section 5: Failure Analysis & Exception Telemetry

**Goal**: Show the Failures blade, drill into exceptions, view stack traces, and demonstrate smart detection.

### Steps

1. Generate some errors:
   ```powershell
   1..20 | ForEach-Object { 
       try { Invoke-RestMethod -Uri "https://appinsights-demo-win.azurewebsites.net/api/orders/error" } catch {}
       try { Invoke-RestMethod -Uri "https://appinsights-demo-win.azurewebsites.net/api/orders/random-error" } catch {}
   }
   ```

2. Wait 2-3 minutes.

3. Navigate to **Failures** blade:
   - Show the **failed request rate** chart
   - Click on the top failing operation (`GET /api/orders/error`)
   - Show the **exception types** panel — `InvalidOperationException`, `ApplicationException`

4. Click an exception → show the **stack trace** and custom properties:
   - `Endpoint = "GET /api/orders/error"`
   - `Severity = "Critical"`
   - `SimulatedFailure = "true"`

5. Run KQL:
   ```kusto
   exceptions
   | where timestamp > ago(30m)
   | summarize count() by type, outerMessage
   | order by count_ desc
   ```

### Talking Points
- App Insights **automatically catches unhandled exceptions** in the ASP.NET Core pipeline
- `TrackException()` adds **custom properties** for richer root cause analysis
- The Failures blade provides **top-down triage**: overall failure rate → failing operations → specific exceptions → stack traces
- Smart Detection (enabled by default) can **proactively alert** on anomalous failure patterns

---

## Demo Section 6: Application Map

**Goal**: Show the visual topology of the application and its dependencies.

### Steps

1. Navigate to **Application Map** in the Application Insights resource.
2. **Observe the topology**:
   - The .NET 8 API is the central node
   - `jsonplaceholder.typicode.com` appears as an external dependency
   - Each node shows request count, avg duration, and failure rate
3. Click on the dependency node → **Investigate Performance** → see dependency call details.
4. Click on the API node → see the health summary.

### Talking Points
- Application Map is **auto-generated** from telemetry — no configuration needed
- Shows the **health of every component** at a glance
- Clicking any node or edge drills into detailed telemetry
- In a microservices world, this becomes a **full service map** showing all inter-service communication

---

## Demo Section 7: Alerts in Action

**Goal**: Trigger a metric alert and show it in Azure Monitor Alerts.

### Steps

1. The Bicep template deployed three alerts:
   - **High Response Time** — avg response time > 3s
   - **High Failure Rate** — > 10 failed requests in 5 min
   - **Exception Spike** — > 5 exceptions in 5 min

2. Trigger the slow endpoint repeatedly:
   ```powershell
   1..30 | ForEach-Object { 
       Start-Job { Invoke-RestMethod -Uri "https://appinsights-demo-win.azurewebsites.net/api/orders/slow" -TimeoutSec 30 } 
   }
   ```

3. Wait 5-10 minutes for the alert evaluation window.

4. Navigate to **Azure Monitor → Alerts**:
   - Show the fired alert — **High Response Time**
   - Click into the alert → see the metric chart with the threshold line
   - Show the **alert history** and severity

5. Check email — the Action Group sends a notification to the configured address.

### Talking Points
- Alerts are configured **as code** via Bicep — repeatable, version-controlled
- Static thresholds are simple and predictable; Azure Monitor also supports **dynamic thresholds** that learn baselines
- Action Groups can trigger email, SMS, webhook, Logic App, Azure Function, ITSM
- Alerts work on both **metric data** (fast, ~1 min) and **log queries** (more flexible, ~5 min)

---

## Windows vs Linux Comparison Points

| Feature | Windows App Service | Linux App Service |
|---|---|---|
| Auto-instrumentation agent | Full (`~3` extension) | Agent-based (`~3`) |
| Profiler | ✅ Supported | ❌ Not supported |
| Snapshot Debugger | ✅ Supported | ❌ Not supported |
| SDK-based telemetry | ✅ Full | ✅ Full |
| Live Metrics | ✅ | ✅ |
| Custom events/metrics | ✅ | ✅ |
| Dependency tracking | ✅ | ✅ |
| ILogger capture | ✅ | ✅ |

> **Key takeaway**: SDK-based instrumentation (what this demo uses) provides **feature parity** across Windows and Linux. The differences are in the auto-instrumentation agent capabilities.

---

## Cleanup

```bash
az group delete --name rg-appinsights-demo --yes --no-wait
```
