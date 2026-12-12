import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String _paymentMethod = 'khqr';
  final TextEditingController _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOrder() async {
    final cart = context.read<CartProvider>();
    if (cart.isEmpty) return;

    setState(() => _submitting = true);
    try {
      final order = await ApiService.checkout(
        items: cart.items.map((e) => e.toOrderItemJson()).toList(),
        subtotal: cart.subtotal,
        shippingFee: cart.shippingFee,
        totalAmount: cart.total,
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      );

      cart.clear();

      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          backgroundColor: AppColors.bgCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 28),
              SizedBox(width: 10),
              Text('បញ្ជាទិញជោគជ័យ!'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('លេខកូដបញ្ជាទិញ: ${order.orderNumber}',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryLight)),
              const SizedBox(height: 6),
              Text('លេខតាមដាន: ${order.trackingNumber}'),
              const SizedBox(height: 6),
              Text('សរុប: \$${order.totalAmount.toStringAsFixed(2)}'),
              const SizedBox(height: 10),
              const Text(
                'អ្នកអាចយកលេខកូដបញ្ជាទិញនេះទៅពិនិត្យក្នុងផ្ទាំង "តាមដាន" បានភ្លាមៗ។',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: const Text('យល់ព្រម'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('បរាជ័យ៖ ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('ទូទាត់ការបញ្ជាទិញ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('ជ្រើសរើសវិធីទូទាត់', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _paymentTile(
            value: 'khqr',
            title: 'Bakong KHQR (ABA / ACLEDA / ធនាគារទាំងអស់)',
            subtitle: 'ទូទាត់ភ្លាមៗ និងបញ្ជាក់ស្វ័យប្រវត្តិ',
            icon: Icons.qr_code_2_rounded,
          ),
          const SizedBox(height: 10),
          _paymentTile(
            value: 'cod',
            title: 'ទូទាត់ពេលទទួលទំនិញ (Cash on Delivery)',
            subtitle: 'បង់ប្រាក់ផ្ទាល់ពេលអ្នកដឹកជញ្ជូនដល់ទីតាំង',
            icon: Icons.local_shipping_rounded,
          ),
          const SizedBox(height: 20),
          const Text('ទីតាំងដឹកជញ្ជូន / កំណត់ចំណាំ',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: _notesCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'ឧទាហរណ៍៖ ផ្លូវ 271 ភ្នំពេញ, លេខទូរស័ព្ទ 012 345 678...',
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('ចំនួនទំនិញ', style: TextStyle(color: AppColors.textSecondary)),
                    Text('${cart.itemCount} មុខ', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('សរុបរួមទាំងដឹកជញ្ជូន', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '\$${cart.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaryLight,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting || cart.isEmpty ? null : _submitOrder,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('បញ្ជាក់ការបញ្ជាទិញ'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentTile({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _paymentMethod == value;
    return InkWell(
      onTap: () => setState(() => _paymentMethod = value),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? AppColors.primaryLight : AppColors.textSecondary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
