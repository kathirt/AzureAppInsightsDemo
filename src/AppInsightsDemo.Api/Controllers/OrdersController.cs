using System.Diagnostics;
using Microsoft.ApplicationInsights;
using Microsoft.AspNetCore.Mvc;
using AppInsightsDemo.Api.Models;
using AppInsightsDemo.Api.Services;

namespace AppInsightsDemo.Api.Controllers;

/// <summary>
/// Demo controller — showcases custom events, custom metrics, dependency
/// tracking via HttpClient, distributed tracing, exception telemetry, and
/// intentional slow / failing endpoints for alert demos.
/// </summary>
[ApiController]
[Route("api/[controller]")]
public class OrdersController : ControllerBase
{
    private readonly ILogger<OrdersController> _logger;
    private readonly TelemetryClient _telemetryClient;
    private readonly ExternalApiService _externalApi;

    public OrdersController(
        ILogger<OrdersController> logger,
        TelemetryClient telemetryClient,
        ExternalApiService externalApi)
    {
        _logger = logger;
        _telemetryClient = telemetryClient;
        _externalApi = externalApi;
    }

    // -----------------------------------------------------------------------
    // POST api/orders — Custom Events & Custom Metrics demo
    // -----------------------------------------------------------------------

    /// <summary>
    /// Simulates placing an order. Tracks a custom event "OrderPlaced" with
    /// properties (OrderId, CustomerTier, PaymentMethod) and a custom metric
    /// (OrderTotal). Also tracks a pre-aggregated metric "OrdersByTier".
    /// </summary>
    [HttpPost]
    public IActionResult PlaceOrder([FromBody] OrderRequest request)
    {
        var orderId = Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();

        _logger.LogInformation(
            "Order {OrderId} placed by {CustomerTier} customer — total ${Total:F2}",
            orderId, request.CustomerTier, request.Total);

        // Custom event with properties and measurements
        _telemetryClient.TrackEvent("OrderPlaced",
            new Dictionary<string, string>
            {
                ["OrderId"] = orderId,
                ["CustomerTier"] = request.CustomerTier ?? "Standard",
                ["PaymentMethod"] = request.PaymentMethod ?? "CreditCard"
            },
            new Dictionary<string, double>
            {
                ["OrderTotal"] = request.Total
            });

        // Pre-aggregated custom metric by tier (efficient for high throughput)
        _telemetryClient.GetMetric("OrdersByTier", "CustomerTier")
            .TrackValue(1, request.CustomerTier ?? "Standard");

        // Revenue metric
        _telemetryClient.GetMetric("Revenue").TrackValue(request.Total);

        return Ok(new { orderId, status = "Placed", total = request.Total });
    }

    // -----------------------------------------------------------------------
    // GET api/orders/{id} — Dependency Tracking & Distributed Tracing demo
    // -----------------------------------------------------------------------

    /// <summary>
    /// Fetches order details by calling an external API (jsonplaceholder).
    /// Demonstrates automatic HTTP dependency tracking and distributed tracing.
    /// Open the Transaction Search blade → pick any request → see the full
    /// end-to-end trace including the outgoing HTTP dependency.
    /// </summary>
    [HttpGet("{id:int}")]
    public async Task<IActionResult> GetOrder(int id)
    {
        _logger.LogInformation("Fetching order {OrderId} — calling external API", id);

        var activity = Activity.Current;
        _logger.LogInformation(
            "Distributed trace — OperationId: {OperationId}, ParentId: {ParentId}",
            activity?.TraceId.ToString(), activity?.ParentSpanId.ToString());

        // This HTTP call is auto-tracked as a dependency by App Insights
        var externalData = await _externalApi.GetPostAsync(id);

        _telemetryClient.TrackEvent("OrderLookedUp",
            properties: new Dictionary<string, string>
            {
                ["OrderId"] = id.ToString(),
                ["ExternalDataRetrieved"] = (externalData != null).ToString()
            });

        return Ok(new
        {
            orderId = id,
            status = "Shipped",
            externalReference = externalData
        });
    }

    // -----------------------------------------------------------------------
    // GET api/orders/slow — Artificial latency for alert demo
    // -----------------------------------------------------------------------

    /// <summary>
    /// Introduces a random 3-8 second delay to trigger the "response time > 3s"
    /// metric alert in Azure Monitor. Call this repeatedly via the load generator
    /// to fire the alert.
    /// </summary>
    [HttpGet("slow")]
    public async Task<IActionResult> SlowOrder()
    {
        var delayMs = Random.Shared.Next(3000, 8000);
        _logger.LogWarning("Slow order endpoint hit — delaying {Delay}ms", delayMs);

        _telemetryClient.TrackEvent("SlowOrderSimulated",
            null,
            new Dictionary<string, double> { ["DelayMs"] = delayMs });

        await Task.Delay(delayMs);

        return Ok(new { message = "Slow response completed", delayMs });
    }

    // -----------------------------------------------------------------------
    // GET api/orders/error — Exception telemetry for failure analysis demo
    // -----------------------------------------------------------------------

    /// <summary>
    /// Throws an exception on purpose. Demonstrates the Failures blade,
    /// exception telemetry, stack traces in App Insights, and TrackException
    /// with custom properties.
    /// </summary>
    [HttpGet("error")]
    public IActionResult ErrorOrder()
    {
        _logger.LogError("Error order endpoint hit — about to throw");

        try
        {
            // Simulate a business logic failure
            throw new InvalidOperationException(
                "Payment gateway timeout — unable to process order.");
        }
        catch (Exception ex)
        {
            _telemetryClient.TrackException(ex,
                new Dictionary<string, string>
                {
                    ["Endpoint"] = "GET /api/orders/error",
                    ["Severity"] = "Critical",
                    ["SimulatedFailure"] = "true"
                },
                new Dictionary<string, double>
                {
                    ["RetryCount"] = 0
                });

            _logger.LogError(ex, "Simulated payment gateway failure");

            return StatusCode(500, new
            {
                error = "PaymentGatewayTimeout",
                message = ex.Message,
                traceId = Activity.Current?.TraceId.ToString()
            });
        }
    }

    // -----------------------------------------------------------------------
    // GET api/orders/random-error — Intermittent 50% failure for demo
    // -----------------------------------------------------------------------

    /// <summary>
    /// Returns 200 or 500 randomly (50/50). Useful for populating the Failures
    /// blade with a realistic mix of successes and errors.
    /// </summary>
    [HttpGet("random-error")]
    public IActionResult RandomError()
    {
        if (Random.Shared.Next(2) == 0)
        {
            _logger.LogError("Random failure triggered");
            throw new ApplicationException("Random transient failure for demo.");
        }

        return Ok(new { message = "Success — no error this time!" });
    }
}
