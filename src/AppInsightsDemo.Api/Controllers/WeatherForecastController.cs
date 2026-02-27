using Microsoft.ApplicationInsights;
using Microsoft.AspNetCore.Mvc;

namespace AppInsightsDemo.Api.Controllers;

/// <summary>
/// Demo controller — shows automatic request telemetry, ILogger integration,
/// and basic Application Insights instrumentation.
/// </summary>
[ApiController]
[Route("api/[controller]")]
public class WeatherForecastController : ControllerBase
{
    private static readonly string[] Summaries =
    [
        "Freezing", "Bracing", "Chilly", "Cool", "Mild",
        "Warm", "Balmy", "Hot", "Sweltering", "Scorching"
    ];

    private readonly ILogger<WeatherForecastController> _logger;
    private readonly TelemetryClient _telemetryClient;

    public WeatherForecastController(
        ILogger<WeatherForecastController> logger,
        TelemetryClient telemetryClient)
    {
        _logger = logger;
        _telemetryClient = telemetryClient;
    }

    /// <summary>
    /// GET api/weatherforecast
    /// Returns a 5-day forecast. Demonstrates automatic request telemetry,
    /// ILogger traces captured in App Insights, and a custom event.
    /// </summary>
    [HttpGet(Name = "GetWeatherForecast")]
    public IEnumerable<WeatherForecast> Get()
    {
        _logger.LogInformation("Weather forecast requested at {Time}", DateTime.UtcNow);

        var forecasts = Enumerable.Range(1, 5).Select(index => new WeatherForecast
        {
            Date = DateOnly.FromDateTime(DateTime.Now.AddDays(index)),
            TemperatureC = Random.Shared.Next(-20, 55),
            Summary = Summaries[Random.Shared.Next(Summaries.Length)]
        }).ToArray();

        // Custom event — track how many forecasts were served
        _telemetryClient.TrackEvent("WeatherForecastServed",
            properties: new Dictionary<string, string>
            {
                ["Count"] = forecasts.Length.ToString()
            });

        _logger.LogInformation("Returned {Count} forecasts", forecasts.Length);
        return forecasts;
    }
}

public class WeatherForecast
{
    public DateOnly Date { get; set; }
    public int TemperatureC { get; set; }
    public int TemperatureF => 32 + (int)(TemperatureC / 0.5556);
    public string? Summary { get; set; }
}
