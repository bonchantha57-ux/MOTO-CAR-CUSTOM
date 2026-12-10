#!/usr/bin/env bash
set -e

PORT="${PORT:-10000}"

# Configure Apache to listen on Render's dynamic PORT
sed -ri "s/Listen 80/Listen ${PORT}/g" /etc/apache2/ports.conf
sed -ri "s/:80>/:${PORT}>/g" /etc/apache2/sites-available/000-default.conf

# Ensure SQLite database file exists when using sqlite fallback
if [ "${DB_CONNECTION:-sqlite}" = "sqlite" ]; then
    DB_PATH="${DB_DATABASE:-/var/www/html/database/database.sqlite}"
    mkdir -p "$(dirname "$DB_PATH")"
    if [ ! -f "$DB_PATH" ]; then
        touch "$DB_PATH"
    fi
    chown -R www-data:www-data "$(dirname "$DB_PATH")"
fi

# Ensure storage permissions
chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache

# Generate APP_KEY if not provided via environment
if [ -z "${APP_KEY:-}" ]; then
    export APP_KEY="base64:$(php -r 'echo base64_encode(random_bytes(32));')"
fi

# Link public storage & optimize caches
php artisan storage:link || true
php artisan config:clear || true
php artisan route:clear || true
php artisan view:clear || true

# Run migrations and idempotent initial seed
php artisan migrate --force || echo "Warning: migration failed; check DB credentials."
php artisan db:seed --force || echo "Warning: seeding skipped or failed."

# Cache config & routes for production speed
php artisan config:cache || true
php artisan route:cache || true

exec apache2-foreground
