#!/bin/bash
# First-boot bootstrap (runs as root).
set -euo pipefail

dnf install -y httpd php-fpm php-cli php-mysqlnd php-gd php-xml php-mbstring php-intl jq tar

# Read the database credentials from Secrets Manager (allowed by the instance's IAM role).
SECRET=$(aws secretsmanager get-secret-value --region ${aws_region} \
  --secret-id ${db_secret_arn} --query SecretString --output text)
DB_USER=$(echo "$SECRET" | jq -r .username)
DB_PASS=$(echo "$SECRET" | jq -r .password)

# Read the WordPress keys and salts (the same on every server).
WP_SALTS=$(aws secretsmanager get-secret-value --region ${aws_region} \
  --secret-id ${wp_salts_secret_arn} --query SecretString --output text)

# Download WordPress
cd /tmp
curl -sSL https://wordpress.org/latest.tar.gz | tar xz
cp -a /tmp/wordpress/. /var/www/html/

# Generate wp-config.php (PHP escapes the password safely).
cat > /tmp/gen_config.php <<'PHP'
<?php
$e = function ($k) { return var_export(getenv($k), true); };
$salts = '';
foreach (json_decode(getenv('WP_SALTS'), true) as $k => $v) {
    $salts .= "define('$k', " . var_export($v, true) . ");\n";
}
$cfg  = "<?php\n";
$cfg .= "define('DB_NAME', " . $e('WP_DB_NAME') . ");\n";
$cfg .= "define('DB_USER', " . $e('WP_DB_USER') . ");\n";
$cfg .= "define('DB_PASSWORD', " . $e('WP_DB_PASS') . ");\n";
$cfg .= "define('DB_HOST', " . $e('WP_DB_HOST') . ");\n";
$cfg .= "define('WP_HOME', '${site_url}');\n";
$cfg .= "define('WP_SITEURL', '${site_url}');\n";
// TLS ends at the ALB; trust its header so WordPress knows the visitor used HTTPS.
$cfg .= "if (isset(\$_SERVER['HTTP_X_FORWARDED_PROTO']) && \$_SERVER['HTTP_X_FORWARDED_PROTO'] === 'https') { \$_SERVER['HTTPS'] = 'on'; }\n";
$cfg .= $salts;
$cfg .= "\$table_prefix = 'wp_';\n";
$cfg .= "define('WP_DEBUG', false);\n";
$cfg .= "if (!defined('ABSPATH')) { define('ABSPATH', __DIR__ . '/'); }\n";
$cfg .= "require_once ABSPATH . 'wp-settings.php';\n";
file_put_contents('/var/www/html/wp-config.php', $cfg);
PHP

WP_DB_NAME="${db_name}" WP_DB_HOST="${db_host}" WP_DB_USER="$DB_USER" WP_DB_PASS="$DB_PASS" WP_SALTS="$WP_SALTS" \
  php /tmp/gen_config.php
rm -f /tmp/gen_config.php
unset SECRET DB_PASS WP_SALTS

# Allow WordPress pretty permalinks (.htaccess)
sed -i '/<Directory "\/var\/www\/html">/,/<\/Directory>/ s/AllowOverride None/AllowOverride All/' /etc/httpd/conf/httpd.conf

chown -R apache:apache /var/www/html
chmod 640 /var/www/html/wp-config.php

systemctl enable --now php-fpm httpd
