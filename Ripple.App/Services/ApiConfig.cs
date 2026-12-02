namespace Ripple.App.Services;

/// <summary>
/// Endereço e chave de acesso da Ripple.Api.
/// Os valores reais ficam em ApiConfig.Local.cs, que NÃO vai para o Git (veja ApiConfig.Local.cs.exemplo).
/// Sem esse arquivo, o app usa o endereço de desenvolvimento e não envia chave.
/// </summary>
public static partial class ApiConfig
{
#if ANDROID
    // O emulador Android enxerga o PC em 10.0.2.2 (localhost seria o próprio emulador).
    private const string UrlPadrao = "http://10.0.2.2:5080";
#else
    private const string UrlPadrao = "http://localhost:5080";
#endif

    public static string BaseUrl { get; private set; } = UrlPadrao;
    public static string ChaveApi { get; private set; } = "";

    static ApiConfig() => Personalizar();

    // Implementado (opcionalmente) em ApiConfig.Local.cs.
    static partial void Personalizar();
}
