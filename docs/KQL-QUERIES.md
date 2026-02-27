# KQL Queries for App Insights Demo

> Run these queries in **Application Insights → Logs** or in the **Log Analytics workspace**.  
> Adjust the `ago()` time range as needed for your demo window.

---

## 1. Request Performance — Slowest Endpoints

Identify the slowest API endpoints by P95 response time.

```kusto
requests
| where timestamp > ago(1h)
| summarize
    avgDuration    = round(avg(duration), 2),
    p50Duration    = round(percentile(duration, 50), 2),
    p95Duration    = round(percentile(duration, 95), 2),
    p99Duration    = round(percentile(duration, 99), 2),
    requestCount   = count(),
    failedCount    = countif(success == false)
  by name
| extend failureRate = round(100.0 * failedCount / requestCount, 2)
| order by p95Duration desc
| take 10
```

---

## 2. Failed Requests by Endpoint & Status Code

Drill into which endpoints are failing and what HTTP status codes are returned.

```kusto
requests
| where timestamp > ago(1h)
| summarize
    totalRequests  = count(),
    failedRequests = countif(success == false),
    failureRate    = round(100.0 * countif(success == false) / count(), 2)
  by name, resultCode
| where failedRequests > 0
| order by failedRequests desc
```

---

## 3. Dependency Performance (HTTP & SQL)

See how external dependency calls (HTTP APIs, databases) are performing.

```kusto
dependencies
| where timestamp > ago(1h)
| summarize
    avgDuration   = round(avg(duration), 2),
    p95Duration   = round(percentile(duration, 95), 2),
    callCount     = count(),
    failureCount  = countif(success == false)
  by type, target, name
| extend failureRate = round(100.0 * failureCount / callCount, 2)
| order by p95Duration desc
| take 20
```

---

## 4. Custom Events — Order Analytics

Analyze the custom `OrderPlaced` events with their business properties.

```kusto
// Summary by customer tier
customEvents
| where timestamp > ago(1h)
| where name == "OrderPlaced"
| extend
    customerTier  = tostring(customDimensions["CustomerTier"]),
    paymentMethod = tostring(customDimensions["PaymentMethod"]),
    orderId       = tostring(customDimensions["OrderId"]),
    orderTotal    = todouble(customMeasurements["OrderTotal"])
| summarize
    orderCount   = count(),
    totalRevenue = round(sum(orderTotal), 2),
    avgOrderSize = round(avg(orderTotal), 2)
  by customerTier
| order by totalRevenue desc
```

```kusto
// Timeline of order placement
customEvents
| where timestamp > ago(1h)
| where name == "OrderPlaced"
| extend orderTotal = todouble(customMeasurements["OrderTotal"])
| summarize orderCount = count(), revenue = sum(orderTotal) by bin(timestamp, 1m)
| render timechart
```

---

## 5. Exceptions — Top Errors with Stack Traces

Find the most frequent exceptions and inspect their details.

```kusto
// Top exceptions by type and message
exceptions
| where timestamp > ago(1h)
| summarize errorCount = count() by type, outerMessage
| order by errorCount desc
| take 10
```

```kusto
// Full exception details with stack trace
exceptions
| where timestamp > ago(1h)
| where type == "System.InvalidOperationException"
| project
    timestamp,
    type,
    outerMessage,
    customDimensions,
    details[0].parsedStack
| take 5
```

---

## 6. End-to-End Distributed Trace

Correlate all telemetry items (requests, dependencies, traces, exceptions) for a single operation.

```kusto
// Step 1: Find an operation ID
requests
| where timestamp > ago(1h)
| where name contains "orders"
| project timestamp, operation_Id, name, duration, success
| take 5
```

```kusto
// Step 2: View the full trace (replace <OPERATION_ID> with value from Step 1)
union requests, dependencies, traces, exceptions
| where operation_Id == "<OPERATION_ID>"
| order by timestamp asc
| project
    timestamp,
    itemType,
    name = coalesce(name, outerMessage, message),
    duration,
    success,
    resultCode,
    operation_Id,
    operation_ParentId
```

---

## 7. Application Map Data (Cross-Service)

Query the raw data that powers the Application Map visualization.

```kusto
requests
| where timestamp > ago(1h)
| project operation_Id, reqName = name, reqDuration = duration, reqSuccess = success
| join kind=inner (
    dependencies
    | where timestamp > ago(1h)
    | project operation_Id, depType = type, depTarget = target, depName = name, depDuration = duration, depSuccess = success
  ) on operation_Id
| summarize
    avgReqDuration  = round(avg(reqDuration), 2),
    avgDepDuration  = round(avg(depDuration), 2),
    depFailures     = countif(depSuccess == false),
    reqFailures     = countif(reqSuccess == false),
    totalOperations = dcount(operation_Id)
  by reqName, depType, depTarget
| order by totalOperations desc
```

---

## 8. Custom Metrics — Request Metrics Middleware

Query the pre-aggregated metrics from the custom `RequestMetricsMiddleware`.

```kusto
customMetrics
| where timestamp > ago(1h)
| where name in ("RequestsByEndpoint", "RequestDurationMs")
| extend endpoint = tostring(customDimensions["Endpoint"])
| summarize
    totalRequests = sumif(valueSum, name == "RequestsByEndpoint"),
    avgDurationMs = round(avgif(valueSum, name == "RequestDurationMs"), 2)
  by endpoint
| order by totalRequests desc
```

---

## 9. ILogger Traces

View application log messages captured via the ILogger integration.

```kusto
traces
| where timestamp > ago(1h)
| summarize traceCount = count() by severityLevel
| extend severity = case(
    severityLevel == 0, "Verbose",
    severityLevel == 1, "Information",
    severityLevel == 2, "Warning",
    severityLevel == 3, "Error",
    severityLevel == 4, "Critical",
    "Unknown")
| project severity, traceCount
| order by severityLevel asc
```

```kusto
// Recent warning and error logs
traces
| where timestamp > ago(1h)
| where severityLevel >= 2
| project timestamp, severityLevel, message
| order by timestamp desc
| take 20
```
