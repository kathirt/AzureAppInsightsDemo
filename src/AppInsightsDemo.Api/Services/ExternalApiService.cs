namespace AppInsightsDemo.Api.Services;

/// <summary>
/// Typed HttpClient that calls the JSONPlaceholder public API.
/// All outgoing HTTP calls are automatically tracked as dependencies
/// by Application Insights, including distributed tracing correlation
/// (W3C traceparent header is propagated automatically).
/// </summary>
public class ExternalApiService
{
    private readonly HttpClient _httpClient;
    private readonly ILogger<ExternalApiService> _logger;

    public ExternalApiService(HttpClient httpClient, ILogger<ExternalApiService> logger)
    {
        _httpClient = httpClient;
        _logger = logger;
    }

    /// <summary>
    /// Fetches a "post" from JSONPlaceholder — simulates looking up order
    /// details from an external microservice.
    /// </summary>
    public async Task<object?> GetPostAsync(int id)
    {
        _logger.LogInformation("Calling external API for post {Id}", id);

        var response = await _httpClient.GetAsync($"/posts/{id}");
        response.EnsureSuccessStatusCode();

        var content = await response.Content.ReadAsStringAsync();
        _logger.LogInformation("External API returned {Length} bytes", content.Length);

        return System.Text.Json.JsonSerializer.Deserialize<object>(content);
    }

    /// <summary>
    /// Fetches comments for a post — demonstrates a second dependency call
    /// in the same distributed trace.
    /// </summary>
    public async Task<object?> GetCommentsAsync(int postId)
    {
        _logger.LogInformation("Calling external API for comments on post {PostId}", postId);

        var response = await _httpClient.GetAsync($"/posts/{postId}/comments");
        response.EnsureSuccessStatusCode();

        var content = await response.Content.ReadAsStringAsync();
        return System.Text.Json.JsonSerializer.Deserialize<object>(content);
    }
}
