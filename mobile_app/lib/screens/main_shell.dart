import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../theme/app_theme.dart';
import 'account_screen.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'shop_screen.dart';
import 'track_order_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void _goToShop() => setState(() => _currentIndex = 1);

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CartProvider>().itemCount;

    final screens = [
      HomeScreen(onExploreShop: _goToShop),
      const ShopScreen(),
      const CartScreen(),
      const TrackOrderScreen(),
      const AccountScreen(),
    ];

    final navItems = [
      (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'ទំព័រដើម', badge: 0),
      (icon: Icons.storefront_outlined, activeIcon: Icons.storefront_rounded, label: 'ហាងទំនិញ', badge: 0),
      (icon: Icons.shopping_bag_outlined, activeIcon: Icons.shopping_bag_rounded, label: 'កន្ត្រក', badge: cartCount),
      (icon: Icons.local_shipping_outlined, activeIcon: Icons.local_shipping_rounded, label: 'តាមដាន', badge: 0),
      (icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'គណនី', badge: 0),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.bgDark,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(navItems.length, (idx) {
              final item = navItems[idx];
              final selected = _currentIndex == idx;

              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _currentIndex = idx),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary.withValues(alpha: 0.18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: selected
                          ? Border.all(color: AppColors.primary.withValues(alpha: 0.35))
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 22,
                              color: selected ? AppColors.primaryLight : AppColors.textSecondary,
                            ),
                            if (item.badge > 0)
                              Positioned(
                                right: -9,
                                top: -6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryDark,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.bgDark, width: 1.5),
                                  ),
                                  child: Text(
                                    '${item.badge}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                            color: selected ? AppColors.primaryLight : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
