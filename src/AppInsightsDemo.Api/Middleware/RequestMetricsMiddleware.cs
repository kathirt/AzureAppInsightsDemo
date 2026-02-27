using System.Diagnostics;
using Microsoft.ApplicationInsights;

namespace AppInsightsDemo.Api.Middleware;

/// <summary>
/// Custom middleware that captures a pre-aggregated metric "RequestsByEndpoint"
/// for every inbound request. This demonstrates how to track custom metrics
/// at the middleware level, which appear under customMetrics in Log Analytics.
/// </summary>
public class RequestMetricsMiddleware
{
    private readonly RequestDelegate _next;
    private readonly TelemetryClient _telemetryClient;

    public RequestMetricsMiddleware(RequestDelegate next, TelemetryClient telemetryClient)
    {
        _next = next;
        _telemetryClient = telemetryClient;
    }

    public async Task InvokeAsync(HttpContext context)
    {
        var sw = Stopwatch.StartNew();

        try
        {
            await _next(context);
        }
        finally
        {
            sw.Stop();

            var endpoint = context.GetEndpoint()?.DisplayName ?? context.Request.Path.Value ?? "unknown";
            var statusCode = context.Response.StatusCode.ToString();

            // Pre-aggregated metric — efficient even at thousands of RPS
            _telemetryClient
                .GetMetric("RequestsByEndpoint", "Endpoint", "StatusCode")
                .TrackValue(1, endpoint, statusCode);

            // Track response duration as a custom metric
            _telemetryClient
                .GetMetric("RequestDurationMs", "Endpoint")
                .TrackValue(sw.ElapsedMilliseconds, endpoint);
        }
    }
}
