import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/shop_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/product_card.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onExploreShop;

  const HomeScreen({super.key, required this.onExploreShop});

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.speed_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MOTOCAR CUSTOM',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                ),
                Text(
                  'Performance Parts Cambodia',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => shop.loadInitialData(),
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Hero Banner Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E2B45), Color(0xFF151E30)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'GENUINE PERFORMANCE PARTS',
                      style: TextStyle(
                        color: AppColors.primaryLight,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'បញ្ចេញថាមពលអតិបរមា & រចនាប័ទ្មពិសេស',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ស៊ីម៉ាំង Akrapovic, ហ្វ្រាំង Brembo, បូម Öhlins និងគ្រឿង Carbon Fiber សុទ្ធ 100%',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: onExploreShop,
                    icon: const Icon(Icons.storefront_rounded, size: 18),
                    label: const Text('មើលផលិតផលទាំងអស់'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Categories Section
            const Text(
              'ប្រភេទគ្រឿងតុបតែង',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: shop.categories.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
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
                      onSelected: (_) {
                        shop.fetchProducts(clearCategory: true);
                        onExploreShop();
                      },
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
                    onSelected: (_) {
                      shop.fetchProducts(categorySlug: cat.slug);
                      onExploreShop();
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 24),

            // Featured Products Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ផលិតផលពេញនិយម',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                TextButton(
                  onPressed: onExploreShop,
                  child: const Text(
                    'មើលទាំងអស់ →',
                    style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (shop.isLoading && shop.products.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (shop.error != null && shop.products.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.wifi_off_rounded, size: 42, color: AppColors.textSecondary),
                      const SizedBox(height: 10),
                      Text(
                        shop.error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => shop.loadInitialData(),
                        child: const Text('សាកល្បងម្តងទៀត'),
                      ),
                    ],
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: shop.products.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                itemBuilder: (_, idx) => ProductCard(product: shop.products[idx]),
              ),
          ],
        ),
      ),
    );
  }
}
