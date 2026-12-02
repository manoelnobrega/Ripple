using System.Security.Cryptography;
using System.Text;

namespace Ripple.Api.Seguranca;

/// <summary>
/// Exige o cabeçalho "X-Api-Key" em todas as rotas /api/*. A chave esperada vem da configuração
/// "Seguranca:ChaveApi" (em produção: variável de ambiente Seguranca__ChaveApi).
/// Sem chave configurada (só permitido em Development), libera tudo, como era antes.
/// </summary>
public class ChaveApiMiddleware
{
    public const string Cabecalho = "X-Api-Key";

    private readonly RequestDelegate _proximo;
    private readonly byte[]? _chaveEsperada;

    public ChaveApiMiddleware(RequestDelegate proximo, IConfiguration configuracao)
    {
        _proximo = proximo;
        var chave = configuracao["Seguranca:ChaveApi"];
        _chaveEsperada = string.IsNullOrWhiteSpace(chave) ? null : Encoding.UTF8.GetBytes(chave);
    }

    public async Task InvokeAsync(HttpContext contexto)
    {
        if (_chaveEsperada is not null && contexto.Request.Path.StartsWithSegments("/api"))
        {
            var enviada = Encoding.UTF8.GetBytes(contexto.Request.Headers[Cabecalho].ToString());

            // Comparação em tempo constante, para não vazar a chave por diferença de tempo.
            if (!CryptographicOperations.FixedTimeEquals(enviada, _chaveEsperada))
            {
                contexto.Response.StatusCode = StatusCodes.Status401Unauthorized;
                await contexto.Response.WriteAsJsonAsync(new { erro = "Chave de acesso inválida." });
                return;
            }
        }

        await _proximo(contexto);
    }
}
