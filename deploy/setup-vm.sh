#!/usr/bin/env bash
# Configuração inicial da VM (Ubuntu 24.04 LTS). Rode UMA vez:
#   sudo bash setup-vm.sh SEU-SUBDOMINIO.duckdns.org
# Instala o Caddy (HTTPS), cria o serviço da API, o usuário "ripple", a chave de acesso,
# o backup diário do banco e os comandos "ripple-atualizar" e "ripple-backup".
set -euo pipefail

DOMINIO="${1:-}"
if [[ -z "$DOMINIO" ]]; then
  echo "Uso: sudo bash setup-vm.sh SEU-SUBDOMINIO.duckdns.org"
  exit 1
fi
if [[ $EUID -ne 0 ]]; then
  echo "Rode com sudo."
  exit 1
fi

echo "==> Pacotes"
apt-get update
apt-get install -y unzip sqlite3 tzdata curl gnupg openssl debian-keyring debian-archive-keyring apt-transport-https
# O .NET precisa do ICU; o nome do pacote muda conforme a versão do Ubuntu.
ICU_PKG="$(apt-cache search --names-only '^libicu[0-9]+$' | awk '{print $1}' | sort -V | tail -n1)"
if [[ -n "$ICU_PKG" ]]; then apt-get install -y "$ICU_PKG"; fi

echo "==> Swap de 1 GB (a VM tem só 1 GB de RAM)"
if ! swapon --show | grep -q /swapfile; then
  fallocate -l 1G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo "==> Caddy"
if ! command -v caddy >/dev/null 2>&1; then
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list
  chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
  apt-get update
  apt-get install -y caddy
fi

echo "==> Usuário e pastas"
id ripple >/dev/null 2>&1 || useradd --system --home-dir /var/lib/ripple --shell /usr/sbin/nologin ripple
mkdir -p /opt/ripple /etc/ripple
chown -R ripple:ripple /opt/ripple
chown root:ripple /etc/ripple
chmod 750 /etc/ripple

echo "==> Configuração (chave de acesso)"
CHAVE_NOVA=""
if [[ ! -f /etc/ripple/ripple.env ]]; then
  CHAVE_NOVA="$(openssl rand -hex 24)"
  cat > /etc/ripple/ripple.env <<EOF_ENV
Seguranca__ChaveApi=$CHAVE_NOVA
ConnectionStrings__Ripple="Data Source=/var/lib/ripple/ripple.db"
Firebase__CredentialPath=/etc/ripple/firebase-service-account.json
EOF_ENV
  chown root:ripple /etc/ripple/ripple.env
  chmod 640 /etc/ripple/ripple.env
fi

echo "==> Serviço da API"
cat > /etc/systemd/system/ripple-api.service <<'EOF_SERVICO'
[Unit]
Description=Ripple API
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ripple
Group=ripple
WorkingDirectory=/opt/ripple
ExecStart=/opt/ripple/Ripple.Api
Restart=always
RestartSec=5
EnvironmentFile=/etc/ripple/ripple.env
Environment=ASPNETCORE_ENVIRONMENT=Production
Environment=ASPNETCORE_URLS=http://127.0.0.1:5080
Environment=HOME=/var/lib/ripple
Environment=DOTNET_NOLOGO=1
StateDirectory=ripple
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF_SERVICO
systemctl daemon-reload
systemctl enable ripple-api

echo "==> Caddy (HTTPS para $DOMINIO)"
cat > /etc/caddy/Caddyfile <<EOF_CADDY
$DOMINIO {
	encode gzip
	reverse_proxy 127.0.0.1:5080
}
EOF_CADDY
systemctl enable caddy
systemctl restart caddy

echo "==> Comando ripple-atualizar"
cat > /usr/local/sbin/ripple-atualizar <<'EOF_ATUALIZAR'
#!/usr/bin/env bash
# Instala a API a partir do ripple-api.zip enviado para a sua pasta pessoal.
# Uso: sudo ripple-atualizar [caminho-do-zip]
set -euo pipefail
ZIP="${1:-/home/${SUDO_USER:-$USER}/ripple-api.zip}"
if [[ ! -f "$ZIP" ]]; then echo "Não achei $ZIP. Envie o ripple-api.zip pelo SSH no navegador."; exit 1; fi

systemctl stop ripple-api 2>/dev/null || true
find /opt/ripple -mindepth 1 -delete
unzip -oq "$ZIP" -d /opt/ripple
chmod +x /opt/ripple/Ripple.Api
chown -R ripple:ripple /opt/ripple
systemctl start ripple-api

sleep 4
systemctl --no-pager --lines=12 status ripple-api || true
echo
echo -n "Teste local da API: "
curl -fsS http://127.0.0.1:5080/saude || echo "FALHOU (veja: sudo journalctl -u ripple-api -n 50)"
echo
EOF_ATUALIZAR
chmod +x /usr/local/sbin/ripple-atualizar

echo "==> Backup diário do banco"
cat > /usr/local/sbin/ripple-backup <<'EOF_BACKUP'
#!/usr/bin/env bash
# Copia o banco com segurança (mesmo com a API rodando) e guarda os últimos 14 dias.
set -euo pipefail
DESTINO=/var/backups/ripple
BANCO=/var/lib/ripple/ripple.db
[[ -f "$BANCO" ]] || exit 0
mkdir -p "$DESTINO"
ARQ="$DESTINO/ripple-$(date +%F).db"
rm -f "$ARQ" "$ARQ.gz"
sqlite3 "$BANCO" ".backup '$ARQ'"
gzip -f "$ARQ"
find "$DESTINO" -name 'ripple-*.db.gz' -mtime +14 -delete
EOF_BACKUP
chmod +x /usr/local/sbin/ripple-backup
echo '15 3 * * * root /usr/local/sbin/ripple-backup' > /etc/cron.d/ripple-backup
chmod 644 /etc/cron.d/ripple-backup

echo
echo "============================================================"
echo " VM configurada."
if [[ -n "$CHAVE_NOVA" ]]; then
  echo
  echo " CHAVE DE ACESSO DA API (copie agora para o ApiConfig.Local.cs do app):"
  echo "   $CHAVE_NOVA"
  echo " Ela também fica em /etc/ripple/ripple.env"
fi
echo
echo " Próximos passos:"
echo "  1) Envie o firebase-service-account.json pelo SSH e rode:"
echo "       sudo install -o root -g ripple -m 640 ~/firebase-service-account.json /etc/ripple/ && rm ~/firebase-service-account.json"
echo "  2) Envie o ripple-api.zip e rode:  sudo ripple-atualizar"
echo "  3) Teste:  curl https://$DOMINIO/saude"
echo "============================================================"
