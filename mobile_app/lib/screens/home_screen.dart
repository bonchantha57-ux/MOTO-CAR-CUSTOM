import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/shop_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/product_card.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onExploreShop;

  const HomeScreen({super.key, required this.onExploreShop});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedLang = 'KH';
  bool _isB2BMode = false;

  void _openOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset('assets/images/logo.png', width: 38, height: 38, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MOTOCAR CUSTOM', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('ការកំណត់ និងជម្រើស (App Options)',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 26, color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.translate_rounded, color: AppColors.primaryLight),
                  title: const Text('ភាសា (Language)', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'KH', label: Text('ខ្មែរ')),
                      ButtonSegment(value: 'EN', label: Text('EN')),
                    ],
                    selected: {_selectedLang},
                    onSelectionChanged: (v) {
                      setState(() => _selectedLang = v.first);
                      setSheetState(() {});
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.business_center_rounded, color: AppColors.primaryLight),
                  title: const Text('ទម្រង់លក់ដុំ B2B (Wholesale)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    _isB2BMode ? 'បង្ហាញតម្លៃដៃគូយានដ្ឋាន B2B' : 'បង្ហាញតម្លៃលក់រាយ B2C',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                  value: _isB2BMode,
                  activeThumbColor: AppColors.primaryLight,
                  onChanged: (val) {
                    setState(() => _isB2BMode = val);
                    setSheetState(() {});
                  },
                ),
                const Divider(height: 20, color: AppColors.border),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.support_agent_rounded, color: AppColors.success),
                  title: Text('ទំនាក់ទំនងហាង (Phnom Penh)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('+855 23 888 999 • ABA PayWay Verified',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
              ),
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
        actions: [
          IconButton(
            onPressed: _openOptionsSheet,
            tooltip: 'ជម្រើស (Options)',
            icon: const Icon(Icons.tune_rounded, color: AppColors.primaryLight),
          ),
        ],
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _isB2BMode ? 'B2B WHOLESALE MODE' : 'GENUINE PERFORMANCE PARTS',
                          style: const TextStyle(
                            color: AppColors.primaryLight,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'ABA KHQR',
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _selectedLang == 'EN'
                        ? 'Unleash Maximum Power & Custom Style'
                        : 'បញ្ចេញថាមពលអតិបរមា & រចនាប័ទ្មពិសេស',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedLang == 'EN'
                        ? '100% Genuine Akrapovic, Brembo, Öhlins & Carbon Fiber Parts in Cambodia.'
                        : 'ស៊ីម៉ាំង Akrapovic, ហ្វ្រាំង Brembo, បូម Öhlins និងគ្រឿង Carbon Fiber សុទ្ធ 100%',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ElevatedButton.icon(
                          onPressed: widget.onExploreShop,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                          ),
                          icon: const Icon(Icons.storefront_rounded, size: 17),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _selectedLang == 'EN' ? 'Explore Shop' : 'មើលផលិតផលទាំងអស់',
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: OutlinedButton.icon(
                          onPressed: _openOptionsSheet,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            backgroundColor: AppColors.bgDarkest.withValues(alpha: 0.35),
                            side: BorderSide(color: AppColors.primaryLight.withValues(alpha: 0.35)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 16, color: AppColors.primaryLight),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Options', maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Categories Section
            Text(
              _selectedLang == 'EN' ? 'Categories' : 'ប្រភេទគ្រឿងតុបតែង',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
                      label: Text(_selectedLang == 'EN' ? 'All' : 'ទាំងអស់'),
                      selected: active,
                      selectedColor: AppColors.primaryDark,
                      backgroundColor: AppColors.bgCard,
                      labelStyle: TextStyle(
                        color: active ? Colors.white : AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) {
                        shop.fetchProducts(clearCategory: true);
                        widget.onExploreShop();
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
                      widget.onExploreShop();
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
                Text(
                  _selectedLang == 'EN' ? 'Featured Parts' : 'ផលិតផលពេញនិយម',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                TextButton(
                  onPressed: widget.onExploreShop,
                  child: Text(
                    _selectedLang == 'EN' ? 'View All →' : 'មើលទាំងអស់ →',
                    style: const TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.w700),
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

            const SizedBox(height: 28),

            // Luxury App Footer
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF172033), Color(0xFF111827)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MOTOCAR CUSTOM CAMBODIA',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.4),
                            ),
                            Text(
                              'Genuine Performance Parts & Garages',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 15, color: AppColors.primaryLight),
                      SizedBox(width: 6),
                      Text('Phnom Penh, Cambodia',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Row(
                    children: [
                      Icon(Icons.phone_outlined, size: 15, color: AppColors.primaryLight),
                      SizedBox(width: 6),
                      Text('+855 23 888 999',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                      Spacer(),
                      Icon(Icons.verified_rounded, size: 15, color: AppColors.success),
                      SizedBox(width: 4),
                      Text('ABA KHQR Verified',
                          style: TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const Divider(height: 22, color: AppColors.border),
                  const Center(
                    child: Text(
                      '© 2026 MotoCar Custom • All Rights Reserved',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
