<?php

namespace Tests\Feature;

use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AdminProductTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_product_lifecycle_and_validation(): void
    {
        $this->seed(DatabaseSeeder::class);

        Storage::fake('public');
        $uploadRes = $this->withHeaders(['X-Forwarded-Proto' => 'https'])
            ->postJson('/api/v1/upload', [
                'image' => UploadedFile::fake()->image('akrapovic-exhaust.png', 200, 200),
                'folder' => 'products',
            ]);
        $uploadRes->assertStatus(200)
            ->assertJsonPath('status', 'success');
        $this->assertStringStartsWith('https://', (string) $uploadRes->json('url'));
        $uploadedPath = (string) $uploadRes->json('path');
        $this->assertDatabaseHas('media_files', ['path' => $uploadedPath]);

        // Even if local disk files are cleared (ephemeral container restart), /storage/{path} falls back to DB media_files
        Storage::disk('public')->delete($uploadedPath);
        @unlink(public_path('storage/' . $uploadedPath));
        $mediaServeRes = $this->get('/storage/' . $uploadedPath);
        $mediaServeRes->assertStatus(200);
        @unlink(public_path('storage/' . $uploadedPath));
        @unlink(storage_path('app/public/' . $uploadedPath));

        Cache::put('api_categories_v2', ['stale'], 300);
        Cache::put('admin_dashboard_stats_v2', ['stale'], 60);

        $payload = [
            'name' => 'Akrapovič Evolution Line (Titanium) Full Exhaust System - BMW S1000RR',
            'sku' => 'S-B10E9-APLT',
            'category_id' => 2,
            'brand_id' => 1,
            'b2c_price' => 2400.00,
            'compare_at_price' => 2800.00,
            'b2b_price' => 1920.00,
            'is_on_sale' => true,
            'is_new_arrival' => false,
            'is_featured' => true,
            'stock_quantity' => 10,
            'short_description' => 'Full high-grade titanium construction',
            'description' => 'Detailed specifications',
            'thumbnail' => $uploadRes->json('url'),
        ];

        $createRes = $this->postJson('/api/v1/admin/products', $payload);
        $createRes->assertStatus(201)
            ->assertJsonPath('status', 'success');

        $this->assertFalse(Cache::has('api_categories_v2'));
        $this->assertFalse(Cache::has('admin_dashboard_stats_v2'));

        $productId = $createRes->json('product_id');
        $this->assertDatabaseHas('products', [
            'id' => $productId,
            'sku' => 'S-B10E9-APLT',
            'status' => 'active',
        ]);

        // Admin product list & public product list must not serve stale max-age caches
        $adminListRes = $this->getJson('/api/v1/admin/products');
        $adminListRes->assertStatus(200);
        $this->assertStringContainsString('no-store', (string) $adminListRes->headers->get('Cache-Control'));

        $publicListRes = $this->getJson('/api/v1/products');
        $publicListRes->assertStatus(200);
        $this->assertStringContainsString('no-store', (string) $publicListRes->headers->get('Cache-Control'));

        // Duplicate SKU must return 422 validation error, never 500
        $dupRes = $this->postJson('/api/v1/admin/products', $payload);
        $dupRes->assertStatus(422)
            ->assertJsonValidationErrors(['sku']);

        // Update product booleans & price, and verify re-seeding preserves admin changes
        $updateRes = $this->putJson("/api/v1/admin/products/{$productId}", array_merge($payload, [
            'b2c_price' => 2299.00,
            'is_on_sale' => false,
            'is_new_arrival' => true,
        ]));
        $updateRes->assertStatus(200)
            ->assertJsonPath('status', 'success');

        $this->putJson('/api/v1/admin/products/5', [
            'name' => 'Yoshimura Edited',
            'category_id' => 5,
            'brand_id' => 4,
            'b2c_price' => 199.00,
        ])->assertStatus(200);
        $this->seed(DatabaseSeeder::class);
        $this->assertDatabaseHas('products', ['id' => 5, 'b2c_price' => 199.00]);

        // Delete unreferenced product removes it completely + cleans up unused media_files
        $deleteRes = $this->deleteJson("/api/v1/admin/products/{$productId}");
        $deleteRes->assertStatus(200)
            ->assertJsonPath('deleted_id', $productId);
        $this->assertDatabaseMissing('products', ['id' => $productId]);
        $this->assertDatabaseMissing('media_files', ['path' => $uploadedPath]);

        // Second delete returns clean 404
        $this->deleteJson("/api/v1/admin/products/{$productId}")->assertStatus(404);
    }

    public function test_deleting_product_with_orders_soft_archives_safely(): void
    {
        $this->seed(DatabaseSeeder::class);

        $customerId = DB::table('users')->insertGetId([
            'name' => 'Customer Test',
            'email' => 'customer.test@motocar.com',
            'password' => Hash::make('secret123'),
            'role' => 'customer',
            'user_mode' => 'b2c',
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $orderId = DB::table('orders')->insertGetId([
            'order_number' => 'MCC-2026-99999',
            'user_id' => $customerId,
            'order_type' => 'b2c',
            'status' => 'confirmed',
            'subtotal' => 1280.00,
            'total_amount' => 1295.00,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('order_items')->insert([
            'order_id' => $orderId,
            'product_id' => 1,
            'product_name' => 'Akrapovic Racing Line',
            'product_sku' => 'MCC-EXH-001',
            'quantity' => 1,
            'unit_price' => 1280.00,
            'total_price' => 1280.00,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $deleteRes = $this->deleteJson('/api/v1/admin/products/1');
        $deleteRes->assertStatus(200);

        $archived = DB::table('products')->where('id', 1)->first();
        $this->assertNotNull($archived);
        $this->assertSame('archived', $archived->status);
        $this->assertNotNull($archived->deleted_at);

        // Super Admin id=1 returns 403; Customer with orders returns 422 instead of 500 FK error
        $this->deleteJson('/api/v1/admin/users/1')->assertStatus(403);
        $this->deleteJson("/api/v1/admin/users/{$customerId}")->assertStatus(422);

        // Case-insensitive admin user search
        $searchRes = $this->getJson('/api/v1/admin/users?q=director');
        $searchRes->assertStatus(200);
        $this->assertGreaterThanOrEqual(1, $searchRes->json('total'));
    }
}
