namespace AppInsightsDemo.Api.Models;

/// <summary>
/// Request body for the POST /api/orders endpoint.
/// </summary>
public class OrderRequest
{
    /// <summary>Customer tier — e.g. "Gold", "Silver", "Standard".</summary>
    public string? CustomerTier { get; set; } = "Standard";

    /// <summary>Payment method — e.g. "CreditCard", "PayPal", "BankTransfer".</summary>
    public string? PaymentMethod { get; set; } = "CreditCard";

    /// <summary>Order total in USD.</summary>
    public double Total { get; set; } = 49.99;

    /// <summary>Number of items in the order.</summary>
    public int ItemCount { get; set; } = 1;
}
