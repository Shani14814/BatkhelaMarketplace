<?php
declare(strict_types=1);

/**
 * Load optional .env file from safe locations without overriding process env vars.
 */
function loadOptionalDotEnv(): void {
    $candidates = [
        dirname(__DIR__) . '/.env',
        dirname(__DIR__, 2) . '/.env',
    ];
    foreach ($candidates as $path) {
        if (!is_file($path) || !is_readable($path)) {
            continue;
        }
        $lines = @file($path, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
        if (!is_array($lines)) {
            continue;
        }
        foreach ($lines as $line) {
            $trimmed = trim($line);
            if ($trimmed === '' || $trimmed[0] === '#' || strpos($trimmed, '=') === false) {
                continue;
            }
            list($key, $value) = explode('=', $trimmed, 2);
            $key = trim($key);
            $value = trim($value);
            if ($key === '') {
                continue;
            }
            if ((substr($value, 0, 1) === '"' && substr($value, -1) === '"') ||
                (substr($value, 0, 1) === "'" && substr($value, -1) === "'")) {
                $value = substr($value, 1, -1);
            }
            if (getenv($key) === false && !isset($_ENV[$key]) && !isset($_SERVER[$key])) {
                putenv("{$key}={$value}");
                $_ENV[$key] = $value;
            }
        }
        break;
    }
}

loadOptionalDotEnv();

function getEnvValue(string $key, ?string $default = null): ?string {
    $val = getenv($key);
    if ($val === false && isset($_ENV[$key])) {
        $val = (string)$_ENV[$key];
    }
    if ($val === false && isset($_SERVER[$key])) {
        $val = (string)$_SERVER[$key];
    }
    if ($val === false || trim((string)$val) === '') {
        return $default;
    }
    return trim((string)$val);
}

function isLocalEnvironment(): bool {
    $env = strtolower((string)(getEnvValue('APP_ENV', 'production') ?? 'production'));
    return $env === 'local' || $env === 'development';
}

function sendJsonError(int $statusCode, string $error, string $code): void {
    http_response_code($statusCode);
    echo json_encode(['ok' => false, 'error' => $error, 'code' => $code]);
    exit;
}

function requireEnvInProduction(string $key, ?string $localDefault = null): string {
    $val = getEnvValue($key);
    if ($val !== null && $val !== '') {
        return $val;
    }
    if (isLocalEnvironment() && $localDefault !== null) {
        return $localDefault;
    }
    sendJsonError(
        500,
        "Server configuration error: Missing required environment variable {$key}",
        'MISCONFIGURED_ENV'
    );
    return '';
}

function configureCorsHeaders(): void {
    header('Vary: Origin');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    header('Pragma: no-cache');
    header('Content-Type: application/json; charset=utf-8');

    $origin = trim((string)($_SERVER['HTTP_ORIGIN'] ?? ''));
    if ($origin === '') {
        // Native mobile HTTP clients (Android/iOS) typically do not send Origin.
        if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
            http_response_code(200);
            echo json_encode(['ok' => true]);
            exit;
        }
        return;
    }

    $normalizedOrigin = rtrim(strtolower($origin), '/');
    $allowedRaw = (string)(getEnvValue('BATKHELA_ALLOWED_ORIGINS', '') ?? '');
    $allowedOrigins = [];
    foreach (explode(',', $allowedRaw) as $candidate) {
        $norm = rtrim(strtolower(trim($candidate)), '/');
        if ($norm !== '' && $norm !== '*') {
            $allowedOrigins[] = $norm;
        }
    }

    $isOriginAllowed = false;
    if (in_array($normalizedOrigin, $allowedOrigins, true)) {
        $isOriginAllowed = true;
    } elseif (isLocalEnvironment()) {
        if (empty($allowedOrigins) &&
            (strpos($normalizedOrigin, 'http://localhost') === 0 ||
             strpos($normalizedOrigin, 'http://127.0.0.1') === 0)) {
            $isOriginAllowed = true;
        } elseif ($allowedRaw === '*') {
            $isOriginAllowed = true;
        }
    }

    if ($isOriginAllowed) {
        header("Access-Control-Allow-Origin: {$origin}");
        header('Access-Control-Allow-Credentials: true');
        if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
            http_response_code(200);
            echo json_encode(['ok' => true]);
            exit;
        }
        return;
    }

    sendJsonError(403, 'Origin not permitted by CORS policy', 'CORS_FORBIDDEN');
}

configureCorsHeaders();

$dbHost = requireEnvInProduction('BATKHELA_DB_HOST', 'localhost');
$dbName = requireEnvInProduction('BATKHELA_DB_NAME', 'batkhela_marketplace');
$dbUser = requireEnvInProduction('BATKHELA_DB_USER', 'root');
$dbPass = requireEnvInProduction('BATKHELA_DB_PASS', '');

// Validate JWT secret up front in production so server fails safely if unconfigured.
$jwtSecretBootCheck = requireEnvInProduction('BATKHELA_ADMIN_JWT_SECRET', 'batkhela_local_dev_jwt_secret_change_me');

try {
    $pdo = new PDO(
        "mysql:host={$dbHost};dbname={$dbName};charset=utf8mb4",
        $dbUser,
        $dbPass,
        [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        ]
    );
} catch (Throwable $e) {
    $msg = isLocalEnvironment()
        ? 'Database connection failed: ' . $e->getMessage()
        : 'Database service unavailable';
    sendJsonError(500, $msg, 'DB_CONNECTION_FAILED');
}

