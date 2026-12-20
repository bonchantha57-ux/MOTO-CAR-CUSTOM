<?php

namespace App\Support;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

class DatabaseHelper
{
    /**
     * Tables with serial/bigserial primary keys whose sequences may drift after explicit-ID seeding.
     */
    private const SEQUENCE_TABLES = [
        'users',
        'categories',
        'brands',
        'products',
        'product_images',
        'orders',
        'order_items',
        'partner_garages',
        'user_garages',
        'wishlists',
        'vehicle_types',
        'vehicle_makes',
        'vehicle_models',
        'vehicle_years',
        'media_files',
    ];

    /**
     * Ensure the PostgreSQL primary-key sequence is >= MAX(id) + 1 so insertGetId never collides.
     */
    public static function syncSequence(string $table, string $column = 'id'): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        if (!preg_match('/^[a-zA-Z0-9_]+$/', $table) || !preg_match('/^[a-zA-Z0-9_]+$/', $column)) {
            return;
        }

        $row = DB::selectOne('SELECT pg_get_serial_sequence(?, ?) AS seq', [$table, $column]);
        if (!$row || empty($row->seq)) {
            return;
        }

        DB::statement(
            "SELECT setval(?, COALESCE((SELECT MAX(\"{$column}\") FROM \"{$table}\"), 0) + 1, false)",
            [$row->seq]
        );
    }

    /**
     * Sync all core PostgreSQL auto-increment sequences.
     */
    public static function syncAllSequences(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        foreach (self::SEQUENCE_TABLES as $table) {
            if (DB::getSchemaBuilder()->hasTable($table)) {
                self::syncSequence($table);
            }
        }
    }

    /**
     * Clear cached catalog and admin dashboard responses after product/category mutations.
     */
    public static function clearCatalogCaches(): void
    {
        foreach ([
            'api_categories',
            'api_categories_v2',
            'api_brands',
            'api_brands_v2',
            'admin_dashboard_stats',
            'admin_dashboard_stats_v2',
        ] as $key) {
            Cache::forget($key);
        }
    }
}
