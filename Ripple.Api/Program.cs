using System.Threading.RateLimiting;
using FirebaseAdmin;
using Google.Apis.Auth.OAuth2;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.EntityFrameworkCore;
using Ripple.Api.Data;
using Ripple.Api.Endpoints;
using Ripple.Api.Seguranca;
using Ripple.Api.Services;

var builder = WebApplication.CreateBuilder(args);

// Em produção o banco fica fora da pasta do programa: ConnectionStrings__Ripple="Data Source=/var/lib/ripple/ripple.db".
// Sem configuração, continua usando o ripple.db da pasta do projeto (desenvolvimento).
var conexaoBanco = builder.Configuration.GetConnectionString("Ripple") ?? "Data Source=ripple.db";

builder.Services.AddDbContext<AppDb>(o => o.UseSqlite(conexaoBanco));
builder.Services.AddSingleton<TimeProvider, RelogioBrasil>();
builder.Services.AddScoped<IEventoService, EventoService>();
builder.Services.AddScoped<IResponsavelService, ResponsavelService>();
builder.Services.AddScoped<INotificacaoService, NotificacaoService>();

// Chave de acesso: fora de Development, a API se recusa a subir sem ela (evita publicar aberta por engano).
if (string.IsNullOrWhiteSpace(builder.Configuration["Seguranca:ChaveApi"]) && !builder.Environment.IsDevelopment())
{
    throw new InvalidOperationException(
        "Defina a chave de acesso na variável de ambiente Seguranca__ChaveApi antes de rodar em produção.");
}

// Atrás do Caddy (proxy HTTPS na mesma máquina): usa o IP e o protocolo reais do cliente.
builder.Services.Configure<ForwardedHeadersOptions>(o =>
{
    o.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
});

// Limite por IP: 120 requisições por minuto. Protege o plano gratuito (1 GB de saída por mês) contra abuso.
builder.Services.AddRateLimiter(o =>
{
    o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    o.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(contexto =>
        RateLimitPartition.GetFixedWindowLimiter(
            contexto.Connection.RemoteIpAddress?.ToString() ?? "desconhecido",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 120,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0
            }));
});

// Firebase: a chave da conta de serviço fica fora do Git (veja o .gitignore).
// Sem a chave a API funciona normalmente, só não envia notificações.
// Em produção: Firebase__CredentialPath=/etc/ripple/firebase-service-account.json (caminho absoluto).
var caminhoChave = Path.Combine(
    builder.Environment.ContentRootPath,
    builder.Configuration["Firebase:CredentialPath"] ?? "firebase-service-account.json");

if (File.Exists(caminhoChave))
{
    FirebaseApp.Create(new AppOptions { Credential = GoogleCredential.FromFile(caminhoChave) });
}
else
{
    Console.WriteLine($"AVISO: chave do Firebase não encontrada em {caminhoChave}. Notificações desativadas.");
}

var app = builder.Build();

// Aplica as migrations. Os dados de exemplo só são criados em Development:
// em produção o banco começa vazio.
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDb>();
    db.Database.Migrate();
    if (app.Environment.IsDevelopment())
    {
        await DbSeeder.SeedAsync(db);
    }
}

app.UseForwardedHeaders();
app.UseRateLimiter();
app.UseMiddleware<ChaveApiMiddleware>();

// Sem chave de acesso: serve para conferir se a API está de pé.
app.MapGet("/saude", () => Results.Ok(new { status = "ok" }));

app.MapEventoEndpoints();
app.MapResponsavelEndpoints();

app.Run();
