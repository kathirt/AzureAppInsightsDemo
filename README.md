# Azure Application Insights Demo

> **App Service Observability & Performance Tuning** — Instrument, visualize, and act on application telemetry using Application Insights and Azure Monitor for .NET 8 apps hosted on Azure App Service (Windows & Linux).

---

## Architecture

```
┌──────────────────────┐     ┌──────────────────────┐
│  App Service (Win)   │     │  App Service (Linux)  │
│  .NET 8 Web API      │     │  .NET 8 Web API       │
│  ┌────────────────┐  │     │  ┌────────────────┐   │
│  │ OpenTelemetry + │  │     │  │ OpenTelemetry + │   │
│  │ App Insights SDK│  │     │  │ App Insights SDK│   │
│  └───────┬────────┘  │     │  └───────┬────────┘   │
└──────────┼───────────┘     └──────────┼────────────┘
           │                            │
           └────────────┬───────────────┘
                        ▼
           ┌────────────────────────┐
           │   Application Insights  │
           │   (workspace-based)     │
           └───────────┬────────────┘
                       ▼
           ┌────────────────────────┐
           │  Log Analytics Workspace│
           │  (KQL queries, alerts)  │
           └───────────┬────────────┘
                       ▼
           ┌────────────────────────┐
           │   Azure Monitor Alerts  │
           │  ┌──────────────────┐  │
           │  │  Action Group     │  │
           │  │  (Email)          │  │
           │  └──────────────────┘  │
           └────────────────────────┘
```

---

## What This Demo Covers

| # | Capability | Demo Endpoint / Feature |
|---|---|---|
| 1 | **Live Metrics Stream** | Real-time request rates, latency, failures |
| 2 | **Request Telemetry & Performance** | Automatic HTTP request tracking, P95 latencies |
| 3 | **Custom Events & Metrics** | `POST /api/orders` — business events (OrderPlaced, Revenue) |
| 4 | **Distributed Tracing** | `GET /api/orders/{id}` — correlated HTTP dependency calls |
| 5 | **Failure Analysis & Exceptions** | `GET /api/orders/error` — exception tracking, stack traces |
| 6 | **Application Map** | Auto-generated topology of app + dependencies |
| 7 | **Alerts & Action Groups** | Response time, failure rate, and exception spike alerts |

---

## Prerequisites

