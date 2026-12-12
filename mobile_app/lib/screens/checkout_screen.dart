import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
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

  // Real ABA KHQR Gateway State
  bool _loadingQr = false;
  String? _qrError;
  String? _sessionId;
  Uint8List? _qrBytes;
  bool _isPaid = false;
  String? _tranId;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _generateAbapayKhqr();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  Uint8List? _decodeDataUrl(String? dataUrl) {
    if (dataUrl == null || dataUrl.isEmpty) return null;
    final comma = dataUrl.indexOf(',');
    final b64 = comma >= 0 ? dataUrl.substring(comma + 1) : dataUrl;
    try {
      return base64Decode(b64.trim());
    } catch (_) {
      return null;
    }
  }

  Future<void> _generateAbapayKhqr() async {
    final cart = context.read<CartProvider>();
    if (cart.isEmpty) return;

    _pollTimer?.cancel();
    setState(() {
      _loadingQr = true;
      _qrError = null;
      _isPaid = false;
      _tranId = null;
    });

    final orderRef = 'MCC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final amountStr = cart.total.round().clamp(1, 999999).toString();

    try {
      final res = await ApiService.generateKhqr(
        amount: amountStr,
        orderId: orderRef,
      );
      final bytes = _decodeDataUrl(res['qrDataUrl']?.toString());
      final sid = res['sessionId']?.toString();

      if (bytes == null || sid == null || sid.isEmpty) {
        throw Exception(res['message']?.toString() ?? 'មិនអាចបង្កើត ABA KHQR បានទេ');
      }

      if (!mounted) return;
      setState(() {
        _qrBytes = bytes;
        _sessionId = sid;
        _loadingQr = false;
      });

      // Auto-verify payment every 4 seconds
      _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
        if (!mounted || _isPaid || _sessionId == null) return;
        try {
          final st = await ApiService.checkKhqrStatus(_sessionId!);
          if (st['paid'] == true || st['status'] == 'paid') {
            _pollTimer?.cancel();
            if (!mounted) return;
            setState(() {
              _isPaid = true;
              _tranId = st['tranId']?.toString();
            });
            _submitOrder();
          }
        } catch (_) {}
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingQr = false;
        _qrError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _submitOrder() async {
    final cart = context.read<CartProvider>();
    if (cart.isEmpty || _submitting) return;

    _pollTimer?.cancel();
    setState(() => _submitting = true);
    try {
      final extraNote = _tranId != null ? ' [ABA Tran ID: $_tranId]' : '';
      final order = await ApiService.checkout(
        items: cart.items.map((e) => e.toOrderItemJson()).toList(),
        subtotal: cart.subtotal,
        shippingFee: cart.shippingFee,
        totalAmount: cart.total,
        paymentMethod: _paymentMethod,
        notes: '${_notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : "Mobile App Order"}$extraNote',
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
              if (_tranId != null && _tranId!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('ABA Tran ID: $_tranId', style: const TextStyle(color: AppColors.success)),
              ],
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
            title: 'ABA Pay / Bakong KHQR (Auto-Verify)',
            subtitle: 'ស្កេន KHQR ភ្លាមៗ គ្រប់ធនាគារក្នុងកម្ពុជា',
            icon: Icons.qr_code_2_rounded,
          ),
          const SizedBox(height: 10),
          _paymentTile(
            value: 'cod',
            title: 'ទូទាត់ពេលទទួលទំនិញ (Cash on Delivery)',
            subtitle: 'បង់ប្រាក់ផ្ទាល់ពេលអ្នកដឹកជញ្ជូនដល់ទីតាំង',
            icon: Icons.local_shipping_rounded,
          ),

          // Live ABA KHQR Card
          if (_paymentMethod == 'khqr') ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryLight, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'ABA KHQR PAYWAY',
                            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: _loadingQr ? null : _generateAbapayKhqr,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('QR ថ្មី'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_loadingQr)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('កំពុងបង្កើត ABA KHQR...', style: TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    )
                  else if (_qrError != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 36),
                          const SizedBox(height: 8),
                          Text(_qrError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: _generateAbapayKhqr,
                            child: const Text('សាកល្បងម្តងទៀត'),
                          ),
                        ],
                      ),
                    )
                  else if (_qrBytes != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Image.memory(
                        _qrBytes!,
                        width: 220,
                        height: 220,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: (_isPaid ? AppColors.success : AppColors.primary).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _isPaid
                            ? '✅ បានទូទាត់ជោគជ័យ! (${_tranId ?? "Verified"})'
                            : '● កំពុងរង់ចាំការស្កេនទូទាត់ស្វ័យប្រវត្តិ...',
                        style: TextStyle(
                          color: _isPaid ? AppColors.success : AppColors.primaryLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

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
                  : Text(_paymentMethod == 'khqr'
                      ? 'បញ្ជាក់ការបញ្ជាទិញ (បានស្កេនរួច)'
                      : 'បញ្ជាក់ការបញ្ជាទិញ (COD)'),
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
      onTap: () {
        setState(() => _paymentMethod = value);
        if (value == 'khqr' && _qrBytes == null) {
          _generateAbapayKhqr();
        }
      },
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
