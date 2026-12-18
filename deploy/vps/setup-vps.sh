#!/usr/bin/env bash
# Batkhela Marketplace — Offline VPS Bootstrap Script (Ubuntu 22.04 / 24.04 LTS)
# Usage (as root on your VPS): sudo bash setup-vps.sh

set -euo pipefail

DOMAIN="${BATKHELA_DOMAIN:-batkhela.zeelman.online}"
APP_ROOT="/var/www/batkhela"
BACKEND_DIR="$APP_ROOT/backend"
API_DIR="$BACKEND_DIR/api"
ADMIN_WEB_DIR="$APP_ROOT/admin_web"
DB_NAME="${BATKHELA_DB_NAME:-batkhela_marketplace}"
DB_USER="${BATKHELA_DB_USER:-batkhela_user}"
DB_PASS="${BATKHELA_DB_PASS:-$(openssl rand -base64 24 | tr -d '/+=')}"
JWT_SECRET="${BATKHELA_ADMIN_JWT_SECRET:-$(openssl rand -hex 32)}"
ADMIN_EMAIL="${BATKHELA_ADMIN_EMAIL:-admin@batkhela.zeelman.online}"
SUPPORT_WA="${BATKHELA_SUPPORT_WHATSAPP:-923451234567}"
SMTP_FROM="${BATKHELA_SMTP_FROM:-no-reply@batkhela.zeelman.online}"

if [[ "${EUID}" -ne 0 ]]; then
  echo "ERROR: Please run setup-vps.sh as root (sudo bash setup-vps.sh)" >&2
  exit 1
fi

echo "==> [1/7] Installing Nginx, MySQL, PHP-FPM, Certbot, UFW..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y \
  nginx \
  mysql-server \
  php-fpm \
  php-mysql \
  php-mbstring \
  php-curl \
  php-gd \
  php-xml \
  php-zip \
  certbot \
  python3-certbot-nginx \
  ufw \
  openssl \
  unzip

echo "==> [2/7] Detecting PHP-FPM version & configuring upload limits..."
PHP_VER="$(php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;')"
if ! php -r 'exit(version_compare(PHP_VERSION, "8.2.0", ">=") ? 0 : 1);'; then
  echo "ERROR: PHP ${PHP_VER} detected, but Batkhela Marketplace requires PHP 8.2+." >&2
  echo "On Ubuntu 22.04 LTS, enable ppa:ondrej/php (add-apt-repository -y ppa:ondrej/php && apt-get update && apt-get install -y php8.2-fpm php8.2-mysql php8.2-mbstring php8.2-curl php8.2-gd php8.2-xml php8.2-zip) or use Ubuntu 24.04 LTS, then re-run setup-vps.sh." >&2
  exit 1
fi
PHP_INI="/etc/php/${PHP_VER}/fpm/conf.d/99-batkhela.ini"
cat > "${PHP_INI}" <<EOF
upload_max_filesize = 8M
post_max_size = 12M
max_execution_time = 60
memory_limit = 256M
expose_php = Off
EOF

# Ensure stable symlink /run/php/php-fpm.sock if distro only created versioned socket
PHP_FPM_CONF="/etc/php/${PHP_VER}/fpm/pool.d/www.conf"
if grep -qE '^listen\s*=' "${PHP_FPM_CONF}" && ! [[ -S /run/php/php-fpm.sock ]]; then
  echo "Using PHP-FPM ${PHP_VER}; updating Nginx fastcgi_pass if needed..."
fi

echo "==> [3/7] Creating application & secure upload directories..."
mkdir -p \
  "${API_DIR}/uploads/products" \
  "${API_DIR}/uploads/stores" \
  "${API_DIR}/uploads/payments" \
  "${API_DIR}/uploads/deliveries" \
  "${API_DIR}/uploads/kyc" \
  "${ADMIN_WEB_DIR}"

echo "<?php http_response_code(403);" > "${API_DIR}/uploads/index.php" || true
cat > "${API_DIR}/uploads/.htaccess" <<'EOF'
Options -Indexes -ExecCGI
<FilesMatch "\.(php|php[0-9]|phtml|phar|pl|py|cgi|sh)$">
  Require all denied
</FilesMatch>
EOF

echo "==> [4/7] Provisioning MySQL database & least-privilege user..."
systemctl enable --now mysql
mysql <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL

echo "==> [5/7] Writing backend .env (preserving existing if present)..."
ENV_FILE="${BACKEND_DIR}/.env"
if [[ ! -f "${ENV_FILE}" ]]; then
  GENERATED_ADMIN_PASS="$(openssl rand -base64 16 | tr -d '/+=')"
  cat > "${ENV_FILE}" <<EOF
APP_ENV=production
BATKHELA_DB_HOST=127.0.0.1
BATKHELA_DB_NAME=${DB_NAME}
BATKHELA_DB_USER=${DB_USER}
BATKHELA_DB_PASS=${DB_PASS}
BATKHELA_ADMIN_JWT_SECRET=${JWT_SECRET}
BATKHELA_ADMIN_EMAIL=${ADMIN_EMAIL}
BATKHELA_ADMIN_PASSWORD=${GENERATED_ADMIN_PASS}
BATKHELA_ALLOW_DEV_OTP=false
BATKHELA_ALLOWED_ORIGINS=https://${DOMAIN}
BATKHELA_SUPPORT_WHATSAPP=${SUPPORT_WA}
BATKHELA_SMTP_FROM=${SMTP_FROM}
EOF
  echo "Generated initial Admin password in ${ENV_FILE} — please rotate and inspect after setup."
fi

chown -R www-data:www-data "${APP_ROOT}"
chmod 750 "${BACKEND_DIR}" "${API_DIR}"
chmod 755 "${API_DIR}/uploads" "${ADMIN_WEB_DIR}"
chmod 600 "${ENV_FILE}"

echo "==> [6/7] Installing Nginx site configuration..."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NGINX_SRC="${SCRIPT_DIR}/nginx-batkhela.conf"
if [[ -f "${NGINX_SRC}" ]]; then
  sed "s/batkhela\.zeelman\.online/${DOMAIN}/g" "${NGINX_SRC}" > /etc/nginx/sites-available/batkhela.conf
  sed -i "s|unix:/run/php/php-fpm.sock|unix:/run/php/php${PHP_VER}-fpm.sock|g" /etc/nginx/sites-available/batkhela.conf
  ln -sf /etc/nginx/sites-available/batkhela.conf /etc/nginx/sites-enabled/batkhela.conf
  rm -f /etc/nginx/sites-enabled/default
  nginx -t
fi

echo "==> [7/7] Configuring UFW firewall & restarting services..."
ufw allow OpenSSH
ufw allow 'Nginx Full'
ufw --force enable || true

systemctl restart "php${PHP_VER}-fpm"
systemctl restart nginx

echo ""
echo "=================================================================="
echo " Batkhela Marketplace VPS base setup complete!"
echo " Next steps:"
echo "  1. Upload backend/api/index.php to ${API_DIR}/index.php"
echo "  2. Upload built apps/admin_web/build/web/* to ${ADMIN_WEB_DIR}/"
echo "  3. Set real admin/WhatsApp/SMTP values in ${ENV_FILE}"
echo "  4. Enable HTTPS with Let's Encrypt:"
echo "       sudo certbot --nginx -d ${DOMAIN} --non-interactive --agree-tos -m ${ADMIN_EMAIL}"
echo "=================================================================="