- [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (v2.50+)
- An Azure subscription with Contributor access
- PowerShell 7+ (for the load generator script)
- (Optional) [GitHub CLI](https://cli.github.com/) for CI/CD workflow

---

## Quick Start

### 1. Deploy Infrastructure

```bash
# Login to Azure
az login

# Create a resource group
az group create --name rg-appinsights-demo --location eastus

# Deploy all resources (App Service Plans, Web Apps, App Insights, Alerts)
az deployment group create \
  --resource-group rg-appinsights-demo \
  --template-file infra/main.bicep \
  --parameters infra/main.bicepparam
```

### 2. Build & Deploy the App

```bash
# Build and publish
dotnet publish src/AppInsightsDemo.Api -c Release -o ./publish

# Deploy to Windows App Service
cd publish && zip -r ../app.zip . && cd ..
az webapp deploy --resource-group rg-appinsights-demo \
  --name appinsights-demo-win --src-path app.zip --type zip

# Deploy to Linux App Service
az webapp deploy --resource-group rg-appinsights-demo \
  --name appinsights-demo-linux --src-path app.zip --type zip
```

### 3. Generate Load & Run Demo

```powershell
# Generate traffic to populate App Insights
.\scripts\generate-load.ps1 -BaseUrl "https://appinsights-demo-win.azurewebsites.net"

# Follow the Demo Guide
# → docs/DEMO-GUIDE.md
```

### 4. Open Azure Portal

Navigate to your **Application Insights** resource in the [Azure Portal](https://portal.azure.com) and explore:
- **Live Metrics** — real-time stream
- **Performance** — request latencies
- **Failures** — exception drill-down
- **Application Map** — topology view
- **Logs** — run KQL queries from `docs/KQL-QUERIES.md`

---

## Project Structure

```
├── .github/workflows/
│   └── deploy.yml              # CI/CD: build → deploy infra → deploy app
├── src/AppInsightsDemo.Api/
│   ├── Controllers/
│   │   ├── WeatherForecastController.cs   # Request telemetry + ILogger demo
│   │   ├── OrdersController.cs            # Custom events, tracing, errors
│   │   └── HealthController.cs            # Health check endpoint
│   ├── Services/
│   │   └── ExternalApiService.cs          # Typed HttpClient for dependency demo
│   ├── Middleware/
│   │   └── RequestMetricsMiddleware.cs    # Custom per-endpoint metrics
│   ├── Models/
│   │   └── OrderRequest.cs               # Order request DTO
│   ├── Program.cs                         # App startup + OTel + AI SDK config
│   ├── appsettings.json                   # Logging & AI connection string
│   └── AppInsightsDemo.Api.csproj         # Project file + NuGet packages
├── infra/
│   ├── main.bicep                         # Orchestration template
│   ├── main.bicepparam                    # Default parameters
│   └── modules/
│       ├── log-analytics.bicep            # Log Analytics Workspace
│       ├── app-insights.bicep             # Application Insights
│       ├── app-service-windows.bicep      # Windows App Service Plan + Web App
│       ├── app-service-linux.bicep        # Linux App Service Plan + Web App
│       └── alerts.bicep                   # Action Group + Metric Alerts
├── scripts/
│   └── generate-load.ps1                  # Load generator for demo prep
├── docs/
│   ├── DEMO-GUIDE.md                      # Step-by-step presenter walkthrough
│   └── KQL-QUERIES.md                     # Ready-to-paste KQL queries
└── README.md                              # This file
```

---

## API Endpoints

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/api/weatherforecast` | Standard weather forecast — request telemetry + ILogger |
| `GET` | `/api/health` | Health check — availability test target |
| `POST` | `/api/orders` | Place order — custom events & metrics |
| `GET` | `/api/orders/{id}` | Get order — dependency tracking & distributed tracing |
| `GET` | `/api/orders/slow` | Slow response (3-8s) — triggers latency alert |
| `GET` | `/api/orders/error` | Throws exception — failure analysis demo |
| `GET` | `/api/orders/random-error` | 50% failure rate — realistic error mix |
| `GET` | `/healthz` | ASP.NET Core health check endpoint |

---

## SDK Configuration

This demo uses **both** SDKs for maximum demo coverage:

| Package | Purpose |
|---|---|
| `Azure.Monitor.OpenTelemetry.AspNetCore` | **Recommended** modern telemetry pipeline (OpenTelemetry-based) |
| `Microsoft.ApplicationInsights.AspNetCore` | Adds `TelemetryClient` for `TrackEvent()`, `GetMetric()`, `TrackException()` |

Both SDKs read the connection string from the `APPLICATIONINSIGHTS_CONNECTION_STRING` environment variable, which is set automatically by the Bicep-deployed App Service configuration.

---

## Infrastructure Details

| Resource | Bicep Type | SKU |
|---|---|---|
| Log Analytics Workspace | `Microsoft.OperationalInsights/workspaces` | PerGB2018 |
| Application Insights | `Microsoft.Insights/components` | Workspace-based |
| App Service Plan (Win) | `Microsoft.Web/serverfarms` | B1 (Basic) |
| App Service Plan (Linux) | `Microsoft.Web/serverfarms` | B1 (Basic) |
| Web App (Win, .NET 8) | `Microsoft.Web/sites` | — |
| Web App (Linux, .NET 8) | `Microsoft.Web/sites` | — |
| Action Group | `Microsoft.Insights/actionGroups` | Email |
| Metric Alert × 3 | `Microsoft.Insights/metricAlerts` | Static threshold |

---

## Cleanup

```bash
az group delete --name rg-appinsights-demo --yes --no-wait
```

---

## References

- [Application Insights for ASP.NET Core](https://learn.microsoft.com/azure/azure-monitor/app/asp-net-core)
- [Azure Monitor OpenTelemetry Distro](https://learn.microsoft.com/azure/azure-monitor/app/opentelemetry-enable)
- [KQL Quick Reference](https://learn.microsoft.com/azure/data-explorer/kql-quick-reference)
- [App Service Monitoring Best Practices](https://learn.microsoft.com/azure/app-service/monitor-app-service)
- [Azure Monitor Alerts](https://learn.microsoft.com/azure/azure-monitor/alerts/alerts-overview)