// Ensure all marketplace tables exist
$pdo->exec("
CREATE TABLE IF NOT EXISTS btk_stores (
    id VARCHAR(64) PRIMARY KEY,
    sort_order INT NOT NULL DEFAULT 999,
    data_json LONGTEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_products (
    id VARCHAR(64) PRIMARY KEY,
    vendor_id VARCHAR(64) NOT NULL,
    data_json LONGTEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_vendor (vendor_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_orders (
    id VARCHAR(64) PRIMARY KEY,
    order_number INT NOT NULL DEFAULT 1000,
    vendor_id VARCHAR(64) NOT NULL DEFAULT 'store-1',
    status VARCHAR(32) NOT NULL DEFAULT 'placed',
    data_json LONGTEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_order_vendor (vendor_id),
    INDEX idx_order_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_rider_telemetry (
    id VARCHAR(64) PRIMARY KEY,
    rider_lat DOUBLE NOT NULL DEFAULT 34.6194,
    rider_lng DOUBLE NOT NULL DEFAULT 71.9735,
    rider_heading DOUBLE NOT NULL DEFAULT 0.0,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_otps (
    id INT AUTO_INCREMENT PRIMARY KEY,
    phone VARCHAR(32) NOT NULL,
    otp_code VARCHAR(128) NOT NULL,
    channel VARCHAR(20) NOT NULL DEFAULT 'whatsapp',
    email VARCHAR(191) NULL,
    is_verified TINYINT(1) NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME NOT NULL,
    INDEX idx_phone (phone),
    INDEX idx_otp (otp_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_users (
    id VARCHAR(64) PRIMARY KEY,
    phone VARCHAR(32) NOT NULL,
    full_name VARCHAR(128) NOT NULL,
    role VARCHAR(32) NOT NULL DEFAULT 'customer',
    status VARCHAR(32) NOT NULL DEFAULT 'active',
    data_json LONGTEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_user_phone (phone),
    INDEX idx_user_role (role)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_platform_settings (
    id VARCHAR(32) PRIMARY KEY,
    data_json LONGTEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_categories (
    id VARCHAR(64) PRIMARY KEY,
    display_order INT NOT NULL DEFAULT 0,
    is_enabled TINYINT(1) NOT NULL DEFAULT 1,
    data_json LONGTEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS btk_promotions (
    id VARCHAR(64) PRIMARY KEY,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    data_json LONGTEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
");

// Safe idempotent column upgrades using INFORMATION_SCHEMA.COLUMNS
function ensureColumnExists(PDO $pdo, string $table, string $column, string $definition): void {
    try {
        $stmt = $pdo->prepare("
            SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :t AND COLUMN_NAME = :c
        ");
        $stmt->execute([':t' => $table, ':c' => $column]);
        if ((int)$stmt->fetchColumn() === 0) {
            $pdo->exec("ALTER TABLE `{$table}` ADD COLUMN `{$column}` {$definition}");
        }
    } catch (Throwable $_) {}
}

try {
    $pdo->exec("ALTER TABLE btk_otps MODIFY COLUMN otp_code VARCHAR(128) NOT NULL");
} catch (Throwable $_) {}
ensureColumnExists($pdo, 'btk_otps', 'email', 'VARCHAR(191) NULL AFTER channel');
ensureColumnExists($pdo, 'btk_otps', 'full_name', 'VARCHAR(128) NULL AFTER email');
ensureColumnExists($pdo, 'btk_users', 'username', 'VARCHAR(64) NULL AFTER phone');
ensureColumnExists($pdo, 'btk_users', 'assigned_store_id', 'VARCHAR(64) NULL AFTER status');
ensureColumnExists($pdo, 'btk_users', 'is_online', 'TINYINT(1) NOT NULL DEFAULT 1 AFTER assigned_store_id');
ensureColumnExists($pdo, 'btk_stores', 'lat', 'DECIMAL(10,7) NULL AFTER sort_order');
ensureColumnExists($pdo, 'btk_stores', 'lng', 'DECIMAL(10,7) NULL AFTER lat');
ensureColumnExists($pdo, 'btk_stores', 'address', 'VARCHAR(255) NULL AFTER lng');
ensureColumnExists($pdo, 'btk_stores', 'delivery_radius_km', 'DECIMAL(6,2) NOT NULL DEFAULT 5.00 AFTER address');
ensureColumnExists($pdo, 'btk_rider_telemetry', 'location_name', 'VARCHAR(255) NULL AFTER rider_heading');
try {
    $pdo->exec("ALTER TABLE btk_users ADD INDEX idx_user_username (username)");
} catch (Throwable $_) {}

function parseValidCoord($value, float $min, float $max): ?float {
    if ($value === null || $value === '') {
        return null;
    }
    if (!is_numeric($value)) {
        return null;
    }
    $f = (float)$value;
    if (!is_finite($f) || $f < $min || $f > $max) {
        return null;
    }
    return round($f, 7);
}

function parseValidRadiusKm($value, float $default = 5.0): float {
    if ($value === null || $value === '' || !is_numeric($value)) {
        return $default;
    }
    $r = (float)$value;
    if (!is_finite($r)) {
        return $default;
    }
    return round(max(1.0, min(50.0, $r)), 2);
}

$action = $_GET['action'] ?? 'state';
$rawBody = file_get_contents('php://input');
$body = !empty($rawBody) ? json_decode($rawBody, true) : [];
if (!is_array($body)) {
    $body = [];
}

function normalizePhone($phone) {
    $clean = preg_replace('/[^0-9+]/', '', trim((string)$phone));
    if (strpos($clean, '0') === 0) {
        $clean = '+92' . substr($clean, 1);
    } elseif (strpos($clean, '92') === 0 && strpos($clean, '+') !== 0) {
        $clean = '+' . $clean;
    } elseif (strpos($clean, '+') !== 0 && strlen($clean) >= 10) {
        $clean = '+92' . $clean;
    }
    return $clean;
}

// ----------------------------------------------------
// SECURITY & AUTHENTICATION SUBSYSTEM
// ----------------------------------------------------
function isDevEnvironment(): bool {
    if (!isLocalEnvironment()) {
        return false;
    }
    $flag = strtolower((string)(getEnvValue('BATKHELA_ALLOW_DEV_OTP', '0') ?? '0'));
    return $flag === '1' || $flag === 'true' || $flag === 'yes';
}

function getJwtSecret(): string {
    return (string)$GLOBALS['jwtSecretBootCheck'];
}

function getAdminJwtSecret(): string {
    return getJwtSecret();
}

function base64UrlEncode(string $data): string {
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function base64UrlDecode(string $data): string {
    $remainder = strlen($data) % 4;
    if ($remainder !== 0) {
        $data .= str_repeat('=', 4 - $remainder);
    }
    $decoded = base64_decode(strtr($data, '-_', '+/'), true);
    return $decoded === false ? '' : $decoded;
}

function isPlaceholderFullName(string $name): bool {
    $norm = strtolower(trim($name));
    return $norm === ''
        || in_array($norm, ['marketplace user', 'batkhela customer', 'batkhela user', 'user', 'customer'], true);
}

function getDefaultJwtTtlForRole(string $role): int {
    $r = strtolower(trim($role));
    if ($r === 'super_admin' || $r === 'admin') {
        return 86400; // 24 hours for admin web console
    }
    return 7776000; // 90 days sliding session for customer/vendor/rider mobile sessions
}

function resolveVendorStoreId(PDO $pdo, array $userData, string $userId = ''): ?string {
    $storeId = trim((string)($userData['store_id'] ?? ''));
    if ($storeId !== '') {
        return $storeId;
    }
    $phone = normalizePhone($userData['phone'] ?? '');
    $rows = $pdo->query("SELECT id, data_json FROM btk_stores")->fetchAll();
    foreach ($rows as $r) {
        $s = json_decode($r['data_json'], true);
        if (!is_array($s)) {
            continue;
        }
        if ($userId !== '' && trim((string)($s['owner_user_id'] ?? $s['user_id'] ?? '')) === $userId) {
            return (string)$r['id'];
        }
        if ($phone !== '' && normalizePhone($s['phone'] ?? '') === $phone) {
            return (string)$r['id'];
        }
    }
    return null;
}

function generateJwtToken(array $user, ?int $ttlSeconds = null): string {
    $now = time();
    $role = (string)($user['role'] ?? 'customer');
    $effectiveTtl = $ttlSeconds ?? getDefaultJwtTtlForRole($role);
    $userId = (string)($user['id'] ?? $user['user_id'] ?? '');
    $status = (string)($user['status'] ?? ($role === 'vendor' || $role === 'rider' ? 'pending' : 'active'));
    $storeId = isset($user['store_id']) && trim((string)$user['store_id']) !== ''
        ? trim((string)$user['store_id'])
        : null;

    $header = ['alg' => 'HS256', 'typ' => 'JWT'];
    $payload = [
        'sub' => $userId,
        'user_id' => $userId,
        'phone' => (string)($user['phone'] ?? ''),
        'email' => (string)($user['email'] ?? ''),
        'username' => (string)($user['username'] ?? ''),
        'role' => $role,
        'store_id' => $role === 'vendor' ? $storeId : null,
        'status' => $status,
        'name' => (string)($user['full_name'] ?? $user['name'] ?? 'Marketplace User'),
        'iat' => $now,
        'exp' => $now + $effectiveTtl,
        'jti' => bin2hex(random_bytes(16)),
    ];

    $b64Header = base64UrlEncode(json_encode($header));
    $b64Payload = base64UrlEncode(json_encode($payload));
    $sigRaw = hash_hmac('sha256', "$b64Header.$b64Payload", getJwtSecret(), true);
    $signature = base64UrlEncode($sigRaw);

    return "$b64Header.$b64Payload.$signature";
}

function generateAdminToken(array $adminUser, int $ttlSeconds = 86400): string {
    $adminUser['status'] = $adminUser['status'] ?? 'active';
    return generateJwtToken($adminUser, $ttlSeconds);
}

function verifyAuthToken(?PDO $pdo = null): ?array {
    $authHeader = '';
    if (isset($_SERVER['HTTP_AUTHORIZATION'])) {
        $authHeader = $_SERVER['HTTP_AUTHORIZATION'];
    } elseif (isset($_SERVER['REDIRECT_HTTP_AUTHORIZATION'])) {
        $authHeader = $_SERVER['REDIRECT_HTTP_AUTHORIZATION'];
    } else {
        $headers = function_exists('getallheaders') ? getallheaders() : [];
        $authHeader = $headers['Authorization'] ?? $headers['authorization'] ?? '';
    }

    if (empty($authHeader) || !preg_match('/Bearer\s+(.*)$/i', $authHeader, $matches)) {
        return null;
    }

    $token = trim($matches[1]);
    $parts = explode('.', $token);
    if (count($parts) !== 3) {
        return null;
    }

    list($b64Header, $b64Payload, $providedSig) = $parts;
    $headerJson = base64UrlDecode($b64Header);
    $header = json_decode($headerJson, true);
    if (!is_array($header) || strtoupper((string)($header['alg'] ?? '')) !== 'HS256') {
        return null;
    }

    $expectedB64Sig = base64UrlEncode(hash_hmac('sha256', "$b64Header.$b64Payload", getJwtSecret(), true));
    $expectedHexSig = hash_hmac('sha256', "$b64Header.$b64Payload", getJwtSecret(), false);
    if (!hash_equals($expectedB64Sig, $providedSig) && !hash_equals($expectedHexSig, $providedSig)) {
        return null;
    }

    $payloadJson = base64UrlDecode($b64Payload);
    $payload = json_decode($payloadJson, true);
    if (!is_array($payload)) {
        return null;
    }

    if (!isset($payload['exp']) || (int)$payload['exp'] < time()) {
        return ['_expired' => true];
    }

    $userId = (string)($payload['user_id'] ?? $payload['sub'] ?? '');
    if ($userId === '') {
        return null;
    }
    $payload['sub'] = $userId;
    $payload['user_id'] = $userId;

    // Live database verification ensures deleted/revoked/suspended users or changed roles take effect immediately.
    if ($pdo !== null) {
        try {
            $stmt = $pdo->prepare("SELECT id, phone, full_name, role, status, data_json FROM btk_users WHERE id = :id LIMIT 1");
            $stmt->execute([':id' => $userId]);
            $userRow = $stmt->fetch();
            if (!$userRow) {
                return ['_revoked' => true];
            }

            $userData = json_decode($userRow['data_json'], true);
            if (!is_array($userData)) {
                $userData = [];
            }

            $dbRole = strtolower((string)($userRow['role'] ?? $userData['role'] ?? 'customer'));
            $dbStatus = strtolower((string)($userRow['status'] ?? $userData['status'] ?? 'active'));
            $isApprovedOrActive = in_array($dbStatus, ['active', 'approved'], true);
            $isActiveFlag = $isApprovedOrActive
                ? true
                : (isset($userData['is_active']) ? (bool)$userData['is_active'] : false);

            $payload['role'] = $dbRole;
            $payload['status'] = $dbStatus;
            $payload['phone'] = (string)($userRow['phone'] ?: ($userData['phone'] ?? $payload['phone'] ?? ''));
            $payload['name'] = (string)($userRow['full_name'] ?: ($userData['full_name'] ?? $payload['name'] ?? ''));

            if ($dbRole === 'vendor') {
                $userData['phone'] = $payload['phone'];
                $payload['store_id'] = resolveVendorStoreId($pdo, $userData, $userId);
            } else {
                $payload['store_id'] = null;
            }

            if ($dbStatus === 'suspended' || $dbStatus === 'rejected') {
                $payload['_disabled'] = true;
            } elseif ($dbStatus === 'pending') {
                $payload['_pending'] = true;
            } elseif (!$isApprovedOrActive || !$isActiveFlag) {
                $payload['_disabled'] = true;
            }
        } catch (Throwable $e) {
            return null;
        }
    }

    return $payload;
}

function verifyAdminToken(?PDO $pdo = null): ?array {
    return verifyAuthToken($pdo);
}

function isActiveAuthClaims(?array $claims): bool {
    return $claims !== null
        && empty($claims['_expired'])
        && empty($claims['_revoked'])
        && empty($claims['_disabled'])
        && empty($claims['_pending']);
}

function requireAuth(PDO $pdo, bool $requireActive = true, array $allowedRoles = []): array {
    $claims = verifyAuthToken($pdo);
    if ($claims === null) {
        sendJsonError(401, 'Authentication required: Missing or invalid bearer token', 'UNAUTHORIZED');
    }
    if (!empty($claims['_expired'])) {
        sendJsonError(401, 'Authentication expired: Please sign in again.', 'TOKEN_EXPIRED');
    }
    if (!empty($claims['_revoked'])) {
        sendJsonError(403, 'Access denied: Account not found or access revoked', 'FORBIDDEN');
    }
    if (!empty($claims['_disabled'])) {
        sendJsonError(403, 'Access denied: Account is suspended or disabled', 'ACCOUNT_DISABLED');
    }
    if ($requireActive && !empty($claims['_pending'])) {
        sendJsonError(403, 'Account approval pending: Administrator verification required before performing this action', 'ACCOUNT_PENDING');
    }

    $role = (string)($claims['role'] ?? '');
    if (!empty($allowedRoles) && !in_array($role, $allowedRoles, true)) {
        sendJsonError(403, 'Access denied: Insufficient role privileges for this resource', 'FORBIDDEN');
    }

    return $claims;
}

function requireAdminAuth(PDO $pdo): array {
    return requireAuth($pdo, true, ['super_admin', 'admin']);
}

function normalizeOrderStatus(string $status): string {
    $s = strtolower(trim($status));
    if ($s === 'ready') {
        $s = 'ready_for_pickup';
    }
    $valid = ['placed', 'accepted', 'preparing', 'ready_for_pickup', 'out_for_delivery', 'delivered', 'cancelled'];
    return in_array($s, $valid, true) ? $s : '';
}

function normalizePlatformSettingsPayload(array $raw, array $base): array {
    $merged = $base;
    $mapAliases = [
        'marketplace_name' => 'marketplaceName',
        'default_city' => 'defaultCity',
        'base_delivery_fee' => 'baseDeliveryFee',
        'per_km_delivery_fee' => 'perKmDeliveryFee',
        'free_delivery_threshold' => 'freeDeliveryThreshold',
        'platform_fee' => 'platformFee',
        'default_commission_rate' => 'platformCommissionPercent',
        'support_phone' => 'supportPhone',
        'urdu_enabled' => 'urduEnabled',
        'jazzcash_title' => 'jazzcashTitle',
        'jazzcash_number' => 'jazzcashNumber',
        'easypaisa_title' => 'easypaisaTitle',
        'easypaisa_number' => 'easypaisaNumber',
    ];
    foreach ($raw as $k => $v) {
        $canonical = $mapAliases[$k] ?? $k;
        $merged[$canonical] = $v;
    }

    $merged['baseDeliveryFee'] = max(0.0, (float)($merged['baseDeliveryFee'] ?? 50.0));
    $merged['perKmDeliveryFee'] = max(0.0, (float)($merged['perKmDeliveryFee'] ?? 15.0));
    $merged['freeDeliveryThreshold'] = max(0.0, (float)($merged['freeDeliveryThreshold'] ?? 1500.0));
    $merged['platformFee'] = max(0.0, (float)($merged['platformFee'] ?? 20.0));
    $comm = (float)($merged['platformCommissionPercent'] ?? 10.0);
    $merged['platformCommissionPercent'] = max(0.0, min(100.0, $comm));
    $merged['jazzcashTitle'] = trim((string)($merged['jazzcashTitle'] ?? 'Parsalpanda'));
    $merged['jazzcashNumber'] = trim((string)($merged['jazzcashNumber'] ?? '0300-0000000'));
    $merged['easypaisaTitle'] = trim((string)($merged['easypaisaTitle'] ?? 'Parsalpanda'));
    $merged['easypaisaNumber'] = trim((string)($merged['easypaisaNumber'] ?? '0345-0000000'));
    // Expose snake_case aliases alongside camelCase so every consumer stays in sync
    $merged['base_delivery_fee'] = $merged['baseDeliveryFee'];
    $merged['per_km_delivery_fee'] = $merged['perKmDeliveryFee'];
    $merged['free_delivery_threshold'] = $merged['freeDeliveryThreshold'];
    $merged['platform_fee'] = $merged['platformFee'];
    $merged['default_commission_rate'] = $merged['platformCommissionPercent'];
    $merged['jazzcash_title'] = $merged['jazzcashTitle'];
    $merged['jazzcash_number'] = $merged['jazzcashNumber'];
    $merged['easypaisa_title'] = $merged['easypaisaTitle'];
    $merged['easypaisa_number'] = $merged['easypaisaNumber'];
    return $merged;
}

function getPlatformSettings(PDO $pdo): array {
    $defaults = [
        'marketplaceName' => 'Parsalpanda',
        'defaultCity' => 'Batkhela',
        'currency' => 'PKR',
        'baseDeliveryFee' => 50.0,
        'perKmDeliveryFee' => 15.0,
        'freeDeliveryThreshold' => 1500.0,
        'platformFee' => 20.0,
        'platformCommissionPercent' => 10.0,
        'supportPhone' => '+92 932 410000',
        'urduEnabled' => true,
        'jazzcashTitle' => 'Parsalpanda',
        'jazzcashNumber' => '0300-0000000',
        'easypaisaTitle' => 'Parsalpanda',
        'easypaisaNumber' => '0345-0000000',
    ];
    $settingsRow = $pdo->query("SELECT data_json FROM btk_platform_settings WHERE id = 'global_settings' LIMIT 1")->fetch();
    if ($settingsRow) {
        $decoded = json_decode($settingsRow['data_json'], true);
        if (is_array($decoded)) {
            return normalizePlatformSettingsPayload($decoded, $defaults);
        }
    }
    return normalizePlatformSettingsPayload([], $defaults);
}

function haversineDistanceKm(float $lat1, float $lng1, float $lat2, float $lng2): float {
    $earthRadiusKm = 6371.0;
    $dLat = deg2rad($lat2 - $lat1);
    $dLng = deg2rad($lng2 - $lng1);
    $a = sin($dLat / 2) * sin($dLat / 2)
        + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) * sin($dLng / 2);
    $c = 2 * atan2(sqrt($a), sqrt(max(0.0, 1.0 - $a)));
    return round($earthRadiusKm * $c, 2);
}

function calculateDeliveryFee(float $subtotal, array $settings, ?float $distanceKm): float {
    $baseFee = (float)($settings['baseDeliveryFee'] ?? 50.0);
    $perKmFee = (float)($settings['perKmDeliveryFee'] ?? 15.0);
    $freeThreshold = (float)($settings['freeDeliveryThreshold'] ?? 1500.0);
    if ($freeThreshold > 0.0 && $subtotal >= $freeThreshold) {
        return 0.0;
    }
    $fee = $baseFee;
    if ($distanceKm !== null && $distanceKm > 2.0 && $perKmFee > 0.0) {
        $fee += ($distanceKm - 2.0) * $perKmFee;
    }
    return round($fee, 0);
}

function getPlatformCategories(PDO $pdo): array {
    $rows = $pdo->query("SELECT data_json FROM btk_categories ORDER BY display_order ASC, id ASC")->fetchAll();
    $list = [];
    foreach ($rows as $r) {
        $decoded = json_decode($r['data_json'], true);
        if (is_array($decoded)) {
            $list[] = $decoded;
        }
    }
    return $list;
}

function getPlatformPromotions(PDO $pdo): array {
    $rows = $pdo->query("SELECT data_json FROM btk_promotions ORDER BY updated_at DESC, id ASC")->fetchAll();
    $list = [];
    foreach ($rows as $r) {
        $decoded = json_decode($r['data_json'], true);
        if (is_array($decoded)) {
            $list[] = $decoded;
        }
    }
    return $list;
}

function readSmtpResponse($socket): array {
    $response = '';
    while (!feof($socket)) {
        $line = fgets($socket, 1024);
        if ($line === false) {
            break;
        }
        $response .= $line;
        if (strlen($line) >= 4 && $line[3] === ' ') {
            break;
        }
    }
    $code = (strlen($response) >= 3 && ctype_digit(substr($response, 0, 3)))
        ? (int)substr($response, 0, 3)
        : 0;
    return [$code, trim($response)];
}

function sendSmtpCommand($socket, string $command, array $expectedCodes, string $stepLabel): array {
    if (fwrite($socket, $command . "\r\n") === false) {
        return [false, "SMTP write failed at {$stepLabel}"];
    }
    list($code, $resp) = readSmtpResponse($socket);
    if (!in_array($code, $expectedCodes, true)) {
        $safeResp = preg_replace('/[\r\n]+/', ' ', substr($resp, 0, 200));
        return [false, "SMTP {$stepLabel} rejected (HTTP/code {$code}): {$safeResp}"];
    }
    return [true, $resp];
}

function sendSmtpEmail(string $toEmail, string $subject, string $plainBody): array {
    $smtpHost = trim((string)(getEnvValue('BATKHELA_SMTP_HOST', '') ?? ''));
    $smtpPort = (int)(getEnvValue('BATKHELA_SMTP_PORT', '465') ?? '465');
    $smtpUser = trim((string)(getEnvValue('BATKHELA_SMTP_USER', '') ?? ''));
    $smtpPass = (string)(getEnvValue('BATKHELA_SMTP_PASS', '') ?? '');
    $smtpFrom = trim((string)(getEnvValue('BATKHELA_SMTP_FROM', $smtpUser) ?? $smtpUser));

    if ($smtpHost === '' || $smtpPort <= 0 || $smtpUser === '' || $smtpPass === '' || $smtpFrom === '') {
        return [false, 'SMTP configuration is incomplete on server'];
    }

    // Prevent header injection
    $cleanTo = str_replace(["\r", "\n"], '', trim($toEmail));
    $cleanFrom = str_replace(["\r", "\n"], '', $smtpFrom);
    $cleanSubject = str_replace(["\r", "\n"], '', trim($subject));

    $rawHost = trim((string)($_SERVER['HTTP_HOST'] ?? 'batkhela.zeelman.online'));
    $ehloHost = preg_replace('/[^a-zA-Z0-9.\-]/', '', explode(':', $rawHost)[0]);
    if ($ehloHost === '') {
        $ehloHost = 'batkhela.zeelman.online';
    }

    $context = stream_context_create([
        'ssl' => [
            'verify_peer' => true,
            'verify_peer_name' => true,
            'allow_self_signed' => false,
            'peer_name' => $smtpHost,
        ],
    ]);

    $transport = ($smtpPort === 465) ? "ssl://{$smtpHost}:{$smtpPort}" : "tcp://{$smtpHost}:{$smtpPort}";
    $errno = 0;
    $errstr = '';
    $socket = @stream_socket_client($transport, $errno, $errstr, 15, STREAM_CLIENT_CONNECT, $context);
    if (!is_resource($socket)) {
        return [false, "SMTP connect failed ({$errno}): {$errstr}"];
    }

    stream_set_timeout($socket, 15);

    try {
        list($greetCode, $greetResp) = readSmtpResponse($socket);
        if ($greetCode !== 220) {
            return [false, "SMTP greeting failed (code {$greetCode}): " . substr($greetResp, 0, 180)];
        }

        list($ok, $err) = sendSmtpCommand($socket, "EHLO {$ehloHost}", [250], 'EHLO');
        if (!$ok) {
            return [false, $err];
        }

        if ($smtpPort === 587) {
            list($ok, $err) = sendSmtpCommand($socket, 'STARTTLS', [220], 'STARTTLS');
            if (!$ok) {
                return [false, $err];
            }
            $cryptoOk = @stream_socket_enable_crypto($socket, true, STREAM_CRYPTO_METHOD_TLS_CLIENT);
            if ($cryptoOk !== true) {
                return [false, 'SMTP STARTTLS handshake failed'];
            }
            list($ok, $err) = sendSmtpCommand($socket, "EHLO {$ehloHost}", [250], 'EHLO-TLS');
            if (!$ok) {
                return [false, $err];
            }
        }

        list($ok, $err) = sendSmtpCommand($socket, 'AUTH LOGIN', [334], 'AUTH LOGIN');
        if (!$ok) {
            return [false, $err];
        }
        list($ok, $err) = sendSmtpCommand($socket, base64_encode($smtpUser), [334], 'AUTH USER');
        if (!$ok) {
            return [false, $err];
        }
        // Never include password in any error message
        if (fwrite($socket, base64_encode($smtpPass) . "\r\n") === false) {
            return [false, 'SMTP write failed during AUTH PASS'];
        }
        list($authCode, $authResp) = readSmtpResponse($socket);
        if ($authCode !== 235) {
            $safeAuth = preg_replace('/[\r\n]+/', ' ', substr($authResp, 0, 160));
            return [false, "SMTP authentication failed (code {$authCode}): {$safeAuth}"];
        }

        list($ok, $err) = sendSmtpCommand($socket, "MAIL FROM:<{$cleanFrom}>", [250], 'MAIL FROM');
        if (!$ok) {
            return [false, $err];
        }
        list($ok, $err) = sendSmtpCommand($socket, "RCPT TO:<{$cleanTo}>", [250, 251], 'RCPT TO');
        if (!$ok) {
            return [false, $err];
        }
        list($ok, $err) = sendSmtpCommand($socket, 'DATA', [354], 'DATA');
        if (!$ok) {
            return [false, $err];
        }

        $encodedSubject = '=?UTF-8?B?' . base64_encode($cleanSubject) . '?=';
        $messageId = '<' . bin2hex(random_bytes(12)) . '@' . $ehloHost . '>';
        $dateHeader = gmdate('D, d M Y H:i:s +0000');
        $normalizedBody = str_replace(["\r\n", "\r"], "\n", $plainBody);
        $normalizedBody = str_replace("\n", "\r\n", $normalizedBody);
        // RFC 5321 dot-stuffing
        $stuffedBody = preg_replace('/^\./m', '..', $normalizedBody);

        $rawMessage = "From: Parsalpanda <{$cleanFrom}>\r\n"
            . "To: <{$cleanTo}>\r\n"
            . "Subject: {$encodedSubject}\r\n"
            . "Date: {$dateHeader}\r\n"
            . "Message-ID: {$messageId}\r\n"
            . "MIME-Version: 1.0\r\n"
            . "Content-Type: text/plain; charset=UTF-8\r\n"
            . "Content-Transfer-Encoding: 8bit\r\n"
            . "\r\n"
            . $stuffedBody
            . "\r\n.";

        list($ok, $err) = sendSmtpCommand($socket, $rawMessage, [250], 'DATA-END');
        if (!$ok) {
            return [false, $err];
        }

        @fwrite($socket, "QUIT\r\n");
        return [true, 'OK'];
    } finally {
        if (is_resource($socket)) {
            @fclose($socket);
        }
    }
}

function buildPublicUploadUrl(string $folder, string $fileName): string {
    $host = trim((string)($_SERVER['HTTP_HOST'] ?? 'batkhela.zeelman.online'));
    if ($host === '' || strpos($host, '..') !== false) {
        $host = 'batkhela.zeelman.online';
    }
    $scriptName = str_replace('\\', '/', (string)($_SERVER['SCRIPT_NAME'] ?? '/api/index.php'));
    $baseDir = rtrim(dirname($scriptName), '/');
    if ($baseDir === '' || $baseDir === '.') {
        $baseDir = '/api';
    }
    $isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || strtolower((string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https'
        || !isLocalEnvironment();
    $scheme = $isHttps ? 'https' : 'http';
    return "{$scheme}://{$host}{$baseDir}/uploads/{$folder}/{$fileName}";
}

try {
    // ----------------------------------------------------
    // ACTION: STATE (Role-Filtered Sync Payload + Strict Haversine Nearby Filtering)
    // ----------------------------------------------------
    if ($action === 'state' || $action === 'nearby_stores') {
        $claims = verifyAuthToken($pdo);
        $isActiveSession = isActiveAuthClaims($claims);
        $callerRole = $isActiveSession ? (string)($claims['role'] ?? '') : '';
        $callerId = $isActiveSession ? (string)($claims['user_id'] ?? '') : '';
        $callerStoreId = $isActiveSession ? (string)($claims['store_id'] ?? '') : '';
        $isAdmin = $isActiveSession && in_array($callerRole, ['super_admin', 'admin'], true);

        $customerLat = parseValidCoord($_GET['customer_lat'] ?? $body['customer_lat'] ?? null, -90.0, 90.0);
        $customerLng = parseValidCoord($_GET['customer_lng'] ?? $body['customer_lng'] ?? null, -180.0, 180.0);
        $hasCustomerCoords = ($customerLat !== null && $customerLng !== null);
        $applyStrictNearbyFilter = $hasCustomerCoords && !$isAdmin && $callerRole !== 'vendor' && $callerRole !== 'rider';

        $storesRows = $pdo->query("SELECT id, sort_order, lat, lng, address, delivery_radius_km, data_json FROM btk_stores ORDER BY sort_order ASC, id ASC")->fetchAll();
        $settings = getPlatformSettings($pdo);

        $stores = [];
        $visibleStoreIds = [];
        $storeNameById = [];
        $storeMetaById = [];
        $activeStoresCount = 0;
        foreach ($storesRows as $r) {
            $decoded = json_decode($r['data_json'], true);
            if (!is_array($decoded)) {
                continue;
            }
            $sid = trim((string)($decoded['id'] ?? $r['id'] ?? ''));
            if ($sid !== '') {
                $decoded['id'] = $sid;
                if (!empty($decoded['name'])) {
                    $storeNameById[$sid] = (string)$decoded['name'];
                }
            }

            // Hydrate authoritative GPS / radius / address columns with JSON fallback
            $colLat = parseValidCoord($r['lat'] ?? null, -90.0, 90.0);
            $colLng = parseValidCoord($r['lng'] ?? null, -180.0, 180.0);
            $jsonLat = parseValidCoord($decoded['lat'] ?? $decoded['latitude'] ?? null, -90.0, 90.0);
            $jsonLng = parseValidCoord($decoded['lng'] ?? $decoded['longitude'] ?? null, -180.0, 180.0);
            $effectiveLat = $colLat ?? $jsonLat;
            $effectiveLng = $colLng ?? $jsonLng;
            $effectiveRadius = parseValidRadiusKm(
                ($r['delivery_radius_km'] !== null && (float)$r['delivery_radius_km'] > 0)
                    ? $r['delivery_radius_km']
                    : ($decoded['delivery_radius_km'] ?? 5.0),
                5.0
            );
            $effectiveAddress = trim((string)($r['address'] ?? ''));
            if ($effectiveAddress === '') {
                $effectiveAddress = trim((string)($decoded['address'] ?? ''));
            }
            $decoded['lat'] = $effectiveLat;
            $decoded['lng'] = $effectiveLng;
            $decoded['delivery_radius_km'] = $effectiveRadius;
            if ($effectiveAddress !== '') {
                $decoded['address'] = $effectiveAddress;
            }
            if ($sid !== '') {
                $storeMetaById[$sid] = [
                    'name' => trim((string)($decoded['name'] ?? '')),
                    'address' => $effectiveAddress,
                    'lat' => $effectiveLat,
                    'lng' => $effectiveLng,
                    'phone' => trim((string)($decoded['phone'] ?? '')),
                ];
            }

            $sStatus = strtolower((string)($decoded['status'] ?? 'approved'));
            $sIsActive = !isset($decoded['is_active']) || (bool)$decoded['is_active'];
            $isPublicStore = $sIsActive && in_array($sStatus, ['approved', 'active', ''], true);
            $isOwnStore = ($callerRole === 'vendor' && $callerStoreId !== '' && $sid === $callerStoreId);

            if ($isPublicStore) {
                $activeStoresCount++;
            }

            if ($applyStrictNearbyFilter) {
                if (!$isPublicStore) {
                    continue;
                }
                if ($effectiveLat === null || $effectiveLng === null) {
                    continue;
                }
                $distKm = round(haversineDistanceKm($customerLat, $customerLng, $effectiveLat, $effectiveLng), 1);
                if ($distKm > $effectiveRadius) {
                    continue;
                }
                $decoded['distance_km'] = $distKm;
                $stores[] = $decoded;
                if ($sid !== '') {
                    $visibleStoreIds[$sid] = true;
                }
            } elseif ($isAdmin || $isPublicStore || $isOwnStore) {
                if ($hasCustomerCoords && $effectiveLat !== null && $effectiveLng !== null) {
                    $decoded['distance_km'] = round(haversineDistanceKm($customerLat, $customerLng, $effectiveLat, $effectiveLng), 1);
                }
                $stores[] = $decoded;
                if ($sid !== '') {
                    $visibleStoreIds[$sid] = true;
                }
            }
        }

        if ($applyStrictNearbyFilter && count($stores) > 1) {
            usort($stores, static function (array $a, array $b): int {
                $da = isset($a['distance_km']) ? (float)$a['distance_km'] : 999999.0;
                $db = isset($b['distance_km']) ? (float)$b['distance_km'] : 999999.0;
                return $da <=> $db;
            });
        }

        // Skip downloading full product catalogs for Admin governance polling
        $products = [];
        if (!$isAdmin) {
            $productsRows = $pdo->query("SELECT vendor_id, data_json FROM btk_products ORDER BY updated_at DESC, id ASC")->fetchAll();
            foreach ($productsRows as $r) {
                $decoded = json_decode($r['data_json'], true);
                if (!is_array($decoded)) {
                    continue;
                }
                $pVendorId = trim((string)($decoded['vendor_id'] ?? $decoded['store_id'] ?? $r['vendor_id'] ?? ''));
                if ($pVendorId !== '' && isset($visibleStoreIds[$pVendorId])) {
                    $decoded['vendor_id'] = $pVendorId;
                    $decoded['store_id'] = $pVendorId;
                    $products[] = $decoded;
                }
            }
        }

        $orders = [];
        $riderTelemetry = null;
        $totalOrdersCount = 0;

        if ($isAdmin) {
            // Super Admin receives lightweight aggregate counts only (never thousands of order rows)
            $totalOrdersCount = (int)$pdo->query("SELECT COUNT(*) FROM btk_orders")->fetchColumn();
        } elseif ($isActiveSession) {
            $ordersRows = $pdo->query("SELECT data_json FROM btk_orders ORDER BY created_at DESC, id DESC")->fetchAll();
            $telemetryRows = $pdo->query("SELECT id, rider_lat, rider_lng, rider_heading, location_name, updated_at FROM btk_rider_telemetry ORDER BY updated_at DESC")->fetchAll();

            $telemetryById = [];
            foreach ($telemetryRows as $tRow) {
                $tLat = parseValidCoord($tRow['rider_lat'] ?? null, -90.0, 90.0);
                $tLng = parseValidCoord($tRow['rider_lng'] ?? null, -180.0, 180.0);
                if ($tLat === null || $tLng === null) {
                    continue;
                }
                $telemetryById[(string)$tRow['id']] = [
                    'id' => (string)$tRow['id'],
                    'rider_lat' => $tLat,
                    'rider_lng' => $tLng,
                    'rider_heading' => (float)($tRow['rider_heading'] ?? 0.0),
                    'location_name' => trim((string)($tRow['location_name'] ?? '')),
                    'updated_at' => (string)($tRow['updated_at'] ?? ''),
                ];
            }

            // Lookup non-sensitive contact details (name & phone) for assigned riders/vendors
            $userContactById = [];
            $contactRows = $pdo->query("SELECT id, full_name, phone FROM btk_users WHERE role IN ('rider', 'vendor')")->fetchAll();
            foreach ($contactRows as $cRow) {
                $userContactById[(string)$cRow['id']] = [
                    'name' => trim((string)($cRow['full_name'] ?? '')),
                    'phone' => trim((string)($cRow['phone'] ?? '')),
                ];
            }

            if ($callerRole === 'rider' && $callerId !== '' && isset($telemetryById[$callerId])) {
                $riderTelemetry = $telemetryById[$callerId];
            } elseif ($callerRole === 'vendor' && $callerStoreId !== '' && isset($telemetryById[$callerStoreId])) {
                $riderTelemetry = $telemetryById[$callerStoreId];
            }

            foreach ($ordersRows as $r) {
                $decoded = json_decode($r['data_json'], true);
                if (!is_array($decoded)) {
                    continue;
                }

                $ordId = (string)($decoded['id'] ?? '');
                $ordStatus = normalizeOrderStatus((string)($decoded['status'] ?? 'placed'));
                if ($ordStatus !== '') {
                    $decoded['status'] = $ordStatus;
                }
                $ordCustomerId = (string)($decoded['customer_id'] ?? '');
                $ordVendorId = (string)($decoded['vendor_id'] ?? '');
                $ordRiderId = trim((string)($decoded['assigned_rider_id'] ?? $decoded['rider_id'] ?? ''));
                if ($ordRiderId !== '') {
                    $decoded['assigned_rider_id'] = $ordRiderId;
                    $decoded['rider_id'] = $ordRiderId;
                }
                $ordRiderName = trim((string)($decoded['assigned_rider_name'] ?? $decoded['rider_name'] ?? ''));
                if ($ordRiderName !== '') {
                    $decoded['assigned_rider_name'] = $ordRiderName;
                    $decoded['rider_name'] = $ordRiderName;
                }

                $include = false;
                if ($callerRole === 'customer' && $callerId !== '' && $ordCustomerId === $callerId) {
                    $include = true;
                } elseif ($callerRole === 'vendor' && $callerStoreId !== '' && $ordVendorId === $callerStoreId) {
                    $include = true;
                } elseif ($callerRole === 'rider' && $callerId !== '') {
                    if ($ordRiderId === $callerId) {
                        $include = true;
                    } elseif ($ordStatus === 'ready_for_pickup' && ($ordRiderId === '' || $ordRiderId === 'broadcast')) {
                        $include = true;
                    }
                }

                if (!$include) {
                    continue;
                }

                // Hydrate store metadata (name, address, lat, lng) from btk_stores
                $sMeta = $storeMetaById[$ordVendorId] ?? null;
                if ($sMeta !== null) {
                    if ($sMeta['name'] !== '') {
                        $decoded['store_name'] = $sMeta['name'];
                    }
                    if ($sMeta['address'] !== '') {
                        $decoded['store_address'] = $sMeta['address'];
                    }
                    if ($sMeta['lat'] !== null && $sMeta['lng'] !== null) {
                        $decoded['store_lat'] = $sMeta['lat'];
                        $decoded['store_lng'] = $sMeta['lng'];
                    }
                }

                // Mirror customer_lat/customer_lng alongside delivery_lat/delivery_lng
                $dLat = parseValidCoord($decoded['delivery_lat'] ?? $decoded['customer_lat'] ?? null, -90.0, 90.0);
                $dLng = parseValidCoord($decoded['delivery_lng'] ?? $decoded['customer_lng'] ?? null, -180.0, 180.0);
                $decoded['delivery_lat'] = $dLat;
                $decoded['delivery_lng'] = $dLng;
                $decoded['customer_lat'] = $dLat;
                $decoded['customer_lng'] = $dLng;

                // Hydrate assigned rider contact (name, phone) & REAL live telemetry (never fake static coordinates)
                $assignType = strtolower(trim((string)($decoded['delivery_assignment_type'] ?? '')));
                if ($ordRiderId !== '' && $ordRiderId !== 'broadcast') {
                    $rContact = $userContactById[$ordRiderId] ?? null;
                    if ($rContact !== null) {
                        if ($ordRiderName === '' && $rContact['name'] !== '') {
                            $decoded['assigned_rider_name'] = $rContact['name'];
                            $decoded['rider_name'] = $rContact['name'];
                        }
                        if ($rContact['phone'] !== '') {
                            $decoded['rider_phone'] = $rContact['phone'];
                        }
                    } elseif ($assignType === 'vendor_self' && $sMeta !== null && $sMeta['phone'] !== '') {
                        $decoded['rider_phone'] = $sMeta['phone'];
                    }

                    $orderTelemetryKey = 'order:' . $ordId;
                    $liveTel = $telemetryById[$orderTelemetryKey] ?? ($telemetryById[$ordRiderId] ?? null);
                    if ($liveTel !== null) {
                        $decoded['rider_lat'] = $liveTel['rider_lat'];
                        $decoded['rider_lng'] = $liveTel['rider_lng'];
                        $decoded['rider_heading'] = $liveTel['rider_heading'];
                        $decoded['rider_location_name'] = $liveTel['location_name'] !== '' ? $liveTel['location_name'] : null;
                        $decoded['rider_updated_at'] = $liveTel['updated_at'] !== '' ? $liveTel['updated_at'] : null;

                        if ($riderTelemetry === null && in_array($ordStatus, ['ready_for_pickup', 'out_for_delivery'], true)) {
                            $riderTelemetry = [
                                'id' => $ordRiderId,
                                'order_id' => $ordId,
                                'rider_lat' => $liveTel['rider_lat'],
                                'rider_lng' => $liveTel['rider_lng'],
                                'rider_heading' => $liveTel['rider_heading'],
                                'location_name' => $liveTel['location_name'],
                                'updated_at' => $liveTel['updated_at'],
                            ];
                        }
                    } else {
                        // Rider has not sent live telemetry yet — return null explicitly (no fake fallback coords)
                        $decoded['rider_lat'] = null;
                        $decoded['rider_lng'] = null;
                        $decoded['rider_heading'] = null;
                        $decoded['rider_location_name'] = null;
                        $decoded['rider_updated_at'] = null;
                    }
                } else {
                    $decoded['rider_lat'] = null;
                    $decoded['rider_lng'] = null;
                    $decoded['rider_location_name'] = null;
                    $decoded['rider_updated_at'] = null;
                }

                if (isset($decoded['customer_phone']) && $callerRole !== 'customer') {
                    $isActiveOrder = !in_array($ordStatus, ['delivered', 'cancelled'], true);
                    $canViewDirectPhone = $isAdmin
                        || ($isActiveOrder && $callerRole === 'vendor' && $callerStoreId !== '' && $ordVendorId === $callerStoreId)
                        || ($isActiveOrder && $callerRole === 'rider' && $callerId !== '' && $ordRiderId === $callerId);
                    if (!$canViewDirectPhone) {
                        $cPhone = (string)$decoded['customer_phone'];
                        $decoded['customer_phone'] = strlen($cPhone) > 7
                            ? substr($cPhone, 0, 4) . '****' . substr($cPhone, -2)
                            : '****';
                    }
                }
                $orders[] = $decoded;
            }
            $totalOrdersCount = count($orders);
        }

        // Restrict partner governance records to authenticated Super Admins; never return raw customer directories
        $users = [];
        $totalUsersCount = 0;
        $totalCustomersCount = 0;
        $pendingVendors = 0;
        $activeVendors = 0;
        $pendingRiders = 0;
        $activeRiders = 0;
        if ($isAdmin) {
            $aggRows = $pdo->query("SELECT role, status, COUNT(*) AS cnt FROM btk_users GROUP BY role, status")->fetchAll();
            foreach ($aggRows as $agg) {
                $rRole = strtolower((string)($agg['role'] ?? ''));
                $rStatus = strtolower((string)($agg['status'] ?? ''));
                $cnt = (int)($agg['cnt'] ?? 0);
                $totalUsersCount += $cnt;
                if ($rRole === 'customer') {
                    $totalCustomersCount += $cnt;
                } elseif ($rRole === 'vendor') {
                    if ($rStatus === 'pending') {
                        $pendingVendors += $cnt;
                    } elseif ($rStatus === 'approved' || $rStatus === 'active') {
                        $activeVendors += $cnt;
                    }
                } elseif ($rRole === 'rider') {
                    if ($rStatus === 'pending') {
                        $pendingRiders += $cnt;
                    } elseif ($rStatus === 'approved' || $rStatus === 'active') {
                        $activeRiders += $cnt;
                    }
                }
            }
        }

        // Build live rider telemetry + active delivery busy-set for Vendor Rider Hub & Admin Governance
        $allTelemetryById = [];
        $busyRiderIds = [];
        if ($isAdmin || $callerRole === 'vendor') {
            $tRowsAll = $pdo->query("SELECT id, rider_lat, rider_lng, rider_heading, location_name, updated_at FROM btk_rider_telemetry")->fetchAll();
            foreach ($tRowsAll as $tr) {
                $allTelemetryById[(string)$tr['id']] = [
                    'lat' => (float)$tr['rider_lat'],
                    'lng' => (float)$tr['rider_lng'],
                    'location_name' => trim((string)($tr['location_name'] ?? '')),
                    'last_seen_at' => (string)($tr['updated_at'] ?? ''),
                ];
            }
            $activeOrdRows = $pdo->query("
                SELECT status, data_json
                FROM btk_orders
                WHERE status IN ('ready_for_pickup', 'out_for_delivery', 'assigned', 'picked_up', 'on_the_way')
            ")->fetchAll();
            foreach ($activeOrdRows as $ao) {
                $aod = json_decode($ao['data_json'], true);
                if (!is_array($aod)) {
                    continue;
                }
                $aRiderId = trim((string)($aod['assigned_rider_id'] ?? $aod['rider_id'] ?? ''));
                $aAssignType = strtolower(trim((string)($aod['delivery_assignment_type'] ?? '')));
                if ($aRiderId !== '' && $aRiderId !== 'broadcast' && $aAssignType !== 'vendor_self') {
                    $busyRiderIds[$aRiderId] = true;
                }
            }
        }

        // Load only partner accounts (vendors & riders) needed for Super Admin governance workflows
        if ($isAdmin) {
            $partnerRows = $pdo->query("SELECT id, phone, username, full_name, role, status, assigned_store_id, is_online, data_json FROM btk_users WHERE role IN ('vendor', 'rider') ORDER BY created_at DESC")->fetchAll();
            foreach ($partnerRows as $r) {
                $decoded = json_decode($r['data_json'], true);
                if (!is_array($decoded)) {
                    continue;
                }
                unset($decoded['password_hash']);
                $uid = (string)$r['id'];
                $decoded['id'] = $uid;
                if (!empty($r['username'])) {
                    $decoded['username'] = (string)$r['username'];
                }
                if (strtolower((string)$r['role']) === 'rider') {
                    $assignedSid = trim((string)($r['assigned_store_id'] ?? $decoded['assigned_store_id'] ?? 'ALL'));
                    if ($assignedSid === '') {
                        $assignedSid = 'ALL';
                    }
                    $assignedSName = ($assignedSid === 'ALL')
                        ? 'All Vendors'
                        : ($storeNameById[$assignedSid] ?? trim((string)($decoded['assigned_store_name'] ?? 'Assigned Store')));
                    $isOnline = isset($r['is_online']) ? ((int)$r['is_online'] !== 0) : ((bool)($decoded['is_online'] ?? true));
                    $avail = !$isOnline
                        ? 'offline'
                        : (isset($busyRiderIds[$uid]) ? 'out_for_delivery' : 'free');
                    $decoded['assigned_store_id'] = $assignedSid;
                    $decoded['assigned_store_name'] = $assignedSName;
                    $decoded['is_online'] = $isOnline;
                    $decoded['availability_status'] = $avail;
                    if (isset($allTelemetryById[$uid])) {
                        $decoded['lat'] = $allTelemetryById[$uid]['lat'];
                        $decoded['lng'] = $allTelemetryById[$uid]['lng'];
                        $decoded['location_name'] = $allTelemetryById[$uid]['location_name'];
                        $decoded['last_seen_at'] = $allTelemetryById[$uid]['last_seen_at'];
                    }
                }
                $users[] = $decoded;
            }
        }

        // Return active approved riders list for Vendors & Super Admins with live availability & telemetry
        $riders = [];
        if ($isAdmin || $callerRole === 'vendor') {
            $riderRows = $pdo->query("SELECT id, phone, username, full_name, status, assigned_store_id, is_online, data_json FROM btk_users WHERE role = 'rider' AND status IN ('approved', 'active') ORDER BY created_at DESC")->fetchAll();
            foreach ($riderRows as $rr) {
                $rData = json_decode($rr['data_json'], true);
                if (!is_array($rData)) {
                    $rData = [];
                }
                $rid = (string)$rr['id'];
                $rName = trim((string)($rr['full_name'] ?: ($rData['full_name'] ?? 'Parsalpanda Rider')));
                $rPhone = (string)($rr['phone'] ?: ($rData['phone'] ?? ''));
                $assignedSid = trim((string)($rr['assigned_store_id'] ?? $rData['assigned_store_id'] ?? 'ALL'));
                if ($assignedSid === '') {
                    $assignedSid = 'ALL';
                }
                $assignedSName = ($assignedSid === 'ALL')
                    ? 'All Vendors'
                    : ($storeNameById[$assignedSid] ?? trim((string)($rData['assigned_store_name'] ?? 'Assigned Store')));
                $isOnline = isset($rr['is_online']) ? ((int)$rr['is_online'] !== 0) : ((bool)($rData['is_online'] ?? true));
                $availability = !$isOnline
                    ? 'offline'
                    : (isset($busyRiderIds[$rid]) ? 'out_for_delivery' : 'free');
                $tel = $allTelemetryById[$rid] ?? null;
                $locName = ($tel !== null && $tel['location_name'] !== '')
                    ? $tel['location_name']
                    : trim((string)($rData['preferred_zone'] ?? 'Batkhela'));
                $riders[] = [
                    'id' => $rid,
                    'full_name' => $rName,
                    'name' => $rName,
                    'username' => (string)($rr['username'] ?? $rData['username'] ?? ''),
                    'phone' => $rPhone,
                    'vehicle_type' => (string)($rData['vehicle_type'] ?? 'Motorcycle'),
                    'vehicle_model' => (string)($rData['vehicle_model'] ?? ''),
                    'vehicle_number' => (string)($rData['vehicle_number'] ?? $rData['plate_number'] ?? ''),
                    'plate_number' => (string)($rData['plate_number'] ?? $rData['vehicle_number'] ?? ''),
                    'preferred_zone' => (string)($rData['preferred_zone'] ?? 'Batkhela'),
                    'status' => strtolower((string)($rr['status'] ?: 'approved')),
                    'is_active' => true,
                    'assigned_store_id' => $assignedSid,
                    'assigned_store_name' => $assignedSName,
                    'availability_status' => $availability,
                    'is_online' => $isOnline,
                    'lat' => $tel !== null ? $tel['lat'] : null,
                    'lng' => $tel !== null ? $tel['lng'] : null,
                    'location_name' => $locName,
                    'area' => $locName,
                    'last_seen_at' => $tel !== null ? $tel['last_seen_at'] : null,
                ];
            }
        }

        $categories = getPlatformCategories($pdo);
        $promotions = getPlatformPromotions($pdo);
        $activeCategoriesCount = count(array_filter($categories, static fn($c) => (bool)($c['is_enabled'] ?? $c['isEnabled'] ?? true)));
        $activePromotionsCount = count(array_filter($promotions, static fn($p) => (bool)($p['is_active'] ?? $p['isActive'] ?? true)));

        echo json_encode([
            'ok' => true,
            'seeded' => count($storesRows) > 0,
            'nearby_filtered' => $applyStrictNearbyFilter,
            'customer_location' => $hasCustomerCoords ? ['lat' => $customerLat, 'lng' => $customerLng] : null,
            'stores' => $stores,
            'products' => $products,
            'orders' => $orders,
            'users' => $users,
            'riders' => $riders,
            'categories' => $categories,
            'promotions' => $promotions,
            'settings' => $settings,
            'stats' => [
                'total_orders' => $totalOrdersCount,
                'total_users' => $totalUsersCount,
                'total_customers' => $totalCustomersCount,
                'total_stores' => count($stores),
                'active_stores' => $activeStoresCount,
                'pending_vendors' => $pendingVendors,
                'active_vendors' => $activeVendors,
                'pending_riders' => $pendingRiders,
                'active_riders' => $activeRiders,
                'active_categories' => $activeCategoriesCount,
                'active_promotions' => $activePromotionsCount,
            ],
            'rider_telemetry' => $riderTelemetry,
            'server_time' => gmdate('c'),
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ME (Fetch current authenticated user + live approval status + refreshed sliding JWT)
    // ----------------------------------------------------
    if ($action === 'me') {
        $claims = requireAuth($pdo, false);
        $stmtMe = $pdo->prepare("SELECT id, phone, username, full_name, role, status, data_json, created_at, updated_at FROM btk_users WHERE id = :id LIMIT 1");
        $stmtMe->execute([':id' => (string)$claims['user_id']]);
        $row = $stmtMe->fetch();
        if (!$row) {
            sendJsonError(404, 'User account not found', 'NOT_FOUND');
        }
        $userData = json_decode($row['data_json'], true);
        if (!is_array($userData)) {
            $userData = [];
        }
        unset($userData['password_hash']);

        $userId = (string)$row['id'];
        $userRole = strtolower((string)($row['role'] ?: ($claims['role'] ?? 'customer')));
        $userStatus = strtolower((string)($row['status'] ?: ($claims['status'] ?? 'active')));

        $userData['id'] = $userId;
        $userData['phone'] = (string)($row['phone'] ?: ($userData['phone'] ?? ''));
        if (!empty($row['username'])) {
            $userData['username'] = (string)$row['username'];
        }
        $userData['full_name'] = (string)($row['full_name'] ?: ($userData['full_name'] ?? 'Marketplace User'));
        $userData['role'] = $userRole;
        $userData['status'] = $userStatus;

        if ($userRole === 'vendor') {
            $resolvedStoreId = resolveVendorStoreId($pdo, $userData, $userId);
            if ($resolvedStoreId !== null && $resolvedStoreId !== '') {
                $userData['store_id'] = $resolvedStoreId;
                $stmtStore = $pdo->prepare("SELECT data_json FROM btk_stores WHERE id = :sid LIMIT 1");
                $stmtStore->execute([':sid' => $resolvedStoreId]);
                $sRow = $stmtStore->fetch();
                if ($sRow) {
                    $sData = json_decode($sRow['data_json'], true);
                    if (is_array($sData)) {
                        if (!empty($sData['name'])) {
                            $userData['store_name'] = (string)$sData['name'];
                        }
                        $storeStatus = strtolower((string)($sData['status'] ?? ''));
                        // Reconcile legacy split-brain where store was approved before atomic sync
                        if ($userStatus === 'pending' && in_array($storeStatus, ['approved', 'active'], true)) {
                            $userStatus = 'approved';
                            $userData['status'] = 'approved';
                            $userData['is_active'] = true;
                            $rawForUpdate = json_decode($row['data_json'], true);
                            if (!is_array($rawForUpdate)) {
                                $rawForUpdate = [];
                            }
                            $rawForUpdate['status'] = 'approved';
                            $rawForUpdate['is_active'] = true;
                            $rawForUpdate['store_id'] = $resolvedStoreId;
                            $rawForUpdate['updated_at'] = gmdate('c');
                            $stmtSyncU = $pdo->prepare("UPDATE btk_users SET status = 'approved', data_json = :dj WHERE id = :id");
                            $stmtSyncU->execute([
                                ':dj' => json_encode($rawForUpdate, JSON_UNESCAPED_UNICODE),
                                ':id' => $userId,
                            ]);
                        }
                    }
                }
            }
        }

        $userData['is_active'] = in_array($userStatus, ['active', 'approved'], true);
        $ttl = getDefaultJwtTtlForRole($userRole);
        $freshToken = generateJwtToken($userData, $ttl);
        echo json_encode([
            'ok' => true,
            'token' => $freshToken,
            'expires_in' => $ttl,
            'user' => $userData,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: SEND OTP (Email OTP & WhatsApp Click-to-Verify; hashed in MySQL)
    // ----------------------------------------------------
    if ($action === 'send_otp') {
        $rawPhone = $body['phone'] ?? $_GET['phone'] ?? '';
        $phone = normalizePhone($rawPhone);
        if ($phone === '' || strlen($phone) < 9) {
            sendJsonError(400, 'Please provide a valid phone number', 'INVALID_PHONE');
        }

        $channel = strtolower(trim((string)($body['channel'] ?? $_GET['channel'] ?? 'whatsapp')));
        if (!in_array($channel, ['whatsapp', 'email'], true)) {
            sendJsonError(400, 'Invalid verification channel. Use whatsapp or email.', 'INVALID_CHANNEL');
        }

        $email = trim((string)($body['email'] ?? $_GET['email'] ?? ''));
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            sendJsonError(400, 'Please provide a valid email address', 'INVALID_EMAIL');
        }
        if ($channel === 'email' && $email === '') {
            sendJsonError(400, 'Email address is required when using Email OTP', 'MISSING_EMAIL');
        }

        $requestedFullName = trim((string)($body['full_name'] ?? $body['name'] ?? $_GET['full_name'] ?? ''));
        if (isPlaceholderFullName($requestedFullName)) {
            $requestedFullName = '';
        }

        $otp = (string)random_int(100000, 999999);
        $otpHash = hash('sha256', $otp . '|' . $phone);
        $expiresAt = date('Y-m-d H:i:s', time() + 600); // 10 minutes expiry

        // Invalidate previous unverified OTPs for this phone
        $stmtDel = $pdo->prepare("DELETE FROM btk_otps WHERE phone = :phone AND is_verified = 0");
        $stmtDel->execute([':phone' => $phone]);

        // Insert fresh hashed OTP record
        $stmtIns = $pdo->prepare("
            INSERT INTO btk_otps (phone, otp_code, channel, email, full_name, is_verified, expires_at)
            VALUES (:phone, :otp_hash, :channel, :email, :full_name, 0, :expires_at)
        ");
        $stmtIns->execute([
            ':phone' => $phone,
            ':otp_hash' => $otpHash,
            ':channel' => $channel,
            ':email' => $email !== '' ? $email : null,
            ':full_name' => $requestedFullName !== '' ? $requestedFullName : null,
            ':expires_at' => $expiresAt,
        ]);

        $otpResponse = [
            'ok' => true,
            'message' => $channel === 'email'
                ? 'Verification code sent to your email address'
                : 'Verification code generated for WhatsApp verification',
            'phone' => $phone,
            'channel' => $channel,
            'email' => $email !== '' ? $email : null,
            'full_name' => $requestedFullName !== '' ? $requestedFullName : null,
            'expires_in_seconds' => 600,
            'timestamp' => gmdate('c'),
        ];

        if ($channel === 'email') {
            $subject = 'Parsalpanda - Verification Code';
            $mailBody = "Assalam-o-Alaikum,\n\n"
                . "Your Parsalpanda 6-digit verification code is: {$otp}\n"
                . "This code will expire in 10 minutes.\n\n"
                . "Phone: {$phone}\n"
                . "If you did not request this code, please ignore this email.\n\n"
                . "— Parsalpanda";

            $smtpHostConfigured = trim((string)(getEnvValue('BATKHELA_SMTP_HOST', '') ?? ''));
            if (!isDevEnvironment() || $smtpHostConfigured !== '') {
                list($mailSent, $smtpErr) = sendSmtpEmail($email, $subject, $mailBody);
                if (!$mailSent) {
                    // Remove undelivered OTP row so stale unverified codes do not linger
                    try {
                        $stmtRollback = $pdo->prepare("DELETE FROM btk_otps WHERE phone = :phone AND otp_code = :otp_hash AND is_verified = 0");
                        $stmtRollback->execute([':phone' => $phone, ':otp_hash' => $otpHash]);
                    } catch (Throwable $_) {}
                    error_log('Batkhela SMTP OTP delivery failed: ' . $smtpErr);
                    sendJsonError(
                        502,
                        'Unable to send verification email right now. Please try again.',
                        'SMTP_DELIVERY_FAILED'
                    );
                }
            }
        } else {
            $supportWa = preg_replace('/[^0-9]/', '', (string)(getEnvValue('BATKHELA_SUPPORT_WHATSAPP', '923451234567') ?? '923451234567'));
            if ($supportWa === '') {
                $supportWa = '923451234567';
            }
            $waRef = strtoupper(substr($otpHash, 0, 8));
            $waVerifyText = "Verify Batkhela account: {$phone} Ref: {$waRef}";
            $waVerifyUrl = "https://wa.me/{$supportWa}?text=" . rawurlencode($waVerifyText);
            $otpResponse['whatsapp_verify_url'] = $waVerifyUrl;
            $otpResponse['whatsapp_url'] = $waVerifyUrl;
            $otpResponse['verify_ref'] = $waRef;
        }

        // Plaintext dev_otp_code only in explicit local dev environments
        if (isDevEnvironment()) {
            $otpResponse['dev_otp_code'] = $otp;
        }

        echo json_encode($otpResponse);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: VERIFY OTP (Returns Unified Signed HS256 JWT)
    // ----------------------------------------------------
    if ($action === 'verify_otp') {
        $rawPhone = $body['phone'] ?? $_GET['phone'] ?? '';
        $phone = normalizePhone($rawPhone);
        $token = trim((string)($body['token'] ?? $body['otp_code'] ?? $_GET['token'] ?? ''));

        if ($phone === '' || $token === '') {
            sendJsonError(400, 'Missing phone or OTP code', 'MISSING_FIELDS');
        }

        $isDevBypass = false;
        if (isDevEnvironment() && ($token === '123456' || $token === '112233' || $token === '998877')) {
            $isDevBypass = true;
        }

        $tokenHash = hash('sha256', $token . '|' . $phone);

        // Fetch matching active OTP record (supports SHA-256 hashed OTP or legacy plaintext row)
        $stmtFindOtp = $pdo->prepare("
            SELECT id, email, full_name
            FROM btk_otps
            WHERE phone = :phone
              AND (otp_code = :otp_hash OR otp_code = :otp_plain)
              AND expires_at > NOW()
              AND is_verified = 0
            ORDER BY id DESC LIMIT 1
        ");
        $stmtFindOtp->execute([
            ':phone' => $phone,
            ':otp_hash' => $tokenHash,
            ':otp_plain' => $token,
        ]);
        $matchedOtpRow = $stmtFindOtp->fetch();

        $consumed = 0;
        if ($matchedOtpRow) {
            $stmtConsume = $pdo->prepare("
                UPDATE btk_otps
                SET is_verified = 1
                WHERE id = :id AND is_verified = 0
            ");
            $stmtConsume->execute([':id' => (int)$matchedOtpRow['id']]);
            $consumed = $stmtConsume->rowCount();
        }

        if ($consumed === 0 && !$isDevBypass) {
            sendJsonError(400, 'Invalid or expired verification code', 'INVALID_OTP');
        }

        $verifiedEmail = is_array($matchedOtpRow) ? trim((string)($matchedOtpRow['email'] ?? '')) : '';
        $bodyFullName = trim((string)($body['full_name'] ?? $body['name'] ?? $_GET['full_name'] ?? ''));
        $otpFullName = is_array($matchedOtpRow) ? trim((string)($matchedOtpRow['full_name'] ?? '')) : '';
        $providedFullName = !isPlaceholderFullName($bodyFullName)
            ? $bodyFullName
            : (!isPlaceholderFullName($otpFullName) ? $otpFullName : '');
        $providedPassword = (string)($body['password'] ?? '');
        if ($providedPassword !== '' && strlen($providedPassword) < 6) {
            sendJsonError(400, 'Password must be at least 6 characters long', 'WEAK_PASSWORD');
        }
        $newPasswordHash = $providedPassword !== '' ? password_hash($providedPassword, PASSWORD_BCRYPT) : null;

        // Look up user profile in btk_users
        $stmtU = $pdo->prepare("SELECT id, phone, username, full_name, role, status, data_json FROM btk_users WHERE phone = :phone LIMIT 1");
        $stmtU->execute([':phone' => $phone]);
        $userRow = $stmtU->fetch();

        if ($userRow) {
            $userData = json_decode($userRow['data_json'], true);
            if (!is_array($userData)) {
                $userData = [];
            }
            $userData['id'] = (string)$userRow['id'];
            $userData['phone'] = (string)$userRow['phone'];
            if (!empty($userRow['username']) && empty($userData['username'])) {
                $userData['username'] = (string)$userRow['username'];
            }
            $existingName = trim((string)($userRow['full_name'] ?: ($userData['full_name'] ?? '')));
            $needsUpdate = false;
            if ($providedFullName !== '' && isPlaceholderFullName($existingName)) {
                $existingName = $providedFullName;
                $needsUpdate = true;
            }
            if ($existingName === '') {
                $existingName = 'Marketplace User';
            }
            $userData['full_name'] = $existingName;
            if ($verifiedEmail !== '' && empty($userData['email'])) {
                $userData['email'] = $verifiedEmail;
                $needsUpdate = true;
            }
            if ($newPasswordHash !== null) {
                $userData['password_hash'] = $newPasswordHash;
                $needsUpdate = true;
            }
            $userData['role'] = (string)($userRow['role'] ?: ($userData['role'] ?? 'customer'));
            $userData['status'] = (string)($userRow['status'] ?: ($userData['status'] ?? 'active'));
            $userData['is_active'] = in_array(strtolower($userData['status']), ['active', 'approved'], true);

            if ($needsUpdate) {
                $userData['updated_at'] = gmdate('c');
                $stmtUpdUser = $pdo->prepare("
                    UPDATE btk_users
                    SET full_name = :full_name, data_json = :data_json
                    WHERE id = :id
                ");
                $stmtUpdUser->execute([
                    ':full_name' => $userData['full_name'],
                    ':data_json' => json_encode($userData, JSON_UNESCAPED_UNICODE),
                    ':id' => $userData['id'],
                ]);
            }
        } else {
            $cleanDigits = preg_replace('/[^0-9]/', '', $phone);
            $userId = 'user-' . substr($cleanDigits, -7) . '-' . random_int(100, 999);
            $resolvedNewName = $providedFullName !== '' ? $providedFullName : 'Marketplace User';
            $userData = [
                'id' => $userId,
                'phone' => $phone,
                'full_name' => $resolvedNewName,
                'role' => 'customer',
                'status' => 'active',
                'is_active' => true,
                'created_at' => gmdate('c'),
                'updated_at' => gmdate('c'),
            ];
            if ($verifiedEmail !== '') {
                $userData['email'] = $verifiedEmail;
            }
            if ($newPasswordHash !== null) {
                $userData['password_hash'] = $newPasswordHash;
            }
            $stmtCreate = $pdo->prepare("
                INSERT INTO btk_users (id, phone, full_name, role, status, data_json)
                VALUES (:id, :phone, :full_name, :role, :status, :data_json)
            ");
            $stmtCreate->execute([
                ':id' => $userId,
                ':phone' => $phone,
                ':full_name' => $userData['full_name'],
                ':role' => $userData['role'],
                ':status' => $userData['status'],
                ':data_json' => json_encode($userData, JSON_UNESCAPED_UNICODE),
            ]);
        }

        if (($userData['role'] ?? '') === 'vendor') {
            $resolvedStoreId = resolveVendorStoreId($pdo, $userData, (string)$userData['id']);
            if ($resolvedStoreId !== null) {
                $userData['store_id'] = $resolvedStoreId;
            }
        }
        $userData['has_password'] = !empty($userData['password_hash']);
        unset($userData['password_hash']);

        $ttl = getDefaultJwtTtlForRole((string)($userData['role'] ?? 'customer'));
        $jwtToken = generateJwtToken($userData, $ttl);

        echo json_encode([
            'ok' => true,
            'verified' => true,
            'token' => $jwtToken,
            'expires_in' => $ttl,
            'user' => $userData,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: CUSTOMER LOGIN (Phone or Email + Password -> 90-Day JWT)
    // ----------------------------------------------------
    if ($action === 'customer_login') {
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            sendJsonError(405, 'Method not allowed', 'METHOD_NOT_ALLOWED');
        }

        $identifier = trim((string)($body['identifier'] ?? $body['phone'] ?? $body['email'] ?? ''));
        $password = (string)($body['password'] ?? '');
        if ($identifier === '' || $password === '') {
            sendJsonError(400, 'Please enter your phone/email and password', 'MISSING_CREDENTIALS');
        }

        $identifierLower = strtolower($identifier);
        $identifierPhone = normalizePhone($identifier);

        $stmtCustomers = $pdo->query("SELECT id, phone, username, full_name, role, status, data_json FROM btk_users WHERE role = 'customer'");
        $customerRows = $stmtCustomers->fetchAll();

        $matchedUser = null;
        $foundWithoutPassword = false;

        foreach ($customerRows as $row) {
            $data = json_decode($row['data_json'], true);
            if (!is_array($data)) {
                continue;
            }
            $uName = strtolower(trim((string)($row['username'] ?? $data['username'] ?? '')));
            $uEmail = strtolower(trim((string)($data['email'] ?? '')));
            $uPhone = normalizePhone($row['phone'] ?? $data['phone'] ?? '');

            $idMatches = ($uEmail !== '' && $uEmail === $identifierLower)
                || ($uName !== '' && $uName === $identifierLower)
                || ($identifierPhone !== '' && strlen($identifierPhone) >= 9 && $uPhone === $identifierPhone);

            if (!$idMatches) {
                continue;
            }

            $hash = (string)($data['password_hash'] ?? '');
            if ($hash === '') {
                $foundWithoutPassword = true;
                continue;
            }

            if (password_verify($password, $hash)) {
                $userStatus = strtolower((string)($row['status'] ?: ($data['status'] ?? 'active')));
                if ($userStatus === 'suspended' || $userStatus === 'rejected') {
                    sendJsonError(403, 'Account is disabled or suspended', 'ACCOUNT_DISABLED');
                }
                $data['id'] = (string)$row['id'];
                $data['phone'] = (string)($row['phone'] ?: ($data['phone'] ?? ''));
                if ($uName !== '') {
                    $data['username'] = $uName;
                }
                $data['full_name'] = (string)($row['full_name'] ?: ($data['full_name'] ?? 'Parsalpanda Customer'));
                $data['role'] = 'customer';
                $data['status'] = $userStatus !== '' ? $userStatus : 'active';
                $data['is_active'] = in_array($data['status'], ['active', 'approved'], true);
                $data['has_password'] = true;
                unset($data['password_hash']);
                $matchedUser = $data;
                break;
            }
        }

        if ($matchedUser === null) {
            if ($foundWithoutPassword) {
                sendJsonError(
                    401,
                    'This account was created with Email OTP and has no password yet. Please tap "Sign in with Email OTP instead".',
                    'PASSWORD_NOT_SET'
                );
            }
            sendJsonError(401, 'Invalid phone/email or password', 'INVALID_CREDENTIALS');
        }

        $ttl = getDefaultJwtTtlForRole('customer');
        $token = generateJwtToken($matchedUser, $ttl);

        echo json_encode([
            'ok' => true,
            'message' => 'Login successful',
            'token' => $token,
            'expires_in' => $ttl,
            'user' => $matchedUser,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: PARTNER REGISTER (Vendor / Rider Account Creation with Username + Password + 90-Day JWT)
    // ----------------------------------------------------
    if ($action === 'partner_register') {
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            sendJsonError(405, 'Method not allowed', 'METHOD_NOT_ALLOWED');
        }

        $role = strtolower(trim((string)($body['role'] ?? '')));
        if (!in_array($role, ['vendor', 'rider'], true)) {
            sendJsonError(400, 'Role must be vendor or rider', 'INVALID_ROLE');
        }

        $fullName = trim((string)($body['full_name'] ?? $body['name'] ?? ''));
        if ($fullName === '' || strlen($fullName) < 2) {
            sendJsonError(400, 'Please enter your full name', 'MISSING_FULL_NAME');
        }

        $username = strtolower(trim((string)($body['username'] ?? '')));
        if (!preg_match('/^[a-z0-9._-]{3,32}$/', $username)) {
            sendJsonError(400, 'Username must be 3-32 characters (letters, numbers, dot, underscore, hyphen)', 'INVALID_USERNAME');
        }

        $password = (string)($body['password'] ?? '');
        if (strlen($password) < 6) {
            sendJsonError(400, 'Password must be at least 6 characters long', 'WEAK_PASSWORD');
        }

        $phone = normalizePhone($body['phone'] ?? '');
        if ($phone === '' || strlen($phone) < 9) {
            sendJsonError(400, 'Please enter a valid Pakistani mobile number', 'INVALID_PHONE');
        }

        $emailRaw = trim(strtolower((string)($body['email'] ?? '')));
        $email = $emailRaw !== '' ? $emailRaw : null;
        if ($email !== null && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            sendJsonError(400, 'Please provide a valid email address', 'INVALID_EMAIL');
        }

        $storeName = trim((string)($body['store_name'] ?? $body['business_name'] ?? ''));
        if ($role === 'vendor' && $storeName === '') {
            sendJsonError(400, 'Store / business name is required for merchants', 'MISSING_STORE_NAME');
        }

        // Separate, exact duplicate checks across btk_users (username -> phone -> non-empty email)
        $existingUsers = $pdo->query("SELECT id, phone, username, data_json FROM btk_users")->fetchAll();
        $usernameTaken = false;
        $phoneTaken = false;
        $emailTaken = false;

        foreach ($existingUsers as $eu) {
            $euData = json_decode($eu['data_json'], true);
            if (!is_array($euData)) {
                $euData = [];
            }

            $existingUsername = strtolower(trim((string)($eu['username'] ?? $euData['username'] ?? '')));
            if ($existingUsername !== '' && $existingUsername === $username) {
                $usernameTaken = true;
            }

            $existingPhone = normalizePhone($eu['phone'] ?? $euData['phone'] ?? '');
            if ($existingPhone !== '' && $existingPhone === $phone) {
                $phoneTaken = true;
            }

            if ($email !== null) {
                $existingEmail = strtolower(trim((string)($euData['email'] ?? '')));
                if ($existingEmail !== '' && $existingEmail === $email) {
                    $emailTaken = true;
                }
            }
        }

        if ($usernameTaken) {
            sendJsonError(
                409,
                "Username '{$username}' is already taken. Please choose another username.",
                'USERNAME_TAKEN'
            );
        }
        if ($phoneTaken) {
            sendJsonError(
                409,
                "Phone number '{$phone}' is already registered. Please sign in or use another number.",
                'PHONE_TAKEN'
            );
        }
        if ($emailTaken && $email !== null) {
            sendJsonError(
                409,
                "Email '{$email}' is already registered.",
                'EMAIL_TAKEN'
            );
        }

        $cleanDigits = preg_replace('/[^0-9]/', '', $phone);
        $userId = 'user-' . substr($cleanDigits, -7) . '-' . random_int(100, 999);
        $stmtChkUid = $pdo->prepare("SELECT id FROM btk_users WHERE id = :uid LIMIT 1");
        $stmtChkUid->execute([':uid' => $userId]);
        if ($stmtChkUid->fetch()) {
            $userId = 'user-' . substr($cleanDigits, -7) . '-' . bin2hex(random_bytes(3));
        }

        $passwordHash = password_hash($password, PASSWORD_BCRYPT);
        $nowIso = gmdate('c');

        $userData = [
            'id' => $userId,
            'phone' => $phone,
            'username' => $username,
            'full_name' => $fullName,
            'role' => $role,
            'status' => 'pending',
            'is_active' => false,
            'password_hash' => $passwordHash,
            'created_at' => $nowIso,
            'updated_at' => $nowIso,
        ];
        if ($email !== null) {
            $userData['email'] = $email;
        }
        $cnic = trim((string)($body['cnic'] ?? ''));
        if ($cnic !== '') {
            $userData['cnic'] = $cnic;
        }

        $pdo->beginTransaction();
        try {
            $storeData = null;
            if ($role === 'vendor') {
                $storeCategory = trim((string)($body['store_category'] ?? $body['category'] ?? 'Restaurants & BBQ'));
                $storeAddress = trim((string)($body['store_address'] ?? $body['address'] ?? 'Main GT Road, Batkhela'));
                $prepTime = trim((string)($body['prep_time'] ?? '20-30 min'));
                $logoUrl = trim((string)($body['logo_url'] ?? 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=500&q=80'));
                $bannerUrl = trim((string)($body['banner_url'] ?? $logoUrl));
                $storeLat = parseValidCoord($body['lat'] ?? $body['latitude'] ?? null, -90.0, 90.0);
                $storeLng = parseValidCoord($body['lng'] ?? $body['longitude'] ?? null, -180.0, 180.0);
                $deliveryRadiusKm = parseValidRadiusKm($body['delivery_radius_km'] ?? 5.0, 5.0);

                $candidateStoreId = 'store-' . substr($cleanDigits, -5);
                $stmtChkSid = $pdo->prepare("SELECT id FROM btk_stores WHERE id = :sid LIMIT 1");
                $stmtChkSid->execute([':sid' => $candidateStoreId]);
                if ($stmtChkSid->fetch()) {
                    $candidateStoreId = $candidateStoreId . '-' . bin2hex(random_bytes(2));
                }

                $baseSlug = strtolower(trim((string)preg_replace('/[^a-zA-Z0-9]+/', '-', $storeName), '-'));
                if ($baseSlug === '') {
                    $baseSlug = 'store';
                }
                $storeSlug = $baseSlug . '-' . substr(bin2hex(random_bytes(3)), 0, 5);

                $userData['store_id'] = $candidateStoreId;
                $userData['store_name'] = $storeName;
                $userData['category'] = $storeCategory;
                $userData['address'] = $storeAddress;
                $userData['prep_time'] = $prepTime;
                $userData['logo_url'] = $logoUrl;
                if ($storeLat !== null && $storeLng !== null) {
                    $userData['lat'] = $storeLat;
                    $userData['lng'] = $storeLng;
                }
                $userData['delivery_radius_km'] = $deliveryRadiusKm;

                $storeData = [
                    'id' => $candidateStoreId,
                    'slug' => $storeSlug,
                    'owner_user_id' => $userId,
                    'name' => $storeName,
                    'owner_name' => $fullName,
                    'phone' => $phone,
                    'category_name' => $storeCategory,
                    'address' => $storeAddress,
                    'lat' => $storeLat,
                    'lng' => $storeLng,
                    'delivery_radius_km' => $deliveryRadiusKm,
                    'logo_url' => $logoUrl,
                    'banner_url' => $bannerUrl,
                    'rating' => 4.9,
                    'is_active' => false,
                    'is_open' => true,
                    'delivery_time' => $prepTime,
                    'sort_order' => 50,
                    'status' => 'pending',
                ];

                $stmtInsStore = $pdo->prepare("
                    INSERT INTO btk_stores (id, sort_order, lat, lng, address, delivery_radius_km, data_json)
                    VALUES (:id, 50, :lat, :lng, :address, :radius, :data_json)
                ");
                $stmtInsStore->execute([
                    ':id' => $candidateStoreId,
                    ':lat' => $storeLat,
                    ':lng' => $storeLng,
                    ':address' => substr($storeAddress, 0, 255),
                    ':radius' => $deliveryRadiusKm,
                    ':data_json' => json_encode($storeData, JSON_UNESCAPED_UNICODE),
                ]);
            } else {
                // Rider details
                $userData['vehicle_type'] = trim((string)($body['vehicle_type'] ?? 'Motorcycle (125cc)'));
                $userData['vehicle_model'] = trim((string)($body['vehicle_model'] ?? 'Honda CG 125'));
                $plateNumber = trim((string)($body['vehicle_number'] ?? $body['plate_number'] ?? ''));
                $userData['plate_number'] = $plateNumber;
                $userData['vehicle_number'] = $plateNumber;
                $userData['license_number'] = trim((string)($body['license_number'] ?? ''));
                $userData['preferred_zone'] = trim((string)($body['preferred_zone'] ?? 'Main Bazaar & Hospital Road'));
                $userData['assigned_store_id'] = 'ALL';
                $userData['assigned_store_name'] = 'All Vendors';
                $userData['is_online'] = true;
            }

            $stmtInsUser = $pdo->prepare("
                INSERT INTO btk_users (id, phone, username, full_name, role, status, assigned_store_id, is_online, data_json)
                VALUES (:id, :phone, :username, :full_name, :role, 'pending', :assigned_store_id, 1, :data_json)
            ");
            $stmtInsUser->execute([
                ':id' => $userId,
                ':phone' => $phone,
                ':username' => $username !== '' ? $username : null,
                ':full_name' => $fullName,
                ':role' => $role,
                ':assigned_store_id' => $role === 'rider' ? 'ALL' : null,
                ':data_json' => json_encode($userData, JSON_UNESCAPED_UNICODE),
            ]);

            $pdo->commit();
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            $sqlState = (string)$e->getCode();
            $errMsg = strtolower($e->getMessage());
            if ($sqlState === '23000' || strpos($errMsg, '1062') !== false || strpos($errMsg, 'duplicate entry') !== false) {
                if (strpos($errMsg, 'username') !== false) {
                    sendJsonError(409, "Username '{$username}' is already taken. Please choose another username.", 'USERNAME_TAKEN');
                }
                if (strpos($errMsg, 'phone') !== false) {
                    sendJsonError(409, "Phone number '{$phone}' is already registered. Please sign in or use another number.", 'PHONE_TAKEN');
                }
                if (strpos($errMsg, 'email') !== false && $email !== null) {
                    sendJsonError(409, "Email '{$email}' is already registered.", 'EMAIL_TAKEN');
                }
                sendJsonError(409, 'A conflicting account or store record already exists. Please retry.', 'DUPLICATE_RECORD');
            }
            throw $e;
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }

        $publicUser = $userData;
        unset($publicUser['password_hash']);
        $ttl = getDefaultJwtTtlForRole($role);
        $jwtToken = generateJwtToken($publicUser, $ttl);

        echo json_encode([
            'ok' => true,
            'message' => 'Registration submitted for Super Admin review',
            'token' => $jwtToken,
            'expires_in' => $ttl,
            'user' => $publicUser,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: PARTNER LOGIN (Vendor / Rider Username, Phone, or Email + Password Login)
    // ----------------------------------------------------
    if ($action === 'partner_login') {
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            sendJsonError(405, 'Method not allowed', 'METHOD_NOT_ALLOWED');
        }

        $identifier = trim((string)($body['identifier'] ?? $body['username'] ?? $body['phone'] ?? $body['email'] ?? ''));
        $password = (string)($body['password'] ?? '');
        $roleFilter = strtolower(trim((string)($body['role'] ?? '')));

        if ($identifier === '' || $password === '') {
            sendJsonError(400, 'Please enter your username/phone and password', 'MISSING_CREDENTIALS');
        }

        $identifierLower = strtolower($identifier);
        $identifierPhone = normalizePhone($identifier);

        if (in_array($roleFilter, ['vendor', 'rider'], true)) {
            $stmtPartners = $pdo->prepare("SELECT id, phone, username, full_name, role, status, data_json FROM btk_users WHERE role = :role");
            $stmtPartners->execute([':role' => $roleFilter]);
        } else {
            $stmtPartners = $pdo->query("SELECT id, phone, username, full_name, role, status, data_json FROM btk_users WHERE role IN ('vendor', 'rider')");
        }
        $partnerRows = $stmtPartners->fetchAll();

        $matchedUser = null;
        foreach ($partnerRows as $row) {
            $data = json_decode($row['data_json'], true);
            if (!is_array($data)) {
                continue;
            }
            $uName = strtolower(trim((string)($row['username'] ?? $data['username'] ?? '')));
            $uEmail = strtolower(trim((string)($data['email'] ?? '')));
            $uPhone = normalizePhone($row['phone'] ?? $data['phone'] ?? '');

            $idMatches = ($uName !== '' && $uName === $identifierLower)
                || ($uEmail !== '' && $uEmail === $identifierLower)
                || ($identifierPhone !== '' && strlen($identifierPhone) >= 9 && $uPhone === $identifierPhone);

            if (!$idMatches) {
                continue;
            }

            $hash = (string)($data['password_hash'] ?? '');
            if ($hash !== '' && password_verify($password, $hash)) {
                $userRole = strtolower((string)($row['role'] ?: ($data['role'] ?? 'vendor')));
                $userStatus = strtolower((string)($row['status'] ?: ($data['status'] ?? 'pending')));
                $data['id'] = (string)$row['id'];
                $data['phone'] = (string)($row['phone'] ?: ($data['phone'] ?? ''));
                if ($uName !== '') {
                    $data['username'] = $uName;
                }
                $data['full_name'] = (string)($row['full_name'] ?: ($data['full_name'] ?? 'Partner'));
                $data['role'] = $userRole;
                $data['status'] = $userStatus;
                $data['is_active'] = in_array($userStatus, ['active', 'approved'], true);

                if ($userRole === 'vendor') {
                    $resolvedStoreId = resolveVendorStoreId($pdo, $data, $data['id']);
                    if ($resolvedStoreId !== null && $resolvedStoreId !== '') {
                        $data['store_id'] = $resolvedStoreId;
                        $stmtSt = $pdo->prepare("SELECT data_json FROM btk_stores WHERE id = :sid LIMIT 1");
                        $stmtSt->execute([':sid' => $resolvedStoreId]);
                        $sRow = $stmtSt->fetch();
                        if ($sRow) {
                            $sData = json_decode($sRow['data_json'], true);
                            if (is_array($sData) && !empty($sData['name'])) {
                                $data['store_name'] = (string)$sData['name'];
                            }
                        }
                    }
                }

                unset($data['password_hash']);
                $matchedUser = $data;
                break;
            }
        }

        if ($matchedUser === null) {
            sendJsonError(401, 'Invalid username/phone or password', 'INVALID_CREDENTIALS');
        }

        $ttl = getDefaultJwtTtlForRole((string)$matchedUser['role']);
        $token = generateJwtToken($matchedUser, $ttl);

        echo json_encode([
            'ok' => true,
            'message' => 'Login successful',
            'token' => $token,
            'expires_in' => $ttl,
            'user' => $matchedUser,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: REGISTER / SAVE USER
    // ----------------------------------------------------
    if ($action === 'save_user' || $action === 'register_user') {
        $user = $body['user'] ?? $body;
        if (!is_array($user)) {
            sendJsonError(400, 'Invalid user payload', 'INVALID_PAYLOAD');
        }
        $id = trim((string)($user['id'] ?? ''));
        $rawPhone = $user['phone'] ?? '';
        $phone = normalizePhone($rawPhone);
        $fullName = trim((string)($user['full_name'] ?? $user['name'] ?? 'Marketplace User'));
        if ($fullName === '') {
            $fullName = 'Marketplace User';
        }
        $role = strtolower(trim((string)($user['role'] ?? 'customer')));
        $requestedStatus = strtolower(trim((string)($user['status'] ?? '')));

        $claims = verifyAuthToken($pdo);
        $hasValidClaims = ($claims !== null && empty($claims['_expired']) && empty($claims['_revoked']) && empty($claims['_disabled']));
        $isAdmin = $hasValidClaims && empty($claims['_pending']) && in_array($claims['role'] ?? '', ['super_admin', 'admin'], true);

        if (!$isAdmin && ($role === 'super_admin' || $role === 'admin')) {
            sendJsonError(403, 'Access denied: Administrator accounts cannot be created or modified via public registration', 'FORBIDDEN');
        }

        if ($hasValidClaims && !$isAdmin) {
            // Non-admin authenticated user may only update their own account
            $claimUserId = (string)$claims['user_id'];
            $claimPhone = normalizePhone($claims['phone'] ?? '');
            if ($id !== '' && $id !== $claimUserId) {
                sendJsonError(403, 'Access denied: Cannot modify another user account', 'FORBIDDEN');
            }
            if ($claimPhone !== '' && $phone !== '' && $phone !== $claimPhone) {
                sendJsonError(403, 'Access denied: Phone number must match verified account', 'PHONE_MISMATCH');
            }
            $id = $claimUserId;
            if ($claimPhone !== '') {
                $phone = $claimPhone;
            }
        }

        if (!$isAdmin) {
            if ($role === 'vendor' || $role === 'rider') {
                $status = 'pending';
                $isActive = false;
            } else {
                $role = 'customer';
                $status = 'active';
                $isActive = true;
            }
        } else {
            $status = $requestedStatus !== '' ? $requestedStatus : ($role === 'customer' ? 'active' : 'pending');
            $isActive = ($status === 'active' || $status === 'approved');
        }

        if ($id === '' && $phone !== '') {
            $stmtByPhone = $pdo->prepare("SELECT id, role, status FROM btk_users WHERE phone = :phone LIMIT 1");
            $stmtByPhone->execute([':phone' => $phone]);
            $phoneRow = $stmtByPhone->fetch();
            if ($phoneRow) {
                $id = (string)$phoneRow['id'];
            } else {
                $cleanDigits = preg_replace('/[^0-9]/', '', $phone);
                $id = 'user-' . substr($cleanDigits, -7) . '-' . random_int(100, 999);
            }
            $user['id'] = $id;
        }

        if ($id === '') {
            sendJsonError(400, 'Missing user id or phone', 'MISSING_FIELDS');
        }

        // Prevent unauthenticated takeover or privilege escalation on existing accounts
        $stmtExisting = $pdo->prepare("SELECT id, phone, role, status, data_json FROM btk_users WHERE id = :id LIMIT 1");
        $stmtExisting->execute([':id' => $id]);
        $existing = $stmtExisting->fetch();

        if ($existing && !$isAdmin) {
            if ($existing['role'] === 'super_admin' || $existing['role'] === 'admin') {
                sendJsonError(403, 'Access denied: Cannot modify protected administrator account', 'FORBIDDEN');
            }
            if (!$hasValidClaims) {
                sendJsonError(401, 'Authentication required: Please verify OTP before updating an existing account', 'UNAUTHORIZED');
            }
            if (!empty($existing['phone']) && $phone !== '' && normalizePhone($existing['phone']) !== $phone) {
                sendJsonError(403, 'Access denied: Phone number mismatch for existing account', 'PHONE_MISMATCH');
            }
        } elseif (!$existing && !$hasValidClaims && !$isAdmin) {
            // Unauthenticated callers can only submit pending vendor/rider onboarding applications (never create active customer without OTP)
            if ($role !== 'vendor' && $role !== 'rider') {
                sendJsonError(401, 'Authentication required: Verify phone OTP first to create customer profile', 'UNAUTHORIZED');
            }
            if ($phone === '' || strlen($phone) < 9) {
                sendJsonError(400, 'Valid phone number is required for registration', 'INVALID_PHONE');
            }
        }

        $existingData = [];
        if ($existing && !empty($existing['data_json'])) {
            $decodedExisting = json_decode($existing['data_json'], true);
            if (is_array($decodedExisting)) {
                $existingData = $decodedExisting;
            }
        }

        // Preserve sensitive & core identity fields from existing record on merge
        unset($user['password_hash']);
        $mergedUser = array_merge($existingData, $user);
        if (isset($existingData['password_hash']) && $existingData['password_hash'] !== '') {
            $mergedUser['password_hash'] = $existingData['password_hash'];
        }
        if (empty($mergedUser['email']) && !empty($existingData['email'])) {
            $mergedUser['email'] = $existingData['email'];
        }
        if (empty($mergedUser['username']) && !empty($existingData['username'])) {
            $mergedUser['username'] = $existingData['username'];
        }
        if (empty($mergedUser['store_id']) && !empty($existingData['store_id'])) {
            $mergedUser['store_id'] = $existingData['store_id'];
        }

        $mergedUser['id'] = $id;
        $mergedUser['phone'] = $phone;
        $mergedUser['full_name'] = $fullName;
        $mergedUser['role'] = $role;
        $mergedUser['status'] = $status;
        $mergedUser['is_active'] = $isActive;
        if (empty($mergedUser['created_at'])) {
            $mergedUser['created_at'] = gmdate('c');
        }
        $mergedUser['updated_at'] = gmdate('c');

        $storeIdForVendor = null;
        if ($role === 'vendor') {
            $storeName = trim((string)($mergedUser['store_name'] ?? $mergedUser['business_name'] ?? $fullName));
            $cleanDigits = preg_replace('/[^0-9]/', '', $phone);
            $storeIdForVendor = trim((string)($mergedUser['store_id'] ?? ('store-' . substr($cleanDigits, -5))));

            // Guard against colliding with an unrelated store belonging to a different owner phone
            $stmtChkStore = $pdo->prepare("SELECT data_json FROM btk_stores WHERE id = :id LIMIT 1");
            $stmtChkStore->execute([':id' => $storeIdForVendor]);
            $existingStoreRow = $stmtChkStore->fetch();
            $existingStoreData = $existingStoreRow ? json_decode($existingStoreRow['data_json'], true) : null;
            if ($existingStoreRow && !$isAdmin) {
                $existingStorePhone = is_array($existingStoreData) ? normalizePhone($existingStoreData['phone'] ?? '') : '';
                if ($existingStorePhone !== '' && $existingStorePhone !== $phone) {
                    sendJsonError(403, 'Store identifier conflict with another merchant', 'FORBIDDEN');
                }
            }

            $mergedUser['store_id'] = $storeIdForVendor;
            $baseStoreData = is_array($existingStoreData) ? $existingStoreData : [];
            $storeData = array_merge($baseStoreData, [
                'id' => $storeIdForVendor,
                'owner_user_id' => $id,
                'name' => $storeName,
                'owner_name' => $fullName,
                'phone' => $phone,
                'category_name' => (string)($mergedUser['category'] ?? $baseStoreData['category_name'] ?? 'Restaurants & BBQ'),
                'address' => (string)($mergedUser['address'] ?? $baseStoreData['address'] ?? 'Main GT Road, Batkhela'),
                'logo_url' => (string)($mergedUser['logo_url'] ?? $baseStoreData['logo_url'] ?? 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=500&q=80'),
                'banner_url' => (string)($mergedUser['banner_url'] ?? $baseStoreData['banner_url'] ?? 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=800&q=80'),
                'rating' => $baseStoreData['rating'] ?? 4.9,
                'is_active' => ($status === 'approved' || $status === 'active'),
                'is_open' => $baseStoreData['is_open'] ?? true,
                'delivery_time' => (string)($mergedUser['prep_time'] ?? $baseStoreData['delivery_time'] ?? '20-30 min'),
                'sort_order' => $baseStoreData['sort_order'] ?? 50,
                'status' => $status,
            ]);
            $stmtStore = $pdo->prepare("
                INSERT INTO btk_stores (id, sort_order, data_json)
                VALUES (:id, 50, :data_json)
                ON DUPLICATE KEY UPDATE data_json = VALUES(data_json)
            ");
            $stmtStore->execute([
                ':id' => $storeIdForVendor,
                ':data_json' => json_encode($storeData, JSON_UNESCAPED_UNICODE),
            ]);
        }

        $usernameCol = isset($mergedUser['username']) && trim((string)$mergedUser['username']) !== ''
            ? strtolower(trim((string)$mergedUser['username']))
            : null;

        $stmtSave = $pdo->prepare("
            INSERT INTO btk_users (id, phone, username, full_name, role, status, data_json)
            VALUES (:id, :phone, :username, :full_name, :role, :status, :data_json)
            ON DUPLICATE KEY UPDATE
                phone = VALUES(phone),
                username = COALESCE(VALUES(username), username),
                full_name = VALUES(full_name),
                role = VALUES(role),
                status = VALUES(status),
                data_json = VALUES(data_json)
        ");
        $stmtSave->execute([
            ':id' => $id,
            ':phone' => $phone,
            ':username' => $usernameCol,
            ':full_name' => $fullName,
            ':role' => $role,
            ':status' => $status,
            ':data_json' => json_encode($mergedUser, JSON_UNESCAPED_UNICODE),
        ]);

        $publicUser = $mergedUser;
        unset($publicUser['password_hash']);

        $responsePayload = ['ok' => true, 'user' => $publicUser];
        if ($hasValidClaims) {
            $ttl = getDefaultJwtTtlForRole($role);
            $responsePayload['token'] = generateJwtToken($publicUser, $ttl);
            $responsePayload['expires_in'] = $ttl;
        }
        echo json_encode($responsePayload);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN LOGIN (Cryptographically Verified Server Authentication)
    // ----------------------------------------------------
    if ($action === 'admin_login') {
        $email = trim(strtolower((string)($body['email'] ?? '')));
        $password = (string)($body['password'] ?? '');

        if ($email === '' || $password === '') {
            http_response_code(400);
            echo json_encode(['ok' => false, 'error' => 'Please provide admin email and password']);
            exit;
        }

        // 1. Check database for existing admin accounts with matching email
        $stmtAdmin = $pdo->prepare("
            SELECT id, full_name, role, status, data_json 
            FROM btk_users 
            WHERE role IN ('super_admin', 'admin')
        ");
        $stmtAdmin->execute();
        $adminRows = $stmtAdmin->fetchAll();

        $matchedAdmin = null;
        foreach ($adminRows as $row) {
            $data = json_decode($row['data_json'], true);
            $status = strtolower((string)($row['status'] ?? $data['status'] ?? 'active'));
            $isActive = !is_array($data) || !isset($data['is_active']) || (bool)$data['is_active'];
            if (!$isActive || ($status !== 'active' && $status !== 'approved')) {
                continue;
            }
            if (is_array($data) && isset($data['email']) && strtolower($data['email']) === $email) {
                $hash = $data['password_hash'] ?? '';
                if ($hash !== '' && password_verify($password, $hash)) {
                    $matchedAdmin = [
                        'id' => $row['id'],
                        'email' => $data['email'],
                        'full_name' => $row['full_name'],
                        'role' => $row['role'],
                        'status' => $status,
                    ];
                    break;
                }
            }
        }

        // 2. If no admin user exists in btk_users yet, bootstrap initial admin strictly from env vars in production
        if (!$matchedAdmin && empty($adminRows)) {
            $envAdminEmail = strtolower(requireEnvInProduction('BATKHELA_ADMIN_EMAIL', 'admin@batkhela.marketplace'));
            $envAdminPass = requireEnvInProduction('BATKHELA_ADMIN_PASSWORD', 'admin123');

            if ($email === $envAdminEmail && hash_equals($envAdminPass, $password)) {
                $adminId = 'admin-super-01';
                $adminData = [
                    'id' => $adminId,
                    'email' => $envAdminEmail,
                    'full_name' => 'Super Administrator',
                    'role' => 'super_admin',
                    'status' => 'active',
                    'is_active' => true,
                    'password_hash' => password_hash($envAdminPass, PASSWORD_BCRYPT),
                    'created_at' => gmdate('c'),
                    'updated_at' => gmdate('c'),
                ];
                $stmtCreateAdmin = $pdo->prepare("
                    INSERT INTO btk_users (id, phone, full_name, role, status, data_json)
                    VALUES (:id, '+923459999999', :full_name, 'super_admin', 'active', :data_json)
                    ON DUPLICATE KEY UPDATE data_json = VALUES(data_json)
                ");
                $stmtCreateAdmin->execute([
                    ':id' => $adminId,
                    ':full_name' => $adminData['full_name'],
                    ':data_json' => json_encode($adminData, JSON_UNESCAPED_UNICODE),
                ]);

                $matchedAdmin = [
                    'id' => $adminId,
                    'email' => $envAdminEmail,
                    'full_name' => 'Super Administrator',
                    'role' => 'super_admin',
                    'status' => 'active',
                ];
            }
        }

        if (!$matchedAdmin) {
            http_response_code(401);
            echo json_encode([
                'ok' => false,
                'error' => 'Invalid administrator email or password',
                'code' => 'INVALID_CREDENTIALS',
            ]);
            exit;
        }

        // Generate HMAC-SHA256 expiring token (24 hours TTL)
        $token = generateAdminToken($matchedAdmin, 86400);

        echo json_encode([
            'ok' => true,
            'message' => 'Admin authentication successful',
            'token' => $token,
            'expires_in' => 86400,
            'user' => [
                'id' => $matchedAdmin['id'],
                'email' => $matchedAdmin['email'],
                'full_name' => $matchedAdmin['full_name'],
                'role' => $matchedAdmin['role'],
            ],
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN USERS (Protected: List all users by role)
    // ----------------------------------------------------
    if ($action === 'admin_users') {
        $adminClaims = requireAdminAuth($pdo);

        $roleFilter = trim((string)($_GET['role'] ?? ''));
        if ($roleFilter !== '') {
            $stmtUsers = $pdo->prepare("SELECT data_json FROM btk_users WHERE role = :role ORDER BY created_at DESC");
            $stmtUsers->execute([':role' => $roleFilter]);
            $rows = $stmtUsers->fetchAll();
        } else {
            $rows = $pdo->query("SELECT data_json FROM btk_users ORDER BY created_at DESC")->fetchAll();
        }
        $users = [];
        foreach ($rows as $r) {
            $decoded = json_decode($r['data_json'], true);
            if (is_array($decoded)) {
                unset($decoded['password_hash']);
                $users[] = $decoded;
            }
        }
        echo json_encode(['ok' => true, 'users' => $users]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN UPDATE USER STATUS (Protected: Atomic Approve / Reject / Suspend Sync)
    // ----------------------------------------------------
    if ($action === 'admin_update_user_status') {
        $adminClaims = requireAdminAuth($pdo);

        $id = trim((string)($body['id'] ?? ''));
        $reqUserId = trim((string)($body['user_id'] ?? ''));
        $reqStoreId = trim((string)($body['store_id'] ?? ''));
        $rawStatus = strtolower(trim((string)($body['status'] ?? '')));

        if (($id === '' && $reqUserId === '' && $reqStoreId === '') || $rawStatus === '') {
            sendJsonError(400, 'Missing identifier or status', 'MISSING_FIELDS');
        }

        $allowedStatuses = ['pending', 'approved', 'active', 'suspended', 'rejected'];
        if (!in_array($rawStatus, $allowedStatuses, true)) {
            sendJsonError(400, 'Invalid status value', 'INVALID_STATUS');
        }

        $isActive = in_array($rawStatus, ['approved', 'active'], true);
        $canonicalStatus = $rawStatus === 'active' ? 'approved' : $rawStatus;

        $pdo->beginTransaction();
        try {
            $resolvedUserRow = null;
            $resolvedUserData = null;
            $resolvedStoreId = $reqStoreId;

            // 1. Try direct lookup in btk_users by user_id or id
            $candidateUserIds = array_values(array_unique(array_filter([$reqUserId, $id])));
            foreach ($candidateUserIds as $candUid) {
                $stmtU = $pdo->prepare("SELECT id, phone, full_name, role, status, data_json FROM btk_users WHERE id = :id LIMIT 1 FOR UPDATE");
                $stmtU->execute([':id' => $candUid]);
                $uRow = $stmtU->fetch();
                if ($uRow) {
                    $resolvedUserRow = $uRow;
                    $resolvedUserData = json_decode($uRow['data_json'], true);
                    if (!is_array($resolvedUserData)) {
                        $resolvedUserData = [];
                    }
                    break;
                }
            }

            // 2. If not found directly in btk_users, resolve via store_id / id in btk_stores and link back to btk_users
            $candidateStoreIds = array_values(array_unique(array_filter([$reqStoreId, $id])));
            $hintStoreData = null;
            if (!$resolvedUserRow && !empty($candidateStoreIds)) {
                foreach ($candidateStoreIds as $candSid) {
                    $stmtS = $pdo->prepare("SELECT id, data_json FROM btk_stores WHERE id = :sid LIMIT 1 FOR UPDATE");
                    $stmtS->execute([':sid' => $candSid]);
                    $sRow = $stmtS->fetch();
                    if ($sRow) {
                        $resolvedStoreId = (string)$sRow['id'];
                        $decodedS = json_decode($sRow['data_json'], true);
                        if (is_array($decodedS)) {
                            $hintStoreData = $decodedS;
                        }
                        break;
                    }
                }

                // Scan partner users to match store_id, owner_user_id, or normalized phone
                $allPartnerUsers = $pdo->query("SELECT id, phone, full_name, role, status, data_json FROM btk_users WHERE role IN ('vendor', 'rider') FOR UPDATE")->fetchAll();
                $hintOwnerUid = is_array($hintStoreData) ? trim((string)($hintStoreData['owner_user_id'] ?? $hintStoreData['user_id'] ?? '')) : '';
                $hintStorePhone = is_array($hintStoreData) ? normalizePhone($hintStoreData['phone'] ?? '') : '';
                $hintStoreName = is_array($hintStoreData) ? strtolower(trim((string)($hintStoreData['name'] ?? ''))) : '';

                foreach ($allPartnerUsers as $pu) {
                    $puData = json_decode($pu['data_json'], true);
                    if (!is_array($puData)) {
                        continue;
                    }
                    $puStoreId = trim((string)($puData['store_id'] ?? ''));
                    $puPhone = normalizePhone($pu['phone'] ?? $puData['phone'] ?? '');
                    $puStoreName = strtolower(trim((string)($puData['store_name'] ?? $puData['business_name'] ?? '')));

                    $matched = ($hintOwnerUid !== '' && (string)$pu['id'] === $hintOwnerUid)
                        || ($resolvedStoreId !== '' && $puStoreId === $resolvedStoreId)
                        || ($id !== '' && $puStoreId === $id)
                        || ($hintStorePhone !== '' && $puPhone !== '' && $puPhone === $hintStorePhone)
                        || ($hintStoreName !== '' && $puStoreName !== '' && $puStoreName === $hintStoreName);

                    if ($matched) {
                        $resolvedUserRow = $pu;
                        $resolvedUserData = $puData;
                        break;
                    }
                }
            }

            $resolvedUserId = $resolvedUserRow ? (string)$resolvedUserRow['id'] : '';
            if ($resolvedUserData !== null && $resolvedStoreId === '' && !empty($resolvedUserData['store_id'])) {
                $resolvedStoreId = trim((string)$resolvedUserData['store_id']);
            }

            // 3. Update btk_users row atomically (preserving password_hash, username, email, etc.)
            $assignedStoreIdOut = null;
            $assignedStoreNameOut = null;
            if ($resolvedUserRow && is_array($resolvedUserData)) {
                $targetRoleLower = strtolower((string)$resolvedUserRow['role']);
                $resolvedUserData['status'] = $canonicalStatus;
                $resolvedUserData['is_active'] = $isActive;
                $resolvedUserData['updated_at'] = gmdate('c');
                if ($resolvedStoreId !== '' && empty($resolvedUserData['store_id']) && $targetRoleLower === 'vendor') {
                    $resolvedUserData['store_id'] = $resolvedStoreId;
                }
                if ($targetRoleLower === 'rider') {
                    $reqAssignedStoreId = trim((string)($body['assigned_store_id'] ?? ''));
                    if ($reqAssignedStoreId === '' && empty($resolvedUserData['assigned_store_id'])) {
                        $reqAssignedStoreId = 'ALL';
                    }
                    if ($reqAssignedStoreId !== '') {
                        if (strtoupper($reqAssignedStoreId) === 'ALL') {
                            $assignedStoreIdOut = 'ALL';
                            $assignedStoreNameOut = 'All Vendors';
                        } else {
                            $assignedStoreIdOut = $reqAssignedStoreId;
                            $assignedStoreNameOut = trim((string)($body['assigned_store_name'] ?? ''));
                            $stmtFindStore = $pdo->prepare("SELECT data_json FROM btk_stores WHERE id = :sid LIMIT 1");
                            $stmtFindStore->execute([':sid' => $reqAssignedStoreId]);
                            $stRow = $stmtFindStore->fetch();
                            if ($stRow) {
                                $stJson = json_decode($stRow['data_json'], true);
                                if (is_array($stJson) && !empty($stJson['name'])) {
                                    $assignedStoreNameOut = (string)$stJson['name'];
                                }
                            }
                            if ($assignedStoreNameOut === '') {
                                $assignedStoreNameOut = 'Assigned Vendor';
                            }
                        }
                        $resolvedUserData['assigned_store_id'] = $assignedStoreIdOut;
                        $resolvedUserData['assigned_store_name'] = $assignedStoreNameOut;
                    } else {
                        $assignedStoreIdOut = (string)($resolvedUserData['assigned_store_id'] ?? 'ALL');
                        $assignedStoreNameOut = (string)($resolvedUserData['assigned_store_name'] ?? 'All Vendors');
                    }
                    $stmtUpdUser = $pdo->prepare("UPDATE btk_users SET status = :status, assigned_store_id = :asid, data_json = :data_json WHERE id = :id");
                    $stmtUpdUser->execute([
                        ':status' => $canonicalStatus,
                        ':asid' => $assignedStoreIdOut,
                        ':data_json' => json_encode($resolvedUserData, JSON_UNESCAPED_UNICODE),
                        ':id' => $resolvedUserId,
                    ]);
                } else {
                    $stmtUpdUser = $pdo->prepare("UPDATE btk_users SET status = :status, data_json = :data_json WHERE id = :id");
                    $stmtUpdUser->execute([
                        ':status' => $canonicalStatus,
                        ':data_json' => json_encode($resolvedUserData, JSON_UNESCAPED_UNICODE),
                        ':id' => $resolvedUserId,
                    ]);
                }
            }

            // 4. Update linked btk_stores row(s) atomically
            $targetRole = $resolvedUserRow ? strtolower((string)$resolvedUserRow['role']) : '';
            if ($targetRole === 'vendor' || $resolvedStoreId !== '' || !empty($candidateStoreIds)) {
                $storeRows = $pdo->query("SELECT id, data_json FROM btk_stores FOR UPDATE")->fetchAll();
                $userPhoneNorm = $resolvedUserRow ? normalizePhone($resolvedUserRow['phone'] ?? ($resolvedUserData['phone'] ?? '')) : '';
                $userStoreNameNorm = is_array($resolvedUserData)
                    ? strtolower(trim((string)($resolvedUserData['store_name'] ?? $resolvedUserData['business_name'] ?? '')))
                    : '';

                foreach ($storeRows as $sr) {
                    $sData = json_decode($sr['data_json'], true);
                    if (!is_array($sData)) {
                        continue;
                    }
                    $srId = (string)$sr['id'];
                    $sOwnerUid = trim((string)($sData['owner_user_id'] ?? $sData['user_id'] ?? ''));
                    $sPhoneNorm = normalizePhone($sData['phone'] ?? '');
                    $sNameNorm = strtolower(trim((string)($sData['name'] ?? '')));

                    $storeMatches = ($resolvedStoreId !== '' && $srId === $resolvedStoreId)
                        || ($id !== '' && $srId === $id)
                        || ($resolvedUserId !== '' && $sOwnerUid === $resolvedUserId)
                        || ($targetRole === 'vendor' && $userPhoneNorm !== '' && $sPhoneNorm !== '' && $sPhoneNorm === $userPhoneNorm)
                        || ($targetRole === 'vendor' && $userStoreNameNorm !== '' && $sNameNorm !== '' && $sNameNorm === $userStoreNameNorm);

                    if ($storeMatches) {
                        $resolvedStoreId = $srId;
                        $sData['id'] = $srId;
                        $sData['status'] = $canonicalStatus;
                        $sData['is_active'] = $isActive;
                        if (!isset($sData['is_open'])) {
                            $sData['is_open'] = true;
                        }
                        // Backfill store metadata if previously wiped by partial save_store
                        if ($resolvedUserId !== '' && empty($sData['owner_user_id'])) {
                            $sData['owner_user_id'] = $resolvedUserId;
                        }
                        if (is_array($resolvedUserData)) {
                            if (empty($sData['phone']) && $userPhoneNorm !== '') {
                                $sData['phone'] = $userPhoneNorm;
                            }
                            if (empty($sData['owner_name']) && !empty($resolvedUserData['full_name'])) {
                                $sData['owner_name'] = (string)$resolvedUserData['full_name'];
                            }
                            if (empty($sData['category_name']) && !empty($resolvedUserData['category'])) {
                                $sData['category_name'] = (string)$resolvedUserData['category'];
                            }
                            if (empty($sData['address']) && !empty($resolvedUserData['address'])) {
                                $sData['address'] = (string)$resolvedUserData['address'];
                            }
                            if (empty($sData['logo_url']) && !empty($resolvedUserData['logo_url'])) {
                                $sData['logo_url'] = (string)$resolvedUserData['logo_url'];
                            }
                        }

                        $stmtSUpd = $pdo->prepare("UPDATE btk_stores SET data_json = :data_json WHERE id = :id");
                        $stmtSUpd->execute([
                            ':data_json' => json_encode($sData, JSON_UNESCAPED_UNICODE),
                            ':id' => $srId,
                        ]);
                    }
                }
            }

            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }

        echo json_encode([
            'ok' => true,
            'id' => $resolvedUserId !== '' ? $resolvedUserId : $id,
            'user_id' => $resolvedUserId !== '' ? $resolvedUserId : null,
            'store_id' => $resolvedStoreId !== '' ? $resolvedStoreId : null,
            'status' => $canonicalStatus,
            'is_active' => $isActive,
            'assigned_store_id' => $assignedStoreIdOut,
            'assigned_store_name' => $assignedStoreNameOut,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN ASSIGN RIDER TO VENDOR (Super Admin Only — 403 for Vendors)
    // ----------------------------------------------------
    if ($action === 'admin_assign_rider_vendor') {
        $adminClaims = requireAdminAuth($pdo);
        $riderId = trim((string)($body['rider_id'] ?? $body['user_id'] ?? $body['id'] ?? ''));
        $assignedStoreId = trim((string)($body['assigned_store_id'] ?? 'ALL'));
        if ($riderId === '') {
            sendJsonError(400, 'Missing rider_id', 'MISSING_FIELDS');
        }
        if ($assignedStoreId === '' || strtoupper($assignedStoreId) === 'ALL') {
            $assignedStoreId = 'ALL';
            $assignedStoreName = 'All Vendors';
        } else {
            $assignedStoreName = trim((string)($body['assigned_store_name'] ?? ''));
            $stmtSt = $pdo->prepare("SELECT id, data_json FROM btk_stores WHERE id = :sid LIMIT 1");
            $stmtSt->execute([':sid' => $assignedStoreId]);
            $stRow = $stmtSt->fetch();
            if (!$stRow) {
                sendJsonError(404, 'Selected vendor store not found', 'STORE_NOT_FOUND');
            }
            $stData = json_decode($stRow['data_json'], true);
            if (is_array($stData) && !empty($stData['name'])) {
                $assignedStoreName = (string)$stData['name'];
            }
            if ($assignedStoreName === '') {
                $assignedStoreName = 'Assigned Vendor';
            }
        }

        $stmtR = $pdo->prepare("SELECT id, role, data_json FROM btk_users WHERE id = :id LIMIT 1");
        $stmtR->execute([':id' => $riderId]);
        $rRow = $stmtR->fetch();
        if (!$rRow || strtolower((string)$rRow['role']) !== 'rider') {
            sendJsonError(404, 'Rider account not found', 'RIDER_NOT_FOUND');
        }
        $rData = json_decode($rRow['data_json'], true);
        if (!is_array($rData)) {
            $rData = ['id' => $riderId, 'role' => 'rider'];
        }
        $rData['assigned_store_id'] = $assignedStoreId;
        $rData['assigned_store_name'] = $assignedStoreName;
        $rData['updated_at'] = gmdate('c');

        $stmtUpd = $pdo->prepare("UPDATE btk_users SET assigned_store_id = :asid, data_json = :dj WHERE id = :id");
        $stmtUpd->execute([
            ':asid' => $assignedStoreId,
            ':dj' => json_encode($rData, JSON_UNESCAPED_UNICODE),
            ':id' => $riderId,
        ]);

        unset($rData['password_hash']);
        echo json_encode([
            'ok' => true,
            'rider_id' => $riderId,
            'assigned_store_id' => $assignedStoreId,
            'assigned_store_name' => $assignedStoreName,
            'user' => $rData,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: RIDER SET ONLINE STATUS (Authenticated Rider Only)
    // ----------------------------------------------------
    if ($action === 'rider_set_online_status') {
        $claims = requireAuth($pdo, true, ['rider', 'admin', 'super_admin']);
        $callerId = (string)$claims['user_id'];
        $isOnline = isset($body['is_online']) ? (bool)$body['is_online'] : true;

        $stmtR = $pdo->prepare("SELECT id, data_json FROM btk_users WHERE id = :id LIMIT 1");
        $stmtR->execute([':id' => $callerId]);
        $rRow = $stmtR->fetch();
        if (!$rRow) {
            sendJsonError(404, 'Rider not found', 'NOT_FOUND');
        }
        $rData = json_decode($rRow['data_json'], true);
        if (!is_array($rData)) {
            $rData = ['id' => $callerId];
        }
        $rData['is_online'] = $isOnline;
        $rData['updated_at'] = gmdate('c');

        $stmtUpd = $pdo->prepare("UPDATE btk_users SET is_online = :online, data_json = :dj WHERE id = :id");
        $stmtUpd->execute([
            ':online' => $isOnline ? 1 : 0,
            ':dj' => json_encode($rData, JSON_UNESCAPED_UNICODE),
            ':id' => $callerId,
        ]);

        echo json_encode([
            'ok' => true,
            'rider_id' => $callerId,
            'is_online' => $isOnline,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: UPLOAD IMAGE (Authenticated Multipart or Base64 JSON)
    // ----------------------------------------------------
    if ($action === 'upload_image') {
        $claims = requireAuth($pdo, true);
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            sendJsonError(405, 'Method not allowed', 'METHOD_NOT_ALLOWED');
        }

        $folderRaw = $_POST['folder'] ?? $body['folder'] ?? $_GET['folder'] ?? 'products';
        $folder = strtolower(trim((string)$folderRaw));
        $allowedFolders = ['products', 'stores', 'payments', 'deliveries', 'kyc'];
        if (!in_array($folder, $allowedFolders, true)) {
            sendJsonError(400, 'Invalid upload folder', 'INVALID_FOLDER');
        }

        $maxBytes = 5 * 1024 * 1024; // 5 MB strict limit
        $binaryData = null;
        $isUploadedFile = false;
        $uploadedTmpPath = null;

        if (!empty($_FILES)) {
            $fileField = $_FILES['image'] ?? $_FILES['file'] ?? null;
            if (!is_array($fileField) || ($fileField['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
                $errCode = is_array($fileField) ? (int)($fileField['error'] ?? -1) : -1;
                if ($errCode === UPLOAD_ERR_INI_SIZE || $errCode === UPLOAD_ERR_FORM_SIZE) {
                    sendJsonError(413, 'Image exceeds maximum allowed size of 5 MB', 'FILE_TOO_LARGE');
                }
                sendJsonError(400, 'Missing or invalid uploaded image file', 'INVALID_UPLOAD');
            }
            $fileSize = (int)($fileField['size'] ?? 0);
            if ($fileSize <= 0 || $fileSize > $maxBytes) {
                sendJsonError($fileSize > $maxBytes ? 413 : 400, 'Image size must be between 1 byte and 5 MB', 'INVALID_FILE_SIZE');
            }
            $uploadedTmpPath = (string)($fileField['tmp_name'] ?? '');
            if ($uploadedTmpPath === '' || !is_uploaded_file($uploadedTmpPath)) {
                sendJsonError(400, 'Invalid uploaded file reference', 'INVALID_UPLOAD');
            }
            $binaryData = @file_get_contents($uploadedTmpPath);
            $isUploadedFile = true;
        } else {
            $rawB64 = (string)($body['image_base64'] ?? $body['base64'] ?? $body['data'] ?? '');
            if ($rawB64 === '') {
                sendJsonError(400, 'No image payload supplied', 'MISSING_IMAGE');
            }
            if (strpos($rawB64, ';base64,') !== false) {
                $parts = explode(';base64,', $rawB64, 2);
                $rawB64 = $parts[1] ?? '';
            }
            $binaryData = base64_decode($rawB64, true);
            if ($binaryData === false || $binaryData === '') {
                sendJsonError(400, 'Malformed base64 image payload', 'INVALID_BASE64');
            }
            if (strlen($binaryData) > $maxBytes) {
                sendJsonError(413, 'Image exceeds maximum allowed size of 5 MB', 'FILE_TOO_LARGE');
            }
        }

        if (!is_string($binaryData) || strlen($binaryData) === 0) {
            sendJsonError(400, 'Empty image data', 'EMPTY_IMAGE');
        }

        $allowedMimeMap = [
            'image/jpeg' => 'jpg',
            'image/png' => 'png',
            'image/webp' => 'webp',
        ];
        $detectedMime = '';
        if (function_exists('finfo_open')) {
            $finfo = @finfo_open(FILEINFO_MIME_TYPE);
            if ($finfo !== false) {
                $detectedMime = strtolower((string)@finfo_buffer($finfo, $binaryData));
                @finfo_close($finfo);
            }
        }
        $imgInfo = @getimagesizefromstring($binaryData);
        if ($detectedMime === '' && is_array($imgInfo) && !empty($imgInfo['mime'])) {
            $detectedMime = strtolower((string)$imgInfo['mime']);
        }
        if ($imgInfo === false || !isset($allowedMimeMap[$detectedMime])) {
            sendJsonError(415, 'Unsupported image type. Allowed formats: JPEG, PNG, WebP', 'UNSUPPORTED_MEDIA_TYPE');
        }

        $ext = $allowedMimeMap[$detectedMime];
        $uploadsRoot = __DIR__ . '/uploads';
        $targetDir = $uploadsRoot . '/' . $folder;
        if (!is_dir($targetDir) && !@mkdir($targetDir, 0755, true) && !is_dir($targetDir)) {
            sendJsonError(500, 'Unable to initialize upload directory', 'UPLOAD_STORAGE_ERROR');
        }

        $htaccessPath = $uploadsRoot . '/.htaccess';
        if (!file_exists($htaccessPath)) {
            $htaccessContent = "Options -ExecCGI -Indexes\n"
                . "<IfModule mod_php.c>\n    php_flag engine off\n</IfModule>\n"
                . "<IfModule mod_php7.c>\n    php_flag engine off\n</IfModule>\n"
                . "<IfModule mod_php8.c>\n    php_flag engine off\n</IfModule>\n"
                . "<FilesMatch \"\\.(php|phtml|php5|php7|php8|phar|cgi|pl|py|sh)$\">\n"
                . "    <IfModule mod_authz_core.c>\n        Require all denied\n    </IfModule>\n"
                . "    <IfModule !mod_authz_core.c>\n        Deny from all\n    </IfModule>\n"
                . "</FilesMatch>\n";
            @file_put_contents($htaccessPath, $htaccessContent);
        }
        foreach ([$uploadsRoot, $targetDir] as $dirPath) {
            $indexHtmlPath = $dirPath . '/index.html';
            if (!file_exists($indexHtmlPath)) {
                @file_put_contents($indexHtmlPath, '');
            }
        }

        $safeFileName = bin2hex(random_bytes(16)) . '.' . $ext;
        $destPath = $targetDir . '/' . $safeFileName;
        $saved = $isUploadedFile && $uploadedTmpPath !== null
            ? @move_uploaded_file($uploadedTmpPath, $destPath)
            : (@file_put_contents($destPath, $binaryData) !== false);

        if (!$saved) {
            sendJsonError(500, 'Failed to write image to server storage', 'UPLOAD_WRITE_FAILED');
        }

        $publicUrl = buildPublicUploadUrl($folder, $safeFileName);
        echo json_encode([
            'ok' => true,
            'url' => $publicUrl,
            'path' => "uploads/{$folder}/{$safeFileName}",
            'folder' => $folder,
            'mime' => $detectedMime,
            'size' => strlen($binaryData),
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN SETTINGS (Get: Public / Save: Protected)
    // ----------------------------------------------------
    if ($action === 'admin_settings') {
        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            $adminClaims = requireAdminAuth($pdo);
            $rawSettings = $body['settings'] ?? $body;
            if (!is_array($rawSettings)) {
                sendJsonError(400, 'Invalid settings payload', 'INVALID_PAYLOAD');
            }
            $current = getPlatformSettings($pdo);
            $normalized = normalizePlatformSettingsPayload($rawSettings, $current);
            $stmt = $pdo->prepare("
                INSERT INTO btk_platform_settings (id, data_json)
                VALUES ('global_settings', :data_json)
                ON DUPLICATE KEY UPDATE data_json = VALUES(data_json)
            ");
            $stmt->execute([':data_json' => json_encode($normalized, JSON_UNESCAPED_UNICODE)]);
            echo json_encode(['ok' => true, 'settings' => $normalized]);
            exit;
        } else {
            echo json_encode(['ok' => true, 'settings' => getPlatformSettings($pdo)]);
            exit;
        }
    }

    // ----------------------------------------------------
    // ACTION: ADMIN CATEGORIES & PROMOTIONS PERSISTENCE
    // ----------------------------------------------------
    if ($action === 'admin_save_category') {
        $adminClaims = requireAdminAuth($pdo);
        $cat = $body['category'] ?? $body;
        if (!is_array($cat)) {
            sendJsonError(400, 'Invalid category payload', 'INVALID_PAYLOAD');
        }
        $catId = trim((string)($cat['id'] ?? ''));
        $name = trim((string)($cat['name'] ?? ''));
        if ($catId === '') {
            $catId = 'CAT-' . (int)(microtime(true) * 1000);
        }
        if ($name === '') {
            sendJsonError(400, 'Category name is required', 'MISSING_FIELDS');
        }
        $isEnabled = isset($cat['is_enabled'])
            ? (bool)$cat['is_enabled']
            : (isset($cat['isEnabled']) ? (bool)$cat['isEnabled'] : true);
        $displayOrder = (int)($cat['display_order'] ?? $cat['displayOrder'] ?? 0);
        $cleanCat = [
            'id' => $catId,
            'name' => $name,
            'icon_name' => trim((string)($cat['icon_name'] ?? $cat['iconName'] ?? 'store')),
            'display_order' => $displayOrder,
            'is_enabled' => $isEnabled,
            'product_count' => (int)($cat['product_count'] ?? $cat['productCount'] ?? 0),
        ];
        $stmtCat = $pdo->prepare("
            INSERT INTO btk_categories (id, display_order, is_enabled, data_json)
            VALUES (:id, :display_order, :is_enabled, :data_json)
            ON DUPLICATE KEY UPDATE
                display_order = VALUES(display_order),
                is_enabled = VALUES(is_enabled),
                data_json = VALUES(data_json)
        ");
        $stmtCat->execute([
            ':id' => $catId,
            ':display_order' => $displayOrder,
            ':is_enabled' => $isEnabled ? 1 : 0,
            ':data_json' => json_encode($cleanCat, JSON_UNESCAPED_UNICODE),
        ]);
        echo json_encode(['ok' => true, 'category' => $cleanCat]);
        exit;
    }

    if ($action === 'admin_delete_category') {
        $adminClaims = requireAdminAuth($pdo);
        $catId = trim((string)($body['id'] ?? $_GET['id'] ?? ''));
        if ($catId === '') {
            sendJsonError(400, 'Missing category id', 'MISSING_FIELDS');
        }
        $stmtDel = $pdo->prepare("DELETE FROM btk_categories WHERE id = :id");
        $stmtDel->execute([':id' => $catId]);
        echo json_encode(['ok' => true, 'id' => $catId]);
        exit;
    }

    if ($action === 'admin_save_promotion') {
        $adminClaims = requireAdminAuth($pdo);
        $prom = $body['promotion'] ?? $body;
        if (!is_array($prom)) {
            sendJsonError(400, 'Invalid promotion payload', 'INVALID_PAYLOAD');
        }
        $promId = trim((string)($prom['id'] ?? ''));
        $title = trim((string)($prom['title'] ?? ''));
        if ($promId === '') {
            $promId = 'PROM-' . (int)(microtime(true) * 1000);
        }
        if ($title === '') {
            sendJsonError(400, 'Promotion title is required', 'MISSING_FIELDS');
        }
        $isActive = isset($prom['is_active'])
            ? (bool)$prom['is_active']
            : (isset($prom['isActive']) ? (bool)$prom['isActive'] : true);
        $cleanProm = [
            'id' => $promId,
            'title' => $title,
            'store_name' => trim((string)($prom['store_name'] ?? $prom['storeName'] ?? 'All Batkhela Stores')),
            'discount_banner_text' => trim((string)($prom['discount_banner_text'] ?? $prom['discountBannerText'] ?? '')),
            'start_date' => trim((string)($prom['start_date'] ?? $prom['startDate'] ?? gmdate('c'))),
            'end_date' => trim((string)($prom['end_date'] ?? $prom['endDate'] ?? gmdate('c', time() + 7 * 86400))),
            'is_active' => $isActive,
        ];
        $stmtProm = $pdo->prepare("
            INSERT INTO btk_promotions (id, is_active, data_json)
            VALUES (:id, :is_active, :data_json)
            ON DUPLICATE KEY UPDATE
                is_active = VALUES(is_active),
                data_json = VALUES(data_json)
        ");
        $stmtProm->execute([
            ':id' => $promId,
            ':is_active' => $isActive ? 1 : 0,
            ':data_json' => json_encode($cleanProm, JSON_UNESCAPED_UNICODE),
        ]);
        echo json_encode(['ok' => true, 'promotion' => $cleanProm]);
        exit;
    }

    if ($action === 'admin_delete_promotion') {
        $adminClaims = requireAdminAuth($pdo);
        $promId = trim((string)($body['id'] ?? $_GET['id'] ?? ''));
        if ($promId === '') {
            sendJsonError(400, 'Missing promotion id', 'MISSING_FIELDS');
        }
        $stmtDel = $pdo->prepare("DELETE FROM btk_promotions WHERE id = :id");
        $stmtDel->execute([':id' => $promId]);
        echo json_encode(['ok' => true, 'id' => $promId]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN DELETE STORE (Super Admin Only — Permanent Cleanup)
    // ----------------------------------------------------
    if ($action === 'admin_delete_store') {
        $adminClaims = requireAdminAuth($pdo);
        $callerAdminId = (string)($adminClaims['user_id'] ?? '');
        $storeId = trim((string)($body['store_id'] ?? $body['id'] ?? $_GET['store_id'] ?? $_GET['id'] ?? ''));
        $explicitUserId = trim((string)($body['user_id'] ?? ''));
        $deleteOwnerUser = !isset($body['delete_owner_user']) || (bool)$body['delete_owner_user'];

        if ($storeId === '' && $explicitUserId === '') {
            sendJsonError(400, 'Missing store_id or user_id', 'MISSING_FIELDS');
        }

        $pdo->beginTransaction();
        try {
            $resolvedStoreId = $storeId;
            $resolvedOwnerUserId = $explicitUserId;
            $storeData = null;

            if ($resolvedStoreId !== '') {
                $stmtS = $pdo->prepare("SELECT id, data_json FROM btk_stores WHERE id = :sid LIMIT 1 FOR UPDATE");
                $stmtS->execute([':sid' => $resolvedStoreId]);
                $sRow = $stmtS->fetch();
                if ($sRow) {
                    $decodedS = json_decode($sRow['data_json'], true);
                    if (is_array($decodedS)) {
                        $storeData = $decodedS;
                        if ($resolvedOwnerUserId === '') {
                            $resolvedOwnerUserId = trim((string)($decodedS['owner_user_id'] ?? $decodedS['user_id'] ?? ''));
                        }
                    }
                }
            }

            // Collect ALL owner vendor accounts linked to this store_id or phone so zero orphan rows remain
            $ownerUserIdsToDelete = [];
            if ($resolvedOwnerUserId !== '') {
                $ownerUserIdsToDelete[] = $resolvedOwnerUserId;
            }
            if ($resolvedStoreId !== '') {
                $hintPhone = is_array($storeData) ? normalizePhone($storeData['phone'] ?? '') : '';
                $vendorUsers = $pdo->query("SELECT id, phone, role, data_json FROM btk_users WHERE role = 'vendor' FOR UPDATE")->fetchAll();
                foreach ($vendorUsers as $vu) {
                    $vuData = json_decode($vu['data_json'], true);
                    if (!is_array($vuData)) {
                        $vuData = [];
                    }
                    $vuSid = trim((string)($vuData['store_id'] ?? ''));
                    $vuPhone = normalizePhone($vu['phone'] ?? $vuData['phone'] ?? '');
                    if ($vuSid === $resolvedStoreId || ($hintPhone !== '' && $vuPhone === $hintPhone)) {
                        $vuId = (string)$vu['id'];
                        if (!in_array($vuId, $ownerUserIdsToDelete, true)) {
                            $ownerUserIdsToDelete[] = $vuId;
                        }
                        if ($resolvedOwnerUserId === '') {
                            $resolvedOwnerUserId = $vuId;
                        }
                    }
                }
            }

            // Fallback: resolve store_id from vendor user row if only user_id was provided
            if ($resolvedStoreId === '' && $resolvedOwnerUserId !== '') {
                $stmtU = $pdo->prepare("SELECT id, role, data_json FROM btk_users WHERE id = :uid LIMIT 1 FOR UPDATE");
                $stmtU->execute([':uid' => $resolvedOwnerUserId]);
                $uRow = $stmtU->fetch();
                if ($uRow) {
                    $uData = json_decode($uRow['data_json'], true);
                    if (is_array($uData) && !empty($uData['store_id'])) {
                        $resolvedStoreId = trim((string)$uData['store_id']);
                    }
                }
            }

            // Guard against deleting any admin / super_admin account, then clean all linked vendor owner rows
            $deletedUserId = null;
            $deletedUserIds = [];
            foreach ($ownerUserIdsToDelete as $candidateOwnerId) {
                $stmtOwner = $pdo->prepare("SELECT id, role FROM btk_users WHERE id = :uid LIMIT 1 FOR UPDATE");
                $stmtOwner->execute([':uid' => $candidateOwnerId]);
                $ownerRow = $stmtOwner->fetch();
                if ($ownerRow) {
                    $ownerRole = strtolower((string)($ownerRow['role'] ?? ''));
                    if (in_array($ownerRole, ['super_admin', 'admin'], true) || (string)$ownerRow['id'] === $callerAdminId) {
                        $pdo->rollBack();
                        sendJsonError(403, 'Access denied: Super Admin and Administrator accounts cannot be deleted', 'CANNOT_DELETE_ADMIN');
                    }
                    if ($deleteOwnerUser) {
                        $pdo->prepare("DELETE FROM btk_rider_telemetry WHERE id = :uid")->execute([':uid' => $candidateOwnerId]);
                        $stmtDelUser = $pdo->prepare("DELETE FROM btk_users WHERE id = :uid");
                        $stmtDelUser->execute([':uid' => $candidateOwnerId]);
                        if ($stmtDelUser->rowCount() > 0) {
                            $deletedUserIds[] = $candidateOwnerId;
                            if ($deletedUserId === null) {
                                $deletedUserId = $candidateOwnerId;
                            }
                        }
                    }
                }
            }

            $deletedProductsCount = 0;
            $deletedStore = false;
            if ($resolvedStoreId !== '') {
                $stmtDelProds = $pdo->prepare("DELETE FROM btk_products WHERE vendor_id = :sid");
                $stmtDelProds->execute([':sid' => $resolvedStoreId]);
                $deletedProductsCount = $stmtDelProds->rowCount();

                $stmtDelTel = $pdo->prepare("DELETE FROM btk_rider_telemetry WHERE id = :sid");
                $stmtDelTel->execute([':sid' => $resolvedStoreId]);

                // Reassign any riders dedicated to this deleted store back to platform pool ('ALL')
                $stmtAssignedRiders = $pdo->prepare("SELECT id, data_json FROM btk_users WHERE role = 'rider' AND assigned_store_id = :sid FOR UPDATE");
                $stmtAssignedRiders->execute([':sid' => $resolvedStoreId]);
                foreach ($stmtAssignedRiders->fetchAll() as $rr) {
                    $rData = json_decode($rr['data_json'], true);
                    if (!is_array($rData)) {
                        $rData = [];
                    }
                    $rData['assigned_store_id'] = 'ALL';
                    $rData['assigned_store_name'] = 'All Vendors';
                    $rData['updated_at'] = gmdate('c');
                    $pdo->prepare("UPDATE btk_users SET assigned_store_id = 'ALL', data_json = :dj WHERE id = :id")
                        ->execute([
                            ':dj' => json_encode($rData, JSON_UNESCAPED_UNICODE),
                            ':id' => (string)$rr['id'],
                        ]);
                }

                $stmtDelStore = $pdo->prepare("DELETE FROM btk_stores WHERE id = :sid");
                $stmtDelStore->execute([':sid' => $resolvedStoreId]);
                $deletedStore = $stmtDelStore->rowCount() > 0;
            }

            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }

        echo json_encode([
            'ok' => true,
            'deleted_store_id' => $resolvedStoreId !== '' ? $resolvedStoreId : null,
            'store_deleted' => $deletedStore,
            'deleted_user_id' => $deletedUserId,
            'deleted_products_count' => $deletedProductsCount,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: ADMIN DELETE RIDER / USER (Super Admin Only — Blocks Admin Deletion)
    // ----------------------------------------------------
    if ($action === 'admin_delete_rider' || $action === 'admin_delete_user') {
        $adminClaims = requireAdminAuth($pdo);
        $callerAdminId = (string)($adminClaims['user_id'] ?? '');
        $targetUserId = trim((string)($body['user_id'] ?? $body['rider_id'] ?? $body['id'] ?? $_GET['user_id'] ?? $_GET['id'] ?? ''));

        if ($targetUserId === '') {
            sendJsonError(400, 'Missing user_id or rider_id', 'MISSING_FIELDS');
        }
        if ($targetUserId === $callerAdminId) {
            sendJsonError(403, 'Access denied: Cannot delete the currently authenticated Super Admin account', 'CANNOT_DELETE_ADMIN');
        }

        $pdo->beginTransaction();
        try {
            $stmtU = $pdo->prepare("SELECT id, role, data_json FROM btk_users WHERE id = :id LIMIT 1 FOR UPDATE");
            $stmtU->execute([':id' => $targetUserId]);
            $uRow = $stmtU->fetch();
            if (!$uRow) {
                $pdo->rollBack();
                sendJsonError(404, 'User account not found', 'USER_NOT_FOUND');
            }

            $targetRole = strtolower((string)($uRow['role'] ?? ''));
            if (in_array($targetRole, ['super_admin', 'admin'], true)) {
                $pdo->rollBack();
                sendJsonError(403, 'Access denied: Super Admin and Administrator accounts cannot be deleted', 'CANNOT_DELETE_ADMIN');
            }
            if ($action === 'admin_delete_rider' && $targetRole !== 'rider') {
                $pdo->rollBack();
                sendJsonError(400, 'Target account is not a rider', 'NOT_A_RIDER');
            }

            $uData = json_decode($uRow['data_json'], true);
            if (!is_array($uData)) {
                $uData = [];
            }

            $deletedStoreId = null;
            $deletedProductsCount = 0;
            if ($targetRole === 'vendor') {
                $linkedStoreId = trim((string)($uData['store_id'] ?? ''));
                if ($linkedStoreId !== '') {
                    $stmtDelProds = $pdo->prepare("DELETE FROM btk_products WHERE vendor_id = :sid");
                    $stmtDelProds->execute([':sid' => $linkedStoreId]);
                    $deletedProductsCount = $stmtDelProds->rowCount();

                    $pdo->prepare("DELETE FROM btk_rider_telemetry WHERE id = :sid")->execute([':sid' => $linkedStoreId]);
                    $pdo->prepare("DELETE FROM btk_stores WHERE id = :sid")->execute([':sid' => $linkedStoreId]);
                    $deletedStoreId = $linkedStoreId;
                }
            }

            $pdo->prepare("DELETE FROM btk_rider_telemetry WHERE id = :uid")->execute([':uid' => $targetUserId]);
            $pdo->prepare("DELETE FROM btk_users WHERE id = :uid")->execute([':uid' => $targetUserId]);

            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }

        echo json_encode([
            'ok' => true,
            'deleted_user_id' => $targetUserId,
            'role' => $targetRole,
            'deleted_store_id' => $deletedStoreId,
            'deleted_products_count' => $deletedProductsCount,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: SEED (Demo Business Entity Seeding Permanently Disabled in Production)
    // ----------------------------------------------------
    if ($action === 'seed') {
        $adminClaims = requireAdminAuth($pdo);

        // Production safety lock: NEVER allow seeding fake demo stores, riders, products, orders, or promotions
        $hasBlockedEntities = !empty($body['stores'])
            || !empty($body['products'])
            || !empty($body['orders'])
            || !empty($body['users'])
            || !empty($body['riders'])
            || !empty($body['promotions']);
        if ($hasBlockedEntities) {
            sendJsonError(
                403,
                'Demo seeding of stores, riders, products, orders, and promotions is permanently disabled.',
                'DEMO_SEEDING_DISABLED'
            );
        }

        // Only allow structural marketplace category bootstrap if btk_categories is currently empty
        $categories = $body['categories'] ?? [];
        $insertedCategories = 0;
        if (is_array($categories) && !empty($categories)) {
            $existingCatCount = (int)$pdo->query("SELECT COUNT(*) FROM btk_categories")->fetchColumn();
            if ($existingCatCount === 0) {
                $pdo->beginTransaction();
                $stmtCat = $pdo->prepare("
                    INSERT IGNORE INTO btk_categories (id, display_order, is_enabled, data_json)
                    VALUES (:id, :display_order, :is_enabled, :data_json)
                ");
                foreach ($categories as $idx => $c) {
                    if (is_array($c) && !empty($c['id']) && !empty($c['name'])) {
                        $stmtCat->execute([
                            ':id' => (string)$c['id'],
                            ':display_order' => (int)($c['display_order'] ?? $c['displayOrder'] ?? $idx),
                            ':is_enabled' => !isset($c['is_enabled']) || (bool)$c['is_enabled'] ? 1 : 0,
                            ':data_json' => json_encode($c, JSON_UNESCAPED_UNICODE),
                        ]);
                        $insertedCategories += $stmtCat->rowCount();
                    }
                }
                $pdo->commit();
            }
        }

        echo json_encode([
            'ok' => true,
            'message' => 'Category bootstrap check completed (demo entity seeding disabled)',
            'inserted_categories' => $insertedCategories,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: SAVE STORE (Authenticated Store Owner Vendor or Admin Only)
    // ----------------------------------------------------
    if ($action === 'save_store') {
        $claims = requireAuth($pdo, true, ['vendor', 'admin', 'super_admin']);
        $callerRole = (string)($claims['role'] ?? '');
        $callerStoreId = trim((string)($claims['store_id'] ?? ''));
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $store = $body['store'] ?? $body;
        if (!is_array($store)) {
            sendJsonError(400, 'Invalid store payload', 'INVALID_PAYLOAD');
        }
        $id = trim((string)($store['id'] ?? ''));
        if ($id === '') {
            sendJsonError(400, 'Missing store id', 'MISSING_FIELDS');
        }

        if (!$isAdmin) {
            if ($callerStoreId === '' || $callerStoreId !== $id) {
                sendJsonError(403, 'Access denied: You do not have permission to modify this store', 'FORBIDDEN');
            }
        }

        $stmtCheckStore = $pdo->prepare("SELECT lat, lng, address, delivery_radius_km, data_json FROM btk_stores WHERE id = :id LIMIT 1");
        $stmtCheckStore->execute([':id' => $id]);
        $existingStoreRow = $stmtCheckStore->fetch();
        $existingStore = $existingStoreRow ? json_decode($existingStoreRow['data_json'], true) : null;

        // Always merge with existing store JSON so partial updates (e.g. commission rate) never wipe metadata
        $mergedStore = is_array($existingStore) ? array_merge($existingStore, $store) : $store;
        $mergedStore['id'] = $id;

        if (!$isAdmin) {
            // Strictly lock admin-governed store fields so vendors cannot tamper commission, featured, sort order, or approval status
            $adminOnlyStoreKeys = [
                'status',
                'is_active',
                'isActive',
                'commission_rate',
                'commissionRate',
                'is_featured',
                'isFeatured',
                'sort_order',
                'sortOrder',
            ];
            foreach ($adminOnlyStoreKeys as $protectedKey) {
                if (is_array($existingStore) && array_key_exists($protectedKey, $existingStore)) {
                    $mergedStore[$protectedKey] = $existingStore[$protectedKey];
                } else {
                    unset($mergedStore[$protectedKey]);
                }
            }
        }

        // Validate & persist lat, lng, address, delivery_radius_km in both SQL columns and data_json
        $existingLat = $existingStoreRow ? parseValidCoord($existingStoreRow['lat'] ?? null, -90.0, 90.0) : null;
        $existingLng = $existingStoreRow ? parseValidCoord($existingStoreRow['lng'] ?? null, -180.0, 180.0) : null;
        $incomingLat = parseValidCoord($store['lat'] ?? $store['latitude'] ?? null, -90.0, 90.0);
        $incomingLng = parseValidCoord($store['lng'] ?? $store['longitude'] ?? null, -180.0, 180.0);
        $finalLat = $incomingLat ?? $existingLat ?? parseValidCoord($mergedStore['lat'] ?? $mergedStore['latitude'] ?? null, -90.0, 90.0);
        $finalLng = $incomingLng ?? $existingLng ?? parseValidCoord($mergedStore['lng'] ?? $mergedStore['longitude'] ?? null, -180.0, 180.0);
        $existingRadius = ($existingStoreRow && $existingStoreRow['delivery_radius_km'] !== null && (float)$existingStoreRow['delivery_radius_km'] > 0)
            ? (float)$existingStoreRow['delivery_radius_km']
            : 5.0;
        $finalRadius = isset($store['delivery_radius_km'])
            ? parseValidRadiusKm($store['delivery_radius_km'], $existingRadius)
            : parseValidRadiusKm($mergedStore['delivery_radius_km'] ?? $existingRadius, 5.0);
        $finalAddress = trim((string)($mergedStore['address'] ?? ($existingStoreRow['address'] ?? '')));

        $mergedStore['lat'] = $finalLat;
        $mergedStore['lng'] = $finalLng;
        $mergedStore['delivery_radius_km'] = $finalRadius;
        if ($finalAddress !== '') {
            $mergedStore['address'] = $finalAddress;
        }

        $sortOrder = (int)($mergedStore['sort_order'] ?? (is_array($existingStore) ? ($existingStore['sort_order'] ?? 99) : 99));
        $stmt = $pdo->prepare("
            INSERT INTO btk_stores (id, sort_order, lat, lng, address, delivery_radius_km, data_json)
            VALUES (:id, :sort_order, :lat, :lng, :address, :radius, :data_json)
            ON DUPLICATE KEY UPDATE
                lat = VALUES(lat),
                lng = VALUES(lng),
                address = VALUES(address),
                delivery_radius_km = VALUES(delivery_radius_km),
                data_json = VALUES(data_json)
        ");
        $stmt->execute([
            ':id' => $id,
            ':sort_order' => $sortOrder,
            ':lat' => $finalLat,
            ':lng' => $finalLng,
            ':address' => $finalAddress !== '' ? substr($finalAddress, 0, 255) : null,
            ':radius' => $finalRadius,
            ':data_json' => json_encode($mergedStore, JSON_UNESCAPED_UNICODE),
        ]);
        echo json_encode(['ok' => true, 'id' => $id, 'store' => $mergedStore]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: SAVE PRODUCT (Authenticated Store Owner Vendor or Admin Only)
    // ----------------------------------------------------
    if ($action === 'save_product') {
        $claims = requireAuth($pdo, true, ['vendor', 'admin', 'super_admin']);
        $callerRole = (string)($claims['role'] ?? '');
        $callerStoreId = trim((string)($claims['store_id'] ?? ''));
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $product = $body['product'] ?? $body;
        if (!is_array($product)) {
            sendJsonError(400, 'Invalid product payload', 'INVALID_PAYLOAD');
        }
        $id = trim((string)($product['id'] ?? ''));
        if ($id === '') {
            sendJsonError(400, 'Missing product id', 'MISSING_FIELDS');
        }

        $requestedVendorId = trim((string)($product['vendor_id'] ?? $product['store_id'] ?? ''));
        if (!$isAdmin) {
            if ($callerStoreId === '') {
                sendJsonError(403, 'Access denied: No store assigned to vendor account', 'FORBIDDEN');
            }
            if ($requestedVendorId !== '' && $requestedVendorId !== $callerStoreId) {
                sendJsonError(403, 'Access denied: Cannot create or modify product for another store', 'FORBIDDEN');
            }
            $vendorId = $callerStoreId;
            $product['vendor_id'] = $callerStoreId;
            $product['store_id'] = $callerStoreId;
        } else {
            $vendorId = $requestedVendorId !== '' ? $requestedVendorId : 'store-1';
            $product['vendor_id'] = $vendorId;
            $product['store_id'] = $vendorId;
        }

        $stmtCheckProd = $pdo->prepare("SELECT vendor_id FROM btk_products WHERE id = :id LIMIT 1");
        $stmtCheckProd->execute([':id' => $id]);
        $existingProd = $stmtCheckProd->fetch();
        if (!$isAdmin && $existingProd && (string)$existingProd['vendor_id'] !== $callerStoreId) {
            sendJsonError(403, 'Access denied: Cannot overwrite product belonging to another store', 'FORBIDDEN');
        }

        $price = isset($product['price']) ? (float)$product['price'] : 0.0;
        if ($price <= 0) {
            sendJsonError(400, 'Product price must be greater than zero', 'INVALID_PRICE');
        }
        if (isset($product['discount_price']) && $product['discount_price'] !== null) {
            $disc = (float)$product['discount_price'];
            if ($disc < 0 || $disc >= $price) {
                $product['discount_price'] = null;
            }
        }

        $stmt = $pdo->prepare("
            INSERT INTO btk_products (id, vendor_id, data_json)
            VALUES (:id, :vendor_id, :data_json)
            ON DUPLICATE KEY UPDATE vendor_id = VALUES(vendor_id), data_json = VALUES(data_json)
        ");
        $stmt->execute([
            ':id' => $id,
            ':vendor_id' => $vendorId,
            ':data_json' => json_encode($product, JSON_UNESCAPED_UNICODE),
        ]);
        echo json_encode(['ok' => true, 'id' => $id]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: DELETE PRODUCT (Authenticated Store Owner Vendor or Admin Only)
    // ----------------------------------------------------
    if ($action === 'delete_product') {
        $claims = requireAuth($pdo, true, ['vendor', 'admin', 'super_admin']);
        $callerRole = (string)($claims['role'] ?? '');
        $callerStoreId = trim((string)($claims['store_id'] ?? ''));
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $id = trim((string)($body['id'] ?? $_GET['id'] ?? ''));
        if ($id === '') {
            sendJsonError(400, 'Missing product id', 'MISSING_FIELDS');
        }

        $stmtCheck = $pdo->prepare("SELECT vendor_id FROM btk_products WHERE id = :id LIMIT 1");
        $stmtCheck->execute([':id' => $id]);
        $prod = $stmtCheck->fetch();
        if (!$prod) {
            echo json_encode(['ok' => true, 'deleted_id' => $id]);
            exit;
        }

        if (!$isAdmin) {
            if ($callerStoreId === '' || (string)$prod['vendor_id'] !== $callerStoreId) {
                sendJsonError(403, 'Access denied: You cannot delete products belonging to another vendor', 'FORBIDDEN');
            }
        }

        $stmt = $pdo->prepare("DELETE FROM btk_products WHERE id = :id");
        $stmt->execute([':id' => $id]);
        echo json_encode(['ok' => true, 'deleted_id' => $id]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: PLACE ORDER (Customer/Admin JWT Required; Server-Authoritative Totals)
    // ----------------------------------------------------
    if ($action === 'place_order') {
        $claims = requireAuth($pdo, true, ['customer', 'admin', 'super_admin']);
        $order = $body['order'] ?? $body;
        if (!is_array($order)) {
            sendJsonError(400, 'Invalid order payload', 'INVALID_PAYLOAD');
        }

        $id = trim((string)($order['id'] ?? ''));
        if ($id === '') {
            $id = 'ord-' . (int)(microtime(true) * 1000) . '-' . random_int(100, 999);
        }

        // Prevent overwriting an existing order id
        $stmtExistsOrd = $pdo->prepare("SELECT id FROM btk_orders WHERE id = :id LIMIT 1");
        $stmtExistsOrd->execute([':id' => $id]);
        if ($stmtExistsOrd->fetch()) {
            sendJsonError(409, 'Order with this identifier already exists', 'ORDER_ALREADY_EXISTS');
        }

        $vendorId = trim((string)($order['vendor_id'] ?? ''));
        if ($vendorId === '') {
            sendJsonError(400, 'Missing vendor_id', 'MISSING_FIELDS');
        }

        // Verify vendor store exists and is approved/open
        $stmtStore = $pdo->prepare("SELECT lat, lng, delivery_radius_km, data_json FROM btk_stores WHERE id = :vid LIMIT 1");
        $stmtStore->execute([':vid' => $vendorId]);
        $storeRow = $stmtStore->fetch();
        if (!$storeRow) {
            sendJsonError(404, 'Selected store was not found', 'STORE_NOT_FOUND');
        }
        $storeData = json_decode($storeRow['data_json'], true);
        if (!is_array($storeData)) {
            sendJsonError(400, 'Invalid store record', 'INVALID_STORE');
        }
        $storeStatus = strtolower((string)($storeData['status'] ?? 'approved'));
        $storeIsActive = !isset($storeData['is_active']) || (bool)$storeData['is_active'];
        $storeIsOpen = !isset($storeData['is_open']) || (bool)$storeData['is_open'];
        if (!$storeIsActive || in_array($storeStatus, ['pending', 'rejected', 'suspended'], true)) {
            sendJsonError(400, 'Selected store is not active', 'STORE_INACTIVE');
        }
        if (!$storeIsOpen) {
            sendJsonError(400, 'Selected store is currently closed', 'STORE_CLOSED');
        }

        $rawItems = $order['items'] ?? null;
        if (!is_array($rawItems) || count($rawItems) === 0) {
            sendJsonError(400, 'Order must contain at least one item', 'EMPTY_ORDER_ITEMS');
        }

        $deliveryAddress = trim((string)($order['delivery_address'] ?? ''));
        if ($deliveryAddress === '') {
            sendJsonError(400, 'Delivery address is required', 'MISSING_DELIVERY_ADDRESS');
        }

        // Load authoritative product catalog for this vendor
        $stmtProds = $pdo->prepare("SELECT id, data_json FROM btk_products WHERE vendor_id = :vid");
        $stmtProds->execute([':vid' => $vendorId]);
        $prodRows = $stmtProds->fetchAll();
        $catalogMap = [];
        foreach ($prodRows as $pr) {
            $decodedProd = json_decode($pr['data_json'], true);
            if (is_array($decodedProd)) {
                $catalogMap[(string)$pr['id']] = $decodedProd;
            }
        }

        $verifiedItems = [];
        $serverSubtotal = 0.0;
        foreach ($rawItems as $idx => $rawItem) {
            if (!is_array($rawItem)) {
                sendJsonError(400, 'Malformed order item', 'INVALID_ORDER_ITEM');
            }
            $pid = trim((string)($rawItem['product_id'] ?? ''));
            $qty = isset($rawItem['quantity']) ? (int)$rawItem['quantity'] : 0;
            if ($pid === '' || $qty <= 0 || !isset($catalogMap[$pid])) {
                sendJsonError(422, 'Order contains invalid or mismatched vendor product', 'INVALID_ORDER_ITEM');
            }
            $dbProd = $catalogMap[$pid];
            if (isset($dbProd['is_available']) && !$dbProd['is_available']) {
                sendJsonError(422, 'One or more selected products are currently out of stock', 'PRODUCT_UNAVAILABLE');
            }
            $regPrice = (float)($dbProd['price'] ?? 0.0);
            $discPrice = isset($dbProd['discount_price']) && $dbProd['discount_price'] !== null
                ? (float)$dbProd['discount_price']
                : null;
            $unitPrice = ($discPrice !== null && $discPrice > 0.0 && $discPrice < $regPrice) ? $discPrice : $regPrice;
            $lineTotal = round($unitPrice * $qty, 2);
            $serverSubtotal += $lineTotal;

            $verifiedItems[] = [
                'id' => trim((string)($rawItem['id'] ?? ("item-{$id}-{$idx}"))),
                'order_id' => $id,
                'product_id' => $pid,
                'product_name' => (string)($dbProd['name'] ?? 'Product'),
                'unit_price' => round($unitPrice, 2),
                'quantity' => $qty,
                'total_price' => $lineTotal,
            ];
        }

        $serverSubtotal = round($serverSubtotal, 2);
        $settings = getPlatformSettings($pdo);
        $deliveryLat = parseValidCoord($order['delivery_lat'] ?? null, -90.0, 90.0);
        $deliveryLng = parseValidCoord($order['delivery_lng'] ?? null, -180.0, 180.0);
        $resolvedStoreLat = parseValidCoord($storeRow['lat'] ?? null, -90.0, 90.0)
            ?? parseValidCoord($storeData['lat'] ?? $storeData['latitude'] ?? null, -90.0, 90.0);
        $resolvedStoreLng = parseValidCoord($storeRow['lng'] ?? null, -180.0, 180.0)
            ?? parseValidCoord($storeData['lng'] ?? $storeData['longitude'] ?? null, -180.0, 180.0);
        $storeRadiusKm = parseValidRadiusKm(
            ($storeRow['delivery_radius_km'] !== null && (float)$storeRow['delivery_radius_km'] > 0)
                ? $storeRow['delivery_radius_km']
                : ($storeData['delivery_radius_km'] ?? 5.0),
            5.0
        );
        $storeLat = $resolvedStoreLat ?? 34.6186;
        $storeLng = $resolvedStoreLng ?? 71.9723;

        $distanceKm = ($deliveryLat !== null && $deliveryLng !== null)
            ? haversineDistanceKm($storeLat, $storeLng, $deliveryLat, $deliveryLng)
            : null;
        if ($distanceKm !== null && $resolvedStoreLat !== null && $resolvedStoreLng !== null && $distanceKm > $storeRadiusKm) {
            $radiusLabel = rtrim(rtrim(number_format($storeRadiusKm, 1, '.', ''), '0'), '.');
            sendJsonError(
                422,
                "Your delivery location is outside this store's delivery radius ({$radiusLabel} km).",
                'OUT_OF_DELIVERY_RANGE'
            );
        }
        $serverDeliveryFee = calculateDeliveryFee($serverSubtotal, $settings, $distanceKm);
        $serverPlatformFee = round((float)($settings['platformFee'] ?? 20.0), 2);
        $serverTotalAmount = round($serverSubtotal + $serverDeliveryFee + $serverPlatformFee, 2);

        $orderNumber = (int)($order['order_number'] ?? random_int(1000, 9999));
        $paymentMethod = strtolower(trim((string)($order['payment_method'] ?? '')));
        if (!in_array($paymentMethod, ['jazzcash', 'easypaisa'], true)) {
            sendJsonError(
                422,
                'Only JazzCash or EasyPaisa digital payments are accepted. Cash on Delivery is disabled.',
                'INVALID_PAYMENT_METHOD'
            );
        }

        $paymentTid = trim((string)($order['payment_tid'] ?? ''));
        $paymentProofUrl = trim((string)($order['payment_proof_url'] ?? ''));
        if (strlen($paymentTid) < 4 || strlen($paymentTid) > 64) {
            sendJsonError(422, 'Valid Transaction ID (TID) is required for JazzCash/EasyPaisa payments', 'MISSING_PAYMENT_TID');
        }
        if ($paymentProofUrl === '' || !filter_var($paymentProofUrl, FILTER_VALIDATE_URL)) {
            sendJsonError(422, 'Uploaded payment proof screenshot URL is required', 'MISSING_PAYMENT_PROOF');
        }
        $parsedProof = parse_url($paymentProofUrl);
        $proofScheme = strtolower((string)($parsedProof['scheme'] ?? ''));
        $proofHost = strtolower((string)($parsedProof['host'] ?? ''));
        $proofPath = (string)($parsedProof['path'] ?? '');
        $allowedProofHosts = ['batkhela.zeelman.online'];
        if (isLocalEnvironment()) {
            $allowedProofHosts[] = 'localhost';
            $allowedProofHosts[] = '127.0.0.1';
        }
        $isTrustedProofScheme = ($proofScheme === 'https') || (isLocalEnvironment() && $proofScheme === 'http');
        $isTrustedProofHost = in_array($proofHost, $allowedProofHosts, true);
        $isTrustedProofPath = strpos($proofPath, '/api/uploads/') === 0 && strpos($proofPath, '..') === false;
        if (!$isTrustedProofScheme || !$isTrustedProofHost || !$isTrustedProofPath) {
            sendJsonError(
                422,
                'Payment proof screenshot must be uploaded via Parsalpanda secure uploads.',
                'INVALID_PAYMENT_PROOF_URL'
            );
        }

        // Bind customer identity and pricing strictly from server state
        $verifiedOrder = [
            'id' => $id,
            'order_number' => $orderNumber,
            'customer_id' => (string)$claims['user_id'],
            'customer_phone' => (string)($claims['phone'] ?? ''),
            'vendor_id' => $vendorId,
            'subtotal' => $serverSubtotal,
            'delivery_fee' => $serverDeliveryFee,
            'platform_fee' => $serverPlatformFee,
            'total_amount' => $serverTotalAmount,
            'distance_km' => $distanceKm,
            'status' => 'placed',
            'payment_method' => $paymentMethod,
            'payment_status' => 'pending_verification',
            'payment_tid' => $paymentTid,
            'payment_proof_url' => $paymentProofUrl,
            'delivery_address' => $deliveryAddress,
            'delivery_lat' => $deliveryLat,
            'delivery_lng' => $deliveryLng,
            'rider_lat' => null,
            'rider_lng' => null,
            'rider_heading' => null,
            'assigned_rider_id' => null,
            'assigned_rider_name' => null,
            'delivery_assignment_type' => null,
            'customer_notes' => isset($order['customer_notes']) && trim((string)$order['customer_notes']) !== ''
                ? trim((string)$order['customer_notes'])
                : null,
            'items' => $verifiedItems,
            'created_at' => gmdate('c'),
            'updated_at' => gmdate('c'),
        ];

        $stmt = $pdo->prepare("
            INSERT INTO btk_orders (id, order_number, vendor_id, status, data_json)
            VALUES (:id, :order_number, :vendor_id, :status, :data_json)
        ");
        $stmt->execute([
            ':id' => $id,
            ':order_number' => $orderNumber,
            ':vendor_id' => $vendorId,
            ':status' => 'placed',
            ':data_json' => json_encode($verifiedOrder, JSON_UNESCAPED_UNICODE),
        ]);
        echo json_encode(['ok' => true, 'id' => $id, 'order' => $verifiedOrder]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: UPDATE ORDER STATUS / ASSIGN RIDER (RBAC + Atomic Rider Claim + Consistent Statuses)
    // ----------------------------------------------------
    if ($action === 'update_order_status' || $action === 'assign_rider') {
        $claims = requireAuth($pdo, true);
        $callerRole = (string)($claims['role'] ?? '');
        $callerId = (string)$claims['user_id'];
        $callerStoreId = trim((string)($claims['store_id'] ?? ''));
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $id = trim((string)($body['id'] ?? $body['order_id'] ?? ''));
        $rawStatusInput = trim((string)($body['status'] ?? ''));
        if ($action === 'assign_rider' && $rawStatusInput === '') {
            $reqAssignTypeHint = trim((string)($body['delivery_assignment_type'] ?? 'rider'));
            $rawStatusInput = ($reqAssignTypeHint === 'vendor_self') ? 'out_for_delivery' : 'ready_for_pickup';
        }
        $status = normalizeOrderStatus($rawStatusInput);
        if ($id === '' || $status === '') {
            sendJsonError(400, 'Missing or invalid order id or status', 'INVALID_STATUS');
        }

        $pdo->beginTransaction();
        $stmtGet = $pdo->prepare("SELECT data_json, vendor_id, status FROM btk_orders WHERE id = :id LIMIT 1 FOR UPDATE");
        $stmtGet->execute([':id' => $id]);
        $row = $stmtGet->fetch();
        if (!$row) {
            $pdo->rollBack();
            sendJsonError(404, 'Order not found', 'ORDER_NOT_FOUND');
        }

        $orderData = json_decode($row['data_json'], true);
        if (!is_array($orderData)) {
            $orderData = ['id' => $id];
        }
        $rawCurrent = (string)($orderData['status'] ?? $row['status'] ?? 'placed');
        $currentStatus = normalizeOrderStatus($rawCurrent) ?: 'placed';
        $orderVendorId = (string)($orderData['vendor_id'] ?? $row['vendor_id'] ?? '');
        $orderCustomerId = (string)($orderData['customer_id'] ?? '');
        $currentAssignedRiderId = trim((string)($orderData['assigned_rider_id'] ?? $orderData['rider_id'] ?? ''));
        $currentAssignType = trim((string)($orderData['delivery_assignment_type'] ?? ''));

        $reqRiderId = trim((string)($body['assigned_rider_id'] ?? $body['rider_id'] ?? ''));
        $reqRiderName = trim((string)($body['assigned_rider_name'] ?? $body['rider_name'] ?? ''));
        $reqRiderPhone = trim((string)($body['rider_phone'] ?? ''));
        $reqAssignType = trim((string)($body['delivery_assignment_type'] ?? ''));

        if (!$isAdmin) {
            if ($currentStatus === 'delivered' || $currentStatus === 'cancelled') {
                $pdo->rollBack();
                sendJsonError(400, "Cannot change status of an order that is already {$currentStatus}", 'ORDER_TERMINAL_STATE');
            }

            if ($callerRole === 'vendor') {
                if ($callerStoreId === '' || $orderVendorId !== $callerStoreId) {
                    $pdo->rollBack();
                    sendJsonError(403, 'Access denied: Order does not belong to your store', 'FORBIDDEN');
                }
                $allowedVendorMap = [
                    'placed' => ['accepted', 'cancelled'],
                    'accepted' => ['preparing', 'ready_for_pickup', 'out_for_delivery', 'cancelled'],
                    'preparing' => ['ready_for_pickup', 'out_for_delivery', 'cancelled'],
                    'ready_for_pickup' => ['ready_for_pickup', 'out_for_delivery', 'cancelled'],
                    'out_for_delivery' => $currentAssignType === 'vendor_self' ? ['out_for_delivery', 'delivered'] : [],
                ];
                $allowedTargets = $allowedVendorMap[$currentStatus] ?? [];
                if (!in_array($status, $allowedTargets, true)) {
                    $pdo->rollBack();
                    sendJsonError(400, "Vendor cannot transition order from '{$currentStatus}' to '{$status}'", 'INVALID_STATUS_TRANSITION');
                }

                if ($status === 'out_for_delivery' || $reqAssignType === 'vendor_self') {
                    $orderData['assigned_rider_id'] = $callerStoreId;
                    $orderData['rider_id'] = $callerStoreId;
                    if ($reqRiderName !== '') {
                        $orderData['assigned_rider_name'] = $reqRiderName;
                        $orderData['rider_name'] = $reqRiderName;
                    }
                    $orderData['delivery_assignment_type'] = 'vendor_self';
                    $orderData['assigned_at'] = gmdate('c');
                } elseif ($reqRiderId !== '' || $reqAssignType === 'rider' || $action === 'assign_rider') {
                    $resolvedRiderName = $reqRiderName;
                    $resolvedRiderPhone = $reqRiderPhone;
                    if ($reqRiderId !== '' && $reqRiderId !== 'broadcast') {
                        $stmtFindRider = $pdo->prepare("SELECT id, phone, full_name, role, status FROM btk_users WHERE id = :rid LIMIT 1");
                        $stmtFindRider->execute([':rid' => $reqRiderId]);
                        $riderRow = $stmtFindRider->fetch();
                        if (!$riderRow) {
                            $pdo->rollBack();
                            sendJsonError(404, 'Selected rider account was not found', 'RIDER_NOT_FOUND');
                        }
                        if (strtolower((string)$riderRow['role']) !== 'rider') {
                            $pdo->rollBack();
                            sendJsonError(422, 'Selected account is not a registered rider', 'INVALID_RIDER');
                        }
                        $rStatus = strtolower((string)($riderRow['status'] ?? 'pending'));
                        if (!in_array($rStatus, ['approved', 'active'], true)) {
                            $pdo->rollBack();
                            sendJsonError(422, 'Selected rider is not approved yet', 'RIDER_NOT_APPROVED');
                        }
                        if ($resolvedRiderName === '') {
                            $resolvedRiderName = (string)$riderRow['full_name'];
                        }
                        if ($resolvedRiderPhone === '' && !empty($riderRow['phone'])) {
                            $resolvedRiderPhone = (string)$riderRow['phone'];
                        }
                    }
                    if ($reqRiderId !== '') {
                        $orderData['assigned_rider_id'] = $reqRiderId;
                        $orderData['rider_id'] = $reqRiderId;
                    }
                    if ($resolvedRiderName !== '') {
                        $orderData['assigned_rider_name'] = $resolvedRiderName;
                        $orderData['rider_name'] = $resolvedRiderName;
                    }
                    if ($resolvedRiderPhone !== '') {
                        $orderData['rider_phone'] = $resolvedRiderPhone;
                    }
                    $orderData['delivery_assignment_type'] = $reqAssignType !== '' ? $reqAssignType : 'rider';
                    $orderData['assigned_at'] = gmdate('c');
                }
            } elseif ($callerRole === 'rider') {
                $isAssignedToCaller = ($currentAssignedRiderId === $callerId);
                $isAtomicClaim = ($currentStatus === 'ready_for_pickup' && ($currentAssignedRiderId === '' || $currentAssignedRiderId === 'broadcast') && in_array($status, ['ready_for_pickup', 'out_for_delivery'], true));

                if (!$isAssignedToCaller && !$isAtomicClaim) {
                    $pdo->rollBack();
                    sendJsonError(403, 'Access denied: Order is either claimed by another rider or not ready for pickup', 'FORBIDDEN');
                }

                $allowedRiderMap = [
                    'ready_for_pickup' => ['ready_for_pickup', 'out_for_delivery'],
                    'out_for_delivery' => ['delivered'],
                ];
                $allowedTargets = $allowedRiderMap[$currentStatus] ?? [];
                if (!in_array($status, $allowedTargets, true)) {
                    $pdo->rollBack();
                    sendJsonError(400, "Rider cannot transition order from '{$currentStatus}' to '{$status}'", 'INVALID_STATUS_TRANSITION');
                }

                if ($isAtomicClaim) {
                    $orderData['assigned_rider_id'] = $callerId;
                    $orderData['rider_id'] = $callerId;
                    $riderDisplayName = (string)($claims['name'] ?? 'Parsalpanda Rider');
                    $orderData['assigned_rider_name'] = $riderDisplayName;
                    $orderData['rider_name'] = $riderDisplayName;
                    if (!empty($claims['phone'])) {
                        $orderData['rider_phone'] = (string)$claims['phone'];
                    }
                    $orderData['delivery_assignment_type'] = 'rider';
                    $orderData['assigned_at'] = gmdate('c');
                }
                if ($status === 'delivered') {
                    if (isset($body['proof_type'])) $orderData['proof_type'] = (string)$body['proof_type'];
                    if (isset($body['proof_photo_url'])) $orderData['proof_photo_url'] = (string)$body['proof_photo_url'];
                    $curPayStatus = (string)($orderData['payment_status'] ?? '');
                    if ($curPayStatus === '' || $curPayStatus === 'pending') {
                        $orderData['payment_status'] = 'verified';
                    }
                }
            } elseif ($callerRole === 'customer') {
                if ($orderCustomerId !== $callerId || $currentStatus !== 'placed' || $status !== 'cancelled') {
                    $pdo->rollBack();
                    sendJsonError(403, 'Access denied: Customer can only cancel their own placed orders', 'FORBIDDEN');
                }
            } else {
                $pdo->rollBack();
                sendJsonError(403, 'Access denied for current role', 'FORBIDDEN');
            }
        } else {
            // Admin full assignment/transition override
            if ($reqRiderId !== '') {
                $orderData['assigned_rider_id'] = $reqRiderId;
                $orderData['rider_id'] = $reqRiderId;
                $orderData['assigned_at'] = gmdate('c');
            }
            if ($reqRiderName !== '') {
                $orderData['assigned_rider_name'] = $reqRiderName;
                $orderData['rider_name'] = $reqRiderName;
            }
            if ($reqRiderPhone !== '') {
                $orderData['rider_phone'] = $reqRiderPhone;
            }
            if ($reqAssignType !== '') {
                $orderData['delivery_assignment_type'] = $reqAssignType;
            }
            if ($status === 'delivered' && empty($orderData['payment_status'])) {
                $orderData['payment_status'] = 'paid';
            }
        }

        $orderData['status'] = $status;
        if (isset($body['rider_lat'])) $orderData['rider_lat'] = (float)$body['rider_lat'];
        if (isset($body['rider_lng'])) $orderData['rider_lng'] = (float)$body['rider_lng'];
        if (isset($body['rider_heading'])) $orderData['rider_heading'] = (float)$body['rider_heading'];
        $orderData['updated_at'] = gmdate('c');

        // Row is already exclusively locked via SELECT ... FOR UPDATE above
        $stmtUpd = $pdo->prepare("
            UPDATE btk_orders
            SET status = :status, data_json = :data_json, updated_at = CURRENT_TIMESTAMP
            WHERE id = :id
        ");
        $stmtUpd->execute([
            ':status' => $status,
            ':data_json' => json_encode($orderData, JSON_UNESCAPED_UNICODE),
            ':id' => $id,
        ]);

        if (isset($body['rider_lat']) && isset($body['rider_lng'])) {
            $telemetryKey = ($callerRole === 'vendor')
                ? ($callerStoreId !== '' ? $callerStoreId : $callerId)
                : ($callerRole === 'rider' ? $callerId : ((string)($orderData['assigned_rider_id'] ?? $id)));
            $stmtR = $pdo->prepare("
                INSERT INTO btk_rider_telemetry (id, rider_lat, rider_lng, rider_heading)
                VALUES (:id, :lat, :lng, :hdg)
                ON DUPLICATE KEY UPDATE rider_lat = VALUES(rider_lat), rider_lng = VALUES(rider_lng), rider_heading = VALUES(rider_heading)
            ");
            $stmtR->execute([
                ':id' => $telemetryKey,
                ':lat' => (float)$body['rider_lat'],
                ':lng' => (float)$body['rider_lng'],
                ':hdg' => (float)($body['rider_heading'] ?? 0.0),
            ]);
            $stmtR->execute([
                ':id' => 'order:' . $id,
                ':lat' => (float)$body['rider_lat'],
                ':lng' => (float)$body['rider_lng'],
                ':hdg' => (float)($body['rider_heading'] ?? 0.0),
            ]);
        }

        $pdo->commit();
        echo json_encode(['ok' => true, 'id' => $id, 'status' => $status, 'order' => $orderData]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: VERIFY ORDER PAYMENT (Admin or Order Vendor Owner Only)
    // ----------------------------------------------------
    if ($action === 'verify_order_payment') {
        $claims = requireAuth($pdo, true, ['vendor', 'admin', 'super_admin']);
        $callerRole = (string)($claims['role'] ?? '');
        $callerId = (string)$claims['user_id'];
        $callerStoreId = (string)($claims['store_id'] ?? '');
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $id = trim((string)($body['id'] ?? $body['order_id'] ?? ''));
        $newPayStatus = strtolower(trim((string)($body['payment_status'] ?? '')));
        if ($id === '' || !in_array($newPayStatus, ['verified', 'rejected'], true)) {
            sendJsonError(400, 'Order id and valid payment_status (verified/rejected) are required', 'INVALID_PAYLOAD');
        }

        $pdo->beginTransaction();
        $stmtCur = $pdo->prepare("SELECT vendor_id, data_json FROM btk_orders WHERE id = :id LIMIT 1 FOR UPDATE");
        $stmtCur->execute([':id' => $id]);
        $row = $stmtCur->fetch();
        if (!$row) {
            $pdo->rollBack();
            sendJsonError(404, 'Order not found', 'ORDER_NOT_FOUND');
        }
        $orderData = json_decode($row['data_json'], true);
        if (!is_array($orderData)) {
            $pdo->rollBack();
            sendJsonError(500, 'Corrupted order record', 'INVALID_DATA');
        }
        $orderVendorId = (string)($orderData['vendor_id'] ?? $row['vendor_id'] ?? '');
        if (!$isAdmin && ($callerStoreId === '' || $orderVendorId !== $callerStoreId)) {
            $pdo->rollBack();
            sendJsonError(403, 'Access denied: Order does not belong to your store', 'FORBIDDEN');
        }

        $orderData['payment_status'] = $newPayStatus;
        $orderData['payment_verified_by'] = $callerId;
        $orderData['payment_verified_at'] = gmdate('c');
        if (isset($body['note']) && trim((string)$body['note']) !== '') {
            $orderData['payment_verification_note'] = trim((string)$body['note']);
        }
        $orderData['updated_at'] = gmdate('c');

        $stmtUpd = $pdo->prepare("UPDATE btk_orders SET data_json = :data_json WHERE id = :id");
        $stmtUpd->execute([
            ':data_json' => json_encode($orderData, JSON_UNESCAPED_UNICODE),
            ':id' => $id,
        ]);
        $pdo->commit();

        echo json_encode([
            'ok' => true,
            'id' => $id,
            'payment_status' => $newPayStatus,
            'order' => $orderData,
        ]);
        exit;
    }

    // ----------------------------------------------------
    // ACTION: UPDATE RIDER LOCATION (Per-Rider & Per-Order Scoped Telemetry)
    // ----------------------------------------------------
    if ($action === 'update_rider_location') {
        $claims = requireAuth($pdo, true, ['rider', 'vendor', 'admin', 'super_admin']);
        $callerRole = (string)($claims['role'] ?? '');
        $callerId = (string)$claims['user_id'];
        $callerStoreId = trim((string)($claims['store_id'] ?? ''));
        $isAdmin = in_array($callerRole, ['super_admin', 'admin'], true);

        $lat = parseValidCoord($body['rider_lat'] ?? $body['lat'] ?? null, -90.0, 90.0);
        $lng = parseValidCoord($body['rider_lng'] ?? $body['lng'] ?? null, -180.0, 180.0);
        if ($lat === null || $lng === null) {
            sendJsonError(400, 'Valid GPS latitude and longitude are required', 'INVALID_COORDINATES');
        }
        $hdg = isset($body['rider_heading']) && is_numeric($body['rider_heading']) ? (float)$body['rider_heading'] : 0.0;
        $locName = trim((string)($body['location_name'] ?? $body['area'] ?? ''));
        $orderId = trim((string)($body['order_id'] ?? ''));
        $nowIso = gmdate('c');

        $riderTelemetryId = ($callerRole === 'vendor')
            ? ($callerStoreId !== '' ? $callerStoreId : $callerId)
            : ($callerRole === 'rider' ? $callerId : trim((string)($body['rider_id'] ?? $callerId)));

        if ($orderId !== '') {
            $stmtOrd = $pdo->prepare("SELECT vendor_id, status, data_json FROM btk_orders WHERE id = :id LIMIT 1");
            $stmtOrd->execute([':id' => $orderId]);
            $ordRow = $stmtOrd->fetch();
            if (!$ordRow) {
                sendJsonError(404, 'Order not found for telemetry update', 'ORDER_NOT_FOUND');
            }
            $od = json_decode($ordRow['data_json'], true);
            if (!is_array($od)) {
                $od = [];
            }
            if (!$isAdmin) {
                if ($callerRole === 'rider' && (string)($od['assigned_rider_id'] ?? '') !== $callerId) {
                    sendJsonError(403, 'Access denied: Order is not assigned to this rider', 'FORBIDDEN');
                }
                if ($callerRole === 'vendor' && ((string)$ordRow['vendor_id'] !== $callerStoreId || (string)($od['delivery_assignment_type'] ?? '') !== 'vendor_self')) {
                    sendJsonError(403, 'Access denied: Cannot broadcast telemetry for this order', 'FORBIDDEN');
                }
            }
        }

        $stmtR = $pdo->prepare("
            INSERT INTO btk_rider_telemetry (id, rider_lat, rider_lng, rider_heading, location_name, updated_at)
            VALUES (:id, :lat, :lng, :hdg, :loc, NOW())
            ON DUPLICATE KEY UPDATE
                rider_lat = VALUES(rider_lat),
                rider_lng = VALUES(rider_lng),
                rider_heading = VALUES(rider_heading),
                location_name = COALESCE(NULLIF(VALUES(location_name), ''), location_name),
                updated_at = NOW()
        ");
        $stmtR->execute([
            ':id' => $riderTelemetryId,
            ':lat' => $lat,
            ':lng' => $lng,
            ':hdg' => $hdg,
            ':loc' => $locName !== '' ? substr($locName, 0, 255) : null,
        ]);

        // Mark broadcasting rider online atomically
        if ($callerRole === 'rider' && $callerId !== '') {
            $pdo->prepare("UPDATE btk_users SET is_online = 1 WHERE id = :id")
                ->execute([':id' => $callerId]);
        }

        if ($orderId !== '') {
            $stmtR->execute([
                ':id' => 'order:' . $orderId,
                ':lat' => $lat,
                ':lng' => $lng,
                ':hdg' => $hdg,
                ':loc' => $locName !== '' ? substr($locName, 0, 255) : null,
            ]);
            $stmtOrdUpd = $pdo->prepare("SELECT data_json FROM btk_orders WHERE id = :id LIMIT 1");
            $stmtOrdUpd->execute([':id' => $orderId]);
            $row = $stmtOrdUpd->fetch();
            if ($row) {
                $od = json_decode($row['data_json'], true);
                if (is_array($od)) {
                    $od['rider_lat'] = $lat;
                    $od['rider_lng'] = $lng;
                    $od['rider_heading'] = $hdg;
                    if ($locName !== '') {
                        $od['rider_location_name'] = substr($locName, 0, 255);
                    }
                    $od['rider_updated_at'] = $nowIso;
                    $stmtSaveOrd = $pdo->prepare("UPDATE btk_orders SET data_json = :data_json WHERE id = :id");
                    $stmtSaveOrd->execute([
                        ':data_json' => json_encode($od, JSON_UNESCAPED_UNICODE),
                        ':id' => $orderId,
                    ]);
                }
            }
        } else {
            // Update active assigned orders (ready_for_pickup & out_for_delivery) owned by THIS rider/self-delivering vendor
            $rows = $pdo->query("SELECT id, vendor_id, data_json FROM btk_orders WHERE status IN ('ready_for_pickup', 'out_for_delivery')")->fetchAll();
            $stmtSaveOrd = $pdo->prepare("UPDATE btk_orders SET data_json = :data_json WHERE id = :id");
            foreach ($rows as $r) {
                $od = json_decode($r['data_json'], true);
                if (!is_array($od)) {
                    continue;
                }
                $assignedId = (string)($od['assigned_rider_id'] ?? $od['rider_id'] ?? '');
                $matchesCaller = $isAdmin
                    || ($callerRole === 'rider' && $assignedId === $callerId)
                    || ($callerRole === 'vendor' && (string)$r['vendor_id'] === $callerStoreId && (string)($od['delivery_assignment_type'] ?? '') === 'vendor_self');
                if ($matchesCaller) {
                    $od['rider_lat'] = $lat;
                    $od['rider_lng'] = $lng;
                    $od['rider_heading'] = $hdg;
                    if ($locName !== '') {
                        $od['rider_location_name'] = substr($locName, 0, 255);
                    }
                    $od['rider_updated_at'] = $nowIso;
                    $stmtSaveOrd->execute([
                        ':data_json' => json_encode($od, JSON_UNESCAPED_UNICODE),
                        ':id' => $r['id'],
                    ]);
                }
            }
        }

        echo json_encode([
            'ok' => true,
            'rider_id' => $riderTelemetryId,
            'order_id' => $orderId,
            'rider_lat' => $lat,
            'rider_lng' => $lng,
            'location_name' => $locName !== '' ? substr($locName, 0, 255) : null,
            'updated_at' => $nowIso,
        ]);
        exit;
    }

    sendJsonError(400, 'Unknown action', 'UNKNOWN_ACTION');
} catch (Throwable $e) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    $msg = isLocalEnvironment() ? $e->getMessage() : 'Internal server error';
    sendJsonError(500, $msg, 'SERVER_ERROR');
}
