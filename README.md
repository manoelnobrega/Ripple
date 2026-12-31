# Ripple — Aplicativo Mobile e API Backend

<p align="center">
  <img src="asset/ripple-banner.png" alt="Ripple — Aplicativo Mobile e API Backend" width="100%">
</p>

> **Aplicativo Android (.NET MAUI) com conexão Bluetooth Low Energy (BLE) à boia inteligente, API REST (ASP.NET Core + SQLite) e alertas push em tempo real via Firebase.**

---

## Sobre o Projeto

O **Ripple** é o aplicativo funcional e backend do sistema de segurança para piscinas contra quedas acidentais. Ele evolui a interface do protótipo visual para uma solução completa integrada ao hardware da boia.

### Funcionalidades Principais
- **Conexão BLE com a Boia:** descoberta automática e comunicação direta com o firmware via Nordic UART Service (NUS), recebendo alertas de queda e nível de bateria em tempo real, além de enviar comando de rearme.
- **Alertas Push de Emergência:** envio de notificações de alta prioridade para os responsáveis cadastrados através do Firebase Cloud Messaging (FCM).
- **Gerenciamento de Responsáveis:** cadastro e remoção de até 5 responsáveis vinculados à piscina.
- **Histórico de Eventos:** registro persistente em banco SQLite com visualização gráfica semanal e mensal (*Queda*, *Descartado* e *Teste*).

---

## Estrutura do Repositório

```text
Ripple/
├── asset/                          # Imagens da documentação
│   └── ripple-banner.png
├── Ripple.App/                     # Aplicativo Android em .NET MAUI (HybridWebView + BLE + Push)
│   ├── Platforms/Android/          # Manifesto, permissões BLE/Notificações e google-services.json
│   ├── Resources/Raw/wwwroot/      # Interface HTML/CSS/JS adaptada do protótipo visual
│   └── Services/                   # Serviços de BLE (Plugin.BLE), Push (FCM), HTTP e ponte JS/C#
├── Ripple.Api/                     # API REST em ASP.NET Core + Entity Framework Core (SQLite)
│   ├── Data/                       # Contexto do banco (AppDb) e dados iniciais de exemplo (DbSeeder)
│   ├── Endpoints/                  # Rotas /api/eventos e /api/responsaveis
│   ├── Entities/ & Dtos/           # Modelos de domínio e contratos JSON
│   ├── Migrations/                 # Migrations do EF Core
│   └── Services/                   # Regras de negócio e envio de notificações Firebase
├── Ripple.Api.Tests/               # Suíte de testes automatizados com xUnit
└── Ripple.slnx                     # Solução .NET 10
```

---

## Tecnologias

- **.NET 10 & .NET MAUI (`HybridWebView`):** aplicativo Android nativo que hospeda a interface web e expõe recursos do aparelho via ponte C# (`RippleBridge`).
- **Bluetooth Low Energy (`Plugin.BLE`):** comunicação em tempo real com a boia ESP32-S3 via GATT/NUS.
- **ASP.NET Core + SQLite (EF Core):** API REST para persistência de eventos e responsáveis.
- **Firebase Cloud Messaging (`FirebaseAdmin` & `Plugin.FirebasePushNotifications`):** disparo e recebimento de notificações push.
- **xUnit:** testes automatizados dos serviços da API.

---

## Como Executar

### Pré-requisitos
- **.NET 10 SDK** (com workload `maui-android` para compilar o aplicativo Android).
- Dispositivo Android físico com **Bluetooth LE** (recomendado para testar a integração com a boia).

### 1. Executar os Testes

```bash
dotnet test Ripple.Api.Tests/Ripple.Api.Tests.csproj
```

### 2. Executar a API (`Ripple.Api`)

```bash
dotnet run --project Ripple.Api/Ripple.Api.csproj
```

- Por padrão, a API sobe em `http://localhost:5080` e cria o banco SQLite (`ripple.db`) automaticamente.
- Para habilitar push notifications reais, adicione a chave do Firebase em `Ripple.Api/firebase-service-account.json` (sem ela, a API funciona normalmente com notificações desativadas).

### 3. Executar o Aplicativo Android (`Ripple.App`)

- Em `Ripple.App/Services/ApiClient.cs`, ajuste a `BaseUrl` para o endereço da API acessível pelo celular/emulador (`http://10.0.2.2:5080` no emulador ou o IP da máquina na rede local).
- Compile e execute no Android:

```bash
dotnet build Ripple.App/Ripple.App.csproj -t:Run -f net10.0-android
```

---

## Ecossistema Ripple

O projeto **Ripple** é composto por três repositórios complementares:

- **[`samuelocosta/ripple-firmware`](https://github.com/samuelocosta/ripple-firmware) (Firmware da Boia):** firmware para **ESP32-S3** (ESP-IDF + NimBLE) responsável pela detecção inercial de quedas, telemetria de bateria, alertas BLE em tempo real e atualizações BLE OTA.
- **[`victor-torres05/ripple-app`](https://github.com/victor-torres05/ripple-app) (Protótipo / Mock Visual):** interface conceitual estática (PWA) com dados simulados utilizada como base visual para a tela embarcada neste aplicativo.
- **[`manoelnobrega/Ripple`](https://github.com/manoelnobrega/Ripple) (Aplicativo Funcional + API):** este repositório, integrando a interface ao firmware via BLE, persistência em SQLite e notificações push.
