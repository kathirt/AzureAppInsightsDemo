using Microsoft.AspNetCore.Mvc;

namespace AppInsightsDemo.Api.Controllers;

/// <summary>
/// Lightweight health-check endpoint. Can be used as the target for
/// Application Insights Availability Tests (Standard URL ping test).
/// </summary>
[ApiController]
[Route("api/[controller]")]
public class HealthController : ControllerBase
{
    /// <summary>
    /// GET api/health — returns 200 OK with uptime metadata.
    /// </summary>
    [HttpGet]
    public IActionResult Get()
    {
        return Ok(new
        {
            status = "Healthy",
            timestamp = DateTime.UtcNow,
            environment = Environment.GetEnvironmentVariable("ASPNETCORE_ENVIRONMENT") ?? "Production",
            machineName = Environment.MachineName
        });
    }
}
