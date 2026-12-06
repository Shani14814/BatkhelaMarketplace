# Batkhela Marketplace — VPS Production Deployment Guide (Offline Package)

> **Important:** These files prepare a clean production VPS environment for future rollout. Do **not** deploy until you have verified your domain DNS and backed up your environment secrets.

---

## 1. Architecture on VPS
- **Web Server:** Nginx with TLS (Let's Encrypt Certbot) and HSTS/nosniff security headers
- **Backend API:** PHP 8.2+ FPM (`backend/api/index.php`) connected to local MySQL / MariaDB
- **Admin Portal:** Flutter Web release bundle served as static files with SPA fallback (`apps/admin_web/build/web`)
- **Media Storage:** Authenticated upload folders at `/var/www/batkhela/backend/api/uploads/{products,stores,payments,deliveries,kyc}` with PHP/CGI execution blocked at Nginx level

---

## 2. Included Files
| File | Purpose |
| --- | --- |
| `nginx-batkhela.conf` | Nginx site config for API routing (`/api/`), hardened media hosting (`/api/uploads/`), and Admin SPA (`/`) |
| `setup-vps.sh` | Idempotent Ubuntu 22.04 / 24.04 setup script installing Nginx, MySQL, PHP-FPM, UFW, Certbot, DB, and `.env` |
| `DEPLOYMENT_GUIDE.md` | Full checklist for server setup, email OTP delivery, SSL, Flutter builds, and smoke tests |

---

## 3. Server Provisioning Steps (Ubuntu 22.04 / 24.04 LTS)

1. **Point DNS:**
   Create an `A` record pointing `batkhela.zeelman.online` to your VPS public IPv4 address.

2. **Copy `deploy/vps/` to the server and run `setup-vps.sh`:**
   ```bash
   scp -r deploy/vps root@YOUR_VPS_IP:/root/batkhela-vps
   ssh root@YOUR_VPS_IP
   chmod +x /root/batkhela-vps/setup-vps.sh
   sudo bash /root/batkhela-vps/setup-vps.sh
   ```

3. **Review `/var/www/batkhela/backend/.env`:**
   Update `BATKHELA_SUPPORT_WHATSAPP`, `BATKHELA_SMTP_FROM`, and `BATKHELA_ADMIN_PASSWORD` (use a strong password or pre-computed `password_hash(..., PASSWORD_BCRYPT)` / secure password per backend auth expectations):
   ```bash
   sudo nano /var/www/batkhela/backend/.env
   sudo chmod 600 /var/www/batkhela/backend/.env
   sudo chown www-data:www-data /var/www/batkhela/backend/.env
   ```

4. **Upload PHP Backend API:**
   ```bash
   scp backend/api/index.php root@YOUR_VPS_IP:/var/www/batkhela/backend/api/index.php
   ssh root@YOUR_VPS_IP "chown www-data:www-data /var/www/batkhela/backend/api/index.php && chmod 644 /var/www/batkhela/backend/api/index.php"
   ```

5. **Issue Let's Encrypt HTTPS Certificate:**
   ```bash
   sudo certbot --nginx -d batkhela.zeelman.online --redirect --agree-tos -m admin@batkhela.zeelman.online
   ```

---

## 4. Email OTP Delivery Setup (`mail()` / Postfix Relay)
`backend/api/index.php` dispatches Email OTPs via PHP's `mail()` when `channel=email`. On a fresh VPS:
- Install `msmtp-mta` or `postfix` configured with an authenticated SMTP relay (e.g., Hostinger SMTP, Amazon SES, Mailgun, or Postmark) so OTP emails do not land in spam.
- Set SPF (`v=spf1 ...`) and DKIM DNS records for your sending domain matching `BATKHELA_SMTP_FROM`.

---

## 5. Building Production Flutter Clients

1. **Build Super Admin Web (`apps/admin_web`):**
   ```bash
   cd apps/admin_web
   flutter build web --release \
     --dart-define=APP_ENV=production \
     --dart-define=API_BASE_URL=https://batkhela.zeelman.online/api/index.php
   ```
   Upload contents of `apps/admin_web/build/web/` to `/var/www/batkhela/admin_web/`.

2. **Build Production Android APK / App Bundle (`apps/mobile_app`):**
   ```bash
   cd apps/mobile_app
   flutter build apk --release \
     --dart-define=APP_ENV=production \
     --dart-define=API_BASE_URL=https://batkhela.zeelman.online/api/index.php
   ```
   *(Note: In `production` release builds, Demo Testing Mode & Demo 1-Click Super Admin buttons are automatically disabled.)*

---

## 6. Post-Deploy Smoke Checklist
1. `curl -fsS "https://batkhela.zeelman.online/api/index.php?action=health"` returns JSON `status: ok` without exposing stack traces.
2. `POST ?action=send_otp` returns HTTP 200 with `whatsapp_verify_url` (`channel=whatsapp`) or dispatches email (`channel=email`) — **never** includes `dev_otp_code` in production.
3. Open `https://batkhela.zeelman.online/` and verify Admin Web loads cleanly and authenticates via `admin_login` JWT.
4. Test `upload_image` endpoint and verify a `.php` extension inside `/api/uploads/` returns HTTP `403`.
