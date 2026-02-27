using Azure.Monitor.OpenTelemetry.AspNetCore;
using AppInsightsDemo.Api.Middleware;
using AppInsightsDemo.Api.Services;

var builder = WebApplication.CreateBuilder(args);

// ---------------------------------------------------------------------------
// 1. OpenTelemetry + Azure Monitor (recommended for new .NET 8 apps)
//    Reads APPLICATIONINSIGHTS_CONNECTION_STRING from env / appsettings.json
// ---------------------------------------------------------------------------
builder.Services.AddOpenTelemetry().UseAzureMonitor();

// ---------------------------------------------------------------------------
// 2. Classic Application Insights SDK (adds TelemetryClient for custom events
//    and metrics — TrackEvent, GetMetric, TrackException, etc.)
// ---------------------------------------------------------------------------
builder.Services.AddApplicationInsightsTelemetry();

// ---------------------------------------------------------------------------
// 3. HttpClientFactory — enables automatic dependency tracking for outgoing
//    HTTP calls with distributed tracing correlation
// ---------------------------------------------------------------------------
builder.Services.AddHttpClient<ExternalApiService>(client =>
{
    client.BaseAddress = new Uri("https://jsonplaceholder.typicode.com");
    client.Timeout = TimeSpan.FromSeconds(30);
});

// ---------------------------------------------------------------------------
// 4. Application services
// ---------------------------------------------------------------------------
builder.Services.AddCors();
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();
builder.Services.AddHealthChecks();

var app = builder.Build();

// ---------------------------------------------------------------------------
// 5. Middleware pipeline
// ---------------------------------------------------------------------------
app.UseSwagger();
app.UseSwaggerUI();

app.UseHttpsRedirection();

// Serve the demo UI from wwwroot/index.html at the root URL
app.UseDefaultFiles();
app.UseStaticFiles();

// Custom middleware — tracks per-endpoint request count as a custom metric
app.UseMiddleware<RequestMetricsMiddleware>();

// CORS for local development (demo UI running on a different port)
app.UseCors(policy => policy.AllowAnyOrigin().AllowAnyMethod().AllowAnyHeader());

app.UseAuthorization();

app.MapControllers();
app.MapHealthChecks("/healthz");

app.Run();
