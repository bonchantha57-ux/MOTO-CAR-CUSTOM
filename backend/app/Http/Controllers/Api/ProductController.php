<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\DatabaseHelper;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class ProductController extends Controller
{
    /**
     * List all products with filtering, search, and pagination
     */
    public function index(Request $request)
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
            ->whereNull('products.deleted_at')
            ->where('products.status', 'active');

        // Search by keyword (case-insensitive across PostgreSQL, MySQL, and SQLite)
        if ($request->filled('q')) {
            $qLower = '%' . strtolower(trim((string) $request->input('q'))) . '%';
            $query->where(function ($w) use ($qLower) {
                $w->whereRaw('LOWER(products.name) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(products.sku) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(products.description, \'\')) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(brands.name, \'\')) LIKE ?', [$qLower])
                  ->orWhereRaw('LOWER(COALESCE(categories.name, \'\')) LIKE ?', [$qLower]);
            });
        }

        // Category filter (case-insensitive)
        if ($request->filled('category')) {
            $catLower = strtolower(trim((string) $request->input('category')));
            $query->where(function ($w) use ($catLower) {
                $w->whereRaw('LOWER(categories.slug) = ?', [$catLower])
                  ->orWhereRaw('LOWER(categories.slug) LIKE ?', ["%{$catLower}%"]);
            });
        }

        // Brand filter
        if ($request->filled('brand')) {
            $query->where('brands.slug', $request->input('brand'));
        }

        // Sort order
        $sortBy = $request->input('sort', 'latest');
        if ($sortBy === 'price_asc') {
            $query->orderBy('products.b2c_price', 'asc');
        } elseif ($sortBy === 'price_desc') {
            $query->orderBy('products.b2c_price', 'desc');
        } else {
            $query->orderBy('products.id', 'desc');
        }

        $products = $query->paginate($request->input('per_page', 12));

        return response()->json([
            'status' => 'success',
            'data' => $products->items(),
            'current_page' => $products->currentPage(),
            'last_page' => $products->lastPage(),
            'total' => $products->total(),
        ])->header('Cache-Control', 'no-store, no-cache, must-revalidate');
    }

    /**
     * Show single product detail
     */
    public function show($slug)
    {
        $product = DB::table('products')
            ->leftJoin('categories', 'products.category_id', '=', 'categories.id')
            ->leftJoin('brands', 'products.brand_id', '=', 'brands.id')
            ->select(
                'products.*',
                'categories.name as category_name',
                'categories.slug as category_slug',
                'brands.name as brand_name',
                'brands.slug as brand_slug'
            )
            ->where(function ($q) use ($slug) {
                $q->where('products.slug', $slug);
                if (ctype_digit((string) $slug)) {
                    $q->orWhere('products.id', intval($slug));
                }
            })
            ->whereNull('products.deleted_at')
            ->first();

        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }

        // Get additional gallery images
        $images = DB::table('product_images')
            ->where('product_id', $product->id)
            ->orderBy('sort_order', 'asc')
            ->get();

        return response()->json([
            'status' => 'success',
            'product' => $product,
            'images' => $images,
        ]);
    }

    /**
     * Store an uploaded image file on public disk and mirror to public/storage.
     */
    private function storePublicImage($file, string $folder = 'products', ?string $baseName = null): array
    {
        $rawName = $baseName ?? pathinfo($file->getClientOriginalName(), PATHINFO_FILENAME);
        $slugPart = Str::limit(Str::slug((string) $rawName), 60, '');
        if ($slugPart === '') {
            $slugPart = 'image';
        }

        $ext = strtolower((string) ($file->getClientOriginalExtension() ?: $file->guessExtension() ?: 'png'));
        $fileName = time() . '_' . $slugPart . '_' . strtolower(Str::random(4)) . '.' . $ext;

        $path = $file->storeAs($folder, $fileName, 'public');

        $publicDir = public_path("storage/{$folder}");
        if (!file_exists($publicDir)) {
            @mkdir($publicDir, 0755, true);
        }
        @copy(storage_path("app/public/{$path}"), "{$publicDir}/{$fileName}");

        // Persist image binary in PostgreSQL media_files so ephemeral Render restarts never lose uploads
        try {
            if (Schema::hasTable('media_files')) {
                $contents = Storage::disk('public')->get($path);
                if ($contents !== null && $contents !== '') {
                    DatabaseHelper::syncSequence('media_files');
                    DB::table('media_files')->updateOrInsert(
                        ['path' => $path],
                        [
                            'folder' => $folder,
                            'filename' => $fileName,
                            'mime_type' => $file->getMimeType() ?: 'image/png',
                            'size' => strlen($contents),
                            'data_base64' => base64_encode($contents),
                            'created_at' => now(),
                            'updated_at' => now(),
                        ]
                    );
                }
            }
        } catch (\Throwable $e) {
            Log::warning('Failed to mirror uploaded image to media_files', ['path' => $path, 'error' => $e->getMessage()]);
        }

        return [
            'path' => $path,
            'url' => asset('storage/' . $path),
        ];
    }

    /**
     * Upload an image file (returns public access URL)
     */
    public function uploadImage(Request $request)
    {
        $request->validate([
            'image' => 'required|image|mimes:jpeg,png,jpg,webp,svg|max:10240', // Max 10MB
        ]);

        if ($request->hasFile('image')) {
            $folder = $request->input('folder', 'products');
            if (!in_array($folder, ['products', 'avatars', 'profiles'], true)) {
                $folder = 'products';
            }

            $stored = $this->storePublicImage($request->file('image'), $folder);

            return response()->json([
                'status' => 'success',
                'url' => $stored['url'],
                'path' => $stored['path'],
                'message' => 'Image uploaded successfully!',
            ]);
        }

        return response()->json(['status' => 'error', 'message' => 'No image file provided.'], 400);
    }

    /**
     * Admin create new product
     */
    public function store(Request $request)
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'category_id' => 'required|integer|exists:categories,id',
            'brand_id' => 'nullable|integer|exists:brands,id',
            'sku' => 'nullable|string|max:100|unique:products,sku',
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
            'image_file' => 'nullable|image|max:10240',
        ]);

        $thumbnailUrl = $validated['thumbnail'] ?? null;
        if (is_string($thumbnailUrl) && (str_starts_with($thumbnailUrl, 'data:') || str_starts_with($thumbnailUrl, 'blob:'))) {
            $thumbnailUrl = null;
        }

        // If an image file was uploaded directly in the form
        if ($request->hasFile('image_file')) {
            $stored = $this->storePublicImage($request->file('image_file'), 'products', $validated['name']);
            $thumbnailUrl = $stored['url'];
        }

        $sku = !empty($validated['sku']) ? trim($validated['sku']) : ('MCC-' . strtoupper(Str::random(6)));
        $slug = Str::slug($validated['name']) . '-' . strtolower(Str::random(4));
        if (empty($slug) || str_starts_with($slug, '-')) {
            $slug = 'product-' . strtolower(Str::random(6));
        }

        $b2bPrice = isset($validated['b2b_price']) && $validated['b2b_price'] !== ''
            ? $validated['b2b_price']
            : round(floatval($validated['b2c_price']) * 0.82, 2);

        try {
            DatabaseHelper::syncSequence('products');

            $productId = DB::table('products')->insertGetId([
                'category_id' => intval($validated['category_id']),
                'brand_id' => !empty($validated['brand_id']) ? intval($validated['brand_id']) : null,
                'name' => $validated['name'],
                'slug' => $slug,
                'sku' => $sku,
                'short_description' => $validated['short_description'] ?? null,
                'description' => $validated['description'] ?? null,
                'thumbnail' => $thumbnailUrl ?: 'https://images.unsplash.com/photo-1558981403-c5f9899a28bc?auto=format&fit=crop&w=600&q=80',
                'b2c_price' => $validated['b2c_price'],
                'b2b_price' => $b2bPrice,
                'compare_at_price' => isset($validated['compare_at_price']) && $validated['compare_at_price'] !== '' ? $validated['compare_at_price'] : null,
                'is_on_sale' => filter_var($validated['is_on_sale'] ?? false, FILTER_VALIDATE_BOOLEAN),
                'is_new_arrival' => filter_var($validated['is_new_arrival'] ?? false, FILTER_VALIDATE_BOOLEAN),
                'is_featured' => filter_var($validated['is_featured'] ?? false, FILTER_VALIDATE_BOOLEAN),
                'badge' => !empty($validated['badge']) ? $validated['badge'] : null,
                'stock_quantity' => isset($validated['stock_quantity']) ? intval($validated['stock_quantity']) : 10,
                'status' => 'active',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            DatabaseHelper::clearCatalogCaches();

            return response()->json([
                'status' => 'success',
                'message' => 'Product created successfully and is now LIVE on store!',
                'product_id' => $productId,
                'slug' => $slug,
            ], 201);
        } catch (\Throwable $e) {
            Log::error('Product creation failed', ['error' => $e->getMessage()]);

            return response()->json([
                'status' => 'error',
                'message' => 'Failed to create product: ' . $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Categories list with real product counts
     */
    public function categories()
    {
        $categories = Cache::remember('api_categories_v2', 300, function () {
            $list = DB::table('categories')
                ->leftJoin('products', function($join) {
                    $join->on('categories.id', '=', 'products.category_id')
                        ->whereNull('products.deleted_at')
                        ->where('products.status', 'active');
                })
                ->select('categories.*', DB::raw('count(products.id) as products_count'))
                ->where('categories.is_active', true)
                ->groupBy('categories.id')
                ->orderBy('categories.sort_order', 'asc')
                ->get();

            return json_decode(json_encode($list), true);
        });

        if (!is_array($categories) || isset($categories['__PHP_Incomplete_Class_Name'])) {
            Cache::forget('api_categories_v2');
            $list = DB::table('categories')
                ->leftJoin('products', function($join) {
                    $join->on('categories.id', '=', 'products.category_id')
                        ->whereNull('products.deleted_at')
                        ->where('products.status', 'active');
                })
                ->select('categories.*', DB::raw('count(products.id) as products_count'))
                ->where('categories.is_active', true)
                ->groupBy('categories.id')
                ->orderBy('categories.sort_order', 'asc')
                ->get();
            $categories = json_decode(json_encode($list), true);
        }

        return response()->json(['status' => 'success', 'data' => $categories])
            ->header('Cache-Control', 'no-cache, must-revalidate');
    }

    /**
     * Brands list
     */
    public function brands()
    {
        $brands = Cache::remember('api_brands_v2', 300, function () {
            $list = DB::table('brands')->where('is_active', true)->get();
            return json_decode(json_encode($list), true);
        });

        if (!is_array($brands) || isset($brands['__PHP_Incomplete_Class_Name'])) {
            Cache::forget('api_brands_v2');
            $list = DB::table('brands')->where('is_active', true)->get();
            $brands = json_decode(json_encode($list), true);
        }

        return response()->json(['status' => 'success', 'data' => $brands])
            ->header('Cache-Control', 'no-cache, must-revalidate');
    }

    /**
     * Admin Dashboard Statistics & Live Database Records
     */
    public function dashboardStats()
    {
        $data = Cache::remember('admin_dashboard_stats_v2', 60, function () {
            $productsCount = DB::table('products')->whereNull('deleted_at')->count();
            $usersCount = DB::table('users')->count();
            $b2cCount = DB::table('users')->where('role', 'customer')->count();
            $b2bCount = DB::table('users')->whereIn('role', ['b2b_client', 'garage'])->count();
            $garagesCount = DB::table('partner_garages')->count();
            $ordersCount = DB::table('orders')->count();
            $totalRevenue = floatval(DB::table('orders')->sum('total_amount') ?? 0);

            // Real category distribution from products
            $categoriesWithCount = DB::table('categories')
                ->leftJoin('products', function($join) {
                    $join->on('categories.id', '=', 'products.category_id')
                        ->whereNull('products.deleted_at');
                })
                ->select('categories.id', 'categories.name', DB::raw('count(products.id) as count'))
                ->groupBy('categories.id', 'categories.name')
                ->get();

            $totalCatProducts = $categoriesWithCount->sum('count');
            $colors = ['#ff5500', '#fbbf24', '#ef4444', '#38bdf8', '#10b981', '#a855f7'];
            $idx = 0;
            $categoryBreakdown = $categoriesWithCount->map(function($c) use ($totalCatProducts, $colors, &$idx) {
                $pct = $totalCatProducts > 0 ? round(($c->count / $totalCatProducts) * 100) : 0;
                $color = $colors[$idx % count($colors)];
                $idx++;
                return [
                    'name' => $c->name,
                    'count' => intval($c->count),
                    'percentage' => $pct,
                    'color' => $color,
                ];
            });

            // Real geographic deliveries / partner garage locations
            $cities = DB::table('partner_garages')
                ->select('city', DB::raw('count(*) as count'))
                ->groupBy('city')
                ->get();
            $totalGarages = $cities->sum('count');
            $geoBreakdown = $cities->map(function($g) use ($totalGarages) {
                return [
                    'city' => $g->city,
                    'count' => intval($g->count),
                    'percentage' => $totalGarages > 0 ? round(($g->count / $totalGarages) * 100) : 0,
                ];
            });

            $recentUsers = DB::table('users')
                ->select('id', 'name', 'email', 'phone', 'role', 'user_mode', 'created_at')
                ->orderBy('id', 'desc')
                ->limit(8)
                ->get();

            $recentProducts = DB::table('products')
                ->leftJoin('categories', 'products.category_id', '=', 'categories.id')
                ->select(
                    'products.id',
                    'products.name',
                    'products.sku',
                    'products.b2c_price',
                    'products.b2b_price',
                    'products.stock_quantity',
                    'products.thumbnail',
                    'categories.name as category_name'
                )
                ->whereNull('products.deleted_at')
                ->orderBy('products.id', 'desc')
                ->limit(6)
                ->get();

            $recentGarages = DB::table('partner_garages')
                ->select('id', 'name', 'phone', 'email', 'address', 'city', 'status')
                ->orderBy('id', 'desc')
                ->limit(5)
                ->get();

            $res = [
                'stats' => [
                    'total_revenue' => $totalRevenue,
                    'products_count' => $productsCount,
                    'users_count' => $usersCount,
                    'b2c_count' => $b2cCount,
                    'b2b_count' => $b2bCount,
                    'garages_count' => $garagesCount,
                    'orders_count' => $ordersCount,
                ],
                'category_breakdown' => $categoryBreakdown,
                'geo_breakdown' => $geoBreakdown,
                'recent_users' => $recentUsers,
                'recent_products' => $recentProducts,
                'recent_garages' => $recentGarages,
            ];

            return json_decode(json_encode($res), true);
        });

        return response()->json(array_merge(['status' => 'success'], (array)$data))
            ->header('Cache-Control', 'no-store, no-cache, must-revalidate');
    }
}
