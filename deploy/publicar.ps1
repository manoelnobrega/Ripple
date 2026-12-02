# Gera o pacote da API para Linux (linux-x64, já com o .NET dentro) e compacta em ripple-api.zip.
# Rode na raiz do repositório:   powershell -ExecutionPolicy Bypass -File deploy\publicar.ps1
$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

if (Test-Path publish-api) { Remove-Item publish-api -Recurse -Force }
if (Test-Path ripple-api.zip) { Remove-Item ripple-api.zip -Force }

dotnet publish Ripple.Api -c Release -r linux-x64 --self-contained true -o publish-api
if ($LASTEXITCODE -ne 0) { throw "dotnet publish falhou." }

# tar.exe (Windows 10+) cria zip com separadores de pasta corretos para o Linux.
tar.exe -a -c -f ripple-api.zip -C publish-api .
if ($LASTEXITCODE -ne 0) { throw "Não consegui criar o zip." }

Write-Host ""
Write-Host "Pronto: $raiz\ripple-api.zip"
Write-Host "Envie este arquivo para a VM pelo SSH no navegador e rode: sudo ripple-atualizar"
