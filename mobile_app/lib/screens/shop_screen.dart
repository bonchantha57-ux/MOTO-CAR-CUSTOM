import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/shop_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/product_card.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ហាងទំនិញទាំងអស់', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            color: AppColors.bgCard,
            onSelected: (value) => shop.fetchProducts(sort: value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'latest', child: Text('ថ្មីបំផុត')),
              PopupMenuItem(value: 'price_asc', child: Text('តម្លៃ៖ ទាប → ខ្ពស់')),
              PopupMenuItem(value: 'price_desc', child: Text('តម្លៃ៖ ខ្ពស់ → ទាប')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (val) => shop.fetchProducts(query: val),
              decoration: InputDecoration(
                hintText: 'ស្វែងរក Akrapovic, Brembo, Öhlins...',
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          shop.fetchProducts(query: '');
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          // Category Filter Bar
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: shop.categories.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                if (index == 0) {
                  final active = shop.selectedCategorySlug == null;
                  return ChoiceChip(
                    label: const Text('ទាំងអស់'),
                    selected: active,
                    selectedColor: AppColors.primaryDark,
                    backgroundColor: AppColors.bgCard,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => shop.fetchProducts(clearCategory: true),
                  );
                }
                final cat = shop.categories[index - 1];
                final active = shop.selectedCategorySlug == cat.slug;
                return ChoiceChip(
                  label: Text(cat.name),
                  selected: active,
                  selectedColor: AppColors.primaryDark,
                  backgroundColor: AppColors.bgCard,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => shop.fetchProducts(categorySlug: cat.slug),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Product Grid
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => shop.fetchProducts(),
              child: shop.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : shop.products.isEmpty
                      ? const Center(
                          child: Text(
                            'មិនមានផលិតផលត្រូវនឹងការស្វែងរកទេ',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: shop.products.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                          itemBuilder: (_, idx) => ProductCard(product: shop.products[idx]),
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
