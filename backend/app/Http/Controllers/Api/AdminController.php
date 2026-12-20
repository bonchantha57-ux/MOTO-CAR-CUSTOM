<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Support\DatabaseHelper;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

class AdminController extends Controller
{
    // ==========================================
    // USER MANAGEMENT & PASSWORD RESET
    // ==========================================

    /**
     * List all registered users (B2C, B2B, Admins)
     */
    public function users(Request $request)
    {
        $query = DB::table('users')->select(
            'id', 'name', 'email', 'phone', 'role', 'user_mode', 'status', 'avatar', 'created_at', 'updated_at'
        );

        if ($request->filled('role') && $request->role !== 'all') {
            $query->where('role', $request->role);
        }

        if ($request->filled('q')) {
            $qLower = '%' . strtolower(trim((string) $request->q)) . '%';
            $query->where(function ($w) use ($qLower) {
                $w->whereRaw('LOWER(COALESCE(name, \'\')) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(email, \'\')) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(phone, \'\')) LIKE ?', [$qLower]);
            });
        }

        $users = $query->orderBy('id', 'desc')->get();

        return response()->json([
            'status' => 'success',
            'data' => $users,
            'total' => $users->count(),
        ]);
    }

    /**
     * Create new user from admin
     */
    public function storeUser(Request $request)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'required|email|unique:users,email',
            'phone' => 'nullable|string|max:30',
            'role' => 'required|in:customer,b2b_client,admin,super_admin',
            'password' => 'required|string|min:6',
            'avatar' => 'nullable|string|max:2048',
        ]);

        DatabaseHelper::syncSequence('users');

        $userId = DB::table('users')->insertGetId([
            'name' => $validated['name'],
            'email' => $validated['email'],
            'phone' => $validated['phone'] ?? null,
            'role' => $validated['role'],
            'user_mode' => $validated['role'] === 'b2b_client' ? 'b2b' : 'b2c',
            'password' => Hash::make($validated['password']),
            'status' => 'active',
            'avatar' => $validated['avatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=200&h=200&q=80',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return response()->json([
            'status' => 'success',
            'message' => 'User account created successfully in database!',
            'user_id' => $userId,
        ], 201);
    }

    /**
     * Update user details (including profile picture)
     */
    public function updateUser(Request $request, $id)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'email' => "required|email|unique:users,email,{$id}",
            'phone' => 'nullable|string|max:30',
            'role' => 'required|in:customer,b2b_client,admin,super_admin',
            'status' => 'nullable|in:active,suspended,banned',
            'avatar' => 'nullable|string|max:2048',
        ]);

        $updateData = [
            'name' => $validated['name'],
            'email' => $validated['email'],
            'phone' => $validated['phone'] ?? null,
            'role' => $validated['role'],
            'user_mode' => $validated['role'] === 'b2b_client' ? 'b2b' : 'b2c',
            'status' => $validated['status'] ?? 'active',
            'updated_at' => now(),
        ];

        if (array_key_exists('avatar', $validated) && $validated['avatar'] !== null) {
            $updateData['avatar'] = $validated['avatar'];
        }

        DB::table('users')->where('id', $id)->update($updateData);

        return response()->json([
            'status' => 'success',
            'message' => 'User details updated successfully in database!',
            'avatar' => $updateData['avatar'] ?? null,
        ]);
    }

    /**
     * Reset / Change Password for any User or Admin
     */
    public function resetPassword(Request $request, $id)
    {
        $validated = $request->validate([
            'new_password' => 'required|string|min:6',
        ]);

        $user = DB::table('users')->where('id', $id)->first();
        if (!$user) {
            return response()->json(['status' => 'error', 'message' => 'User not found.'], 404);
        }

        DB::table('users')->where('id', $id)->update([
            'password' => Hash::make($validated['new_password']),
            'updated_at' => now(),
        ]);

        // Revoke existing personal access tokens so user must log in with new password
        DB::table('personal_access_tokens')->where('tokenable_id', $id)->delete();

        return response()->json([
            'status' => 'success',
            'message' => "Password for {$user->name} has been securely reset in database!",
        ]);
    }

    /**
     * Delete user from database
     */
    public function destroyUser($id)
    {
        $user = DB::table('users')->where('id', $id)->first();
        if (!$user) {
            return response()->json(['status' => 'error', 'message' => 'User not found.'], 404);
        }

        // Prevent deleting the main super admin
        if ($user->role === 'super_admin' && $id == 1) {
            return response()->json(['status' => 'error', 'message' => 'Root Super Admin cannot be deleted.'], 403);
        }

        // Prevent deleting users that own historical orders or garage bookings
        $hasOrders = DB::table('orders')->where('user_id', $id)->exists();
        $hasBookings = DB::table('garage_bookings')->where('user_id', $id)->exists();
        if ($hasOrders || $hasBookings) {
            return response()->json([
                'status' => 'error',
                'message' => "Cannot delete {$user->name} because this account has existing orders or garage bookings. Change status to 'suspended' instead.",
            ], 422);
        }

        try {
            DB::table('personal_access_tokens')->where('tokenable_id', $id)->delete();
            DB::table('users')->where('id', $id)->delete();

            return response()->json([
                'status' => 'success',
                'message' => "User {$user->name} was completely deleted from database.",
            ]);
        } catch (\Throwable $e) {
            Log::error('Failed to delete user', ['id' => $id, 'error' => $e->getMessage()]);

            return response()->json([
                'status' => 'error',
                'message' => 'Failed to delete user: ' . $e->getMessage(),
            ], 500);
        }
    }

    // ==========================================
    // PRODUCT CRUD & INVENTORY
    // ==========================================

    /**
     * Uncached admin catalog list (all active, draft, inactive non-deleted products)
     */
    public function products(Request $request)
    {
        $query = DB::table('products')
            ->leftJoin('categories', 'products.category_id', '=', 'categories.id')
            ->leftJoin('brands', 'products.brand_id', '=', 'brands.id')
            ->select(
                'products.*',
                'categories.name as category_name',
                'categories.slug as category_slug',
                'brands.name as brand_name',
                'brands.slug as brand_slug'
            )
            ->whereNull('products.deleted_at');

        if ($request->filled('q')) {
            $qLower = '%' . strtolower(trim((string) $request->input('q'))) . '%';
            $query->where(function ($w) use ($qLower) {
                $w->whereRaw('LOWER(products.name) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(products.sku) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(brands.name, \'\')) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(categories.name, \'\')) LIKE ?', [$qLower]);
            });
        }

        $products = $query
            ->orderBy('products.id', 'desc')
            ->limit(intval($request->input('per_page', 100)))
            ->get();

        return response()->json([
            'status' => 'success',
            'data' => $products,
            'total' => $products->count(),
        ])->header('Cache-Control', 'no-store, no-cache, must-revalidate');
    }

    /**
     * Get single product for editing
     */
    public function getProduct($id)
    {
        $product = DB::table('products')
            ->where('id', $id)
            ->whereNull('deleted_at')
            ->first();
        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }
        return response()->json(['status' => 'success', 'data' => $product])
            ->header('Cache-Control', 'no-store, no-cache, must-revalidate');
    }

    /**
     * Update existing product
     */
    public function updateProduct(Request $request, $id)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'category_id' => 'required|integer|exists:categories,id',
            'brand_id' => 'nullable|integer|exists:brands,id',
            'sku' => "nullable|string|max:100|unique:products,sku,{$id}",
            'b2c_price' => 'required|numeric|min:0|max:99999999.99',
            'b2b_price' => 'nullable|numeric|min:0|max:99999999.99',
            'compare_at_price' => 'nullable|numeric|min:0|max:99999999.99',
            'is_on_sale' => 'nullable|boolean',
            'is_new_arrival' => 'nullable|boolean',
            'is_featured' => 'nullable|boolean',
            'badge' => 'nullable|string|max:50',
            'stock_quantity' => 'nullable|integer|min:0|max:2147483647',
            'short_description' => 'nullable|string',
            'description' => 'nullable|string',
            'thumbnail' => 'nullable|string|max:2048',
            'status' => 'nullable|in:active,inactive,draft',
        ]);

        $product = DB::table('products')
            ->where('id', $id)
            ->whereNull('deleted_at')
            ->first();
        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }

        $thumbnail = $validated['thumbnail'] ?? null;
        if (is_string($thumbnail) && (str_starts_with($thumbnail, 'data:') || str_starts_with($thumbnail, 'blob:'))) {
            $thumbnail = null;
        }

        $b2bPrice = isset($validated['b2b_price']) && $validated['b2b_price'] !== ''
            ? $validated['b2b_price']
            : round(floatval($validated['b2c_price']) * 0.82, 2);

        $updateData = [
            'category_id' => intval($validated['category_id']),
            'brand_id' => !empty($validated['brand_id']) ? intval($validated['brand_id']) : null,
            'name' => $validated['name'],
            'sku' => !empty($validated['sku']) ? trim($validated['sku']) : $product->sku,
            'short_description' => $validated['short_description'] ?? null,
            'description' => $validated['description'] ?? null,
            'thumbnail' => $thumbnail ?: $product->thumbnail,
            'b2c_price' => $validated['b2c_price'],
            'b2b_price' => $b2bPrice,
            'compare_at_price' => array_key_exists('compare_at_price', $validated) ? $validated['compare_at_price'] : $product->compare_at_price,
            'is_on_sale' => array_key_exists('is_on_sale', $validated) ? filter_var($validated['is_on_sale'], FILTER_VALIDATE_BOOLEAN) : (bool) $product->is_on_sale,
            'is_new_arrival' => array_key_exists('is_new_arrival', $validated) ? filter_var($validated['is_new_arrival'], FILTER_VALIDATE_BOOLEAN) : (bool) $product->is_new_arrival,
            'is_featured' => array_key_exists('is_featured', $validated) ? filter_var($validated['is_featured'], FILTER_VALIDATE_BOOLEAN) : (bool) $product->is_featured,
            'badge' => array_key_exists('badge', $validated) ? $validated['badge'] : $product->badge,
            'stock_quantity' => $validated['stock_quantity'] ?? $product->stock_quantity,
            'status' => $validated['status'] ?? 'active',
            'updated_at' => now(),
        ];

        try {
            DB::table('products')->where('id', $id)->update($updateData);
            DatabaseHelper::clearCatalogCaches();

            return response()->json([
                'status' => 'success',
                'message' => "Product '{$validated['name']}' updated successfully in database!",
            ]);
        } catch (\Throwable $e) {
            Log::error('Product update failed', ['id' => $id, 'error' => $e->getMessage()]);

            return response()->json([
                'status' => 'error',
                'message' => 'Failed to update product: ' . $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Delete product from database (soft-archive if referenced by existing order_items)
     */
    public function destroyProduct($id)
    {
        $product = DB::table('products')
            ->where('id', $id)
            ->whereNull('deleted_at')
            ->first();
        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }

        try {
            DB::table('cart_items')->where('product_id', $id)->delete();
            DB::table('wishlists')->where('product_id', $id)->delete();

            if (DB::table('order_items')->where('product_id', $id)->exists()) {
                DB::table('products')->where('id', $id)->update([
                    'status' => 'archived',
                    'deleted_at' => now(),
                    'updated_at' => now(),
                ]);
            } else {
                DB::table('product_images')->where('product_id', $id)->delete();
                DB::table('products')->where('id', $id)->delete();

                // Clean up orphaned stored image in media_files if no longer referenced
                if (
                    !empty($product->thumbnail) &&
                    str_contains($product->thumbnail, '/storage/') &&
                    Schema::hasTable('media_files') &&
                    !DB::table('products')->where('thumbnail', $product->thumbnail)->exists() &&
                    !DB::table('order_items')->where('product_image', $product->thumbnail)->exists()
                ) {
                    $storagePath = explode('/storage/', $product->thumbnail, 2)[1] ?? '';
                    if ($storagePath !== '') {
                        DB::table('media_files')->where('path', $storagePath)->delete();
                    }
                }
            }

            DatabaseHelper::clearCatalogCaches();

            return response()->json([
                'status' => 'success',
                'deleted_id' => intval($id),
                'message' => "Product '{$product->name}' has been deleted from catalog.",
            ]);
        } catch (\Throwable $e) {
            Log::error('Product deletion failed', ['id' => $id, 'error' => $e->getMessage()]);

            return response()->json([
                'status' => 'error',
                'message' => 'Failed to delete product: ' . $e->getMessage(),
            ], 500);
        }
    }

    // ==========================================
    // B2B GARAGES & PARTNERS
    // ==========================================

    public function garages()
    {
        $garages = DB::table('partner_garages')
            ->leftJoin('users', 'partner_garages.owner_user_id', '=', 'users.id')
            ->select(
                'partner_garages.*',
                'users.name as owner_name',
                'users.email as owner_email'
            )
            ->orderBy('partner_garages.id', 'desc')
            ->get();

        return response()->json([
            'status' => 'success',
            'data' => $garages,
        ]);
    }

    public function updateGarageStatus(Request $request, $id)
    {
        $validated = $request->validate(['status' => 'required|in:active,pending,suspended']);
        DB::table('partner_garages')->where('id', $id)->update([
            'status' => $validated['status'],
            'updated_at' => now(),
        ]);
        return response()->json(['status' => 'success', 'message' => 'Garage partner status updated!']);
    }

    // ==========================================
    // ORDERS MANAGEMENT
    // ==========================================

    public function orders()
    {
        $orders = DB::table('orders')
            ->leftJoin('users', 'orders.user_id', '=', 'users.id')
            ->select(
                'orders.*',
                'users.name as customer_name',
                'users.email as customer_email',
                'users.phone as customer_phone'
            )
            ->orderBy('orders.id', 'desc')
            ->get();

        foreach ($orders as $order) {
            $order->items = DB::table('order_items')
                ->where('order_id', $order->id)
                ->get();
            $order->items_count = count($order->items);
        }

        return response()->json(['status' => 'success', 'data' => $orders]);
    }

    public function updateOrderStatus(Request $request, $id)
    {
        $validated = $request->validate([
            'status' => 'required|string',
        ]);

        $updateData = [
            'status' => $validated['status'],
            'updated_at' => now(),
        ];

        if ($validated['status'] === 'delivered') {
            $updateData['delivered_at'] = now();
        } elseif ($validated['status'] === 'shipped') {
            $updateData['shipped_at'] = now();
        }

        DB::table('orders')->where('id', $id)->update($updateData);

        $order = DB::table('orders')->where('id', $id)->first();

        return response()->json([
            'status' => 'success',
            'message' => 'Order status updated successfully!',
            'data' => $order
        ]);
    }

    /**
     * Delete order and its items from database
     */
    public function destroyOrder($id)
    {
        $order = DB::table('orders')->where('id', $id)->first();
        if (!$order) {
            return response()->json(['status' => 'error', 'message' => 'Order not found.'], 404);
        }

        DB::beginTransaction();
        try {
            DB::table('order_items')->where('order_id', $id)->delete();
            DB::table('orders')->where('id', $id)->delete();
            DB::commit();

            return response()->json([
                'status' => 'success',
                'message' => "Order {$order->order_number} has been permanently deleted."
            ]);
        } catch (\Exception $e) {
            DB::rollBack();
            return response()->json([
                'status' => 'error',
                'message' => 'Failed to delete order: ' . $e->getMessage()
            ], 500);
        }
    }
}

