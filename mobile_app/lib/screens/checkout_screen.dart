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
  int _countdownSeconds = 895;
  Timer? _pollTimer;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _countdownSeconds > 0 && !_isPaid) {
        setState(() => _countdownSeconds--);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _generateAbapayKhqr();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  String get _formattedCountdown {
    final m = (_countdownSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_countdownSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
      _countdownSeconds = 895;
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
    final khrAmount = (cart.total * 4100).round();

    return Scaffold(
      appBar: AppBar(title: const Text('ទូទាត់ការបញ្ជាទិញ', style: TextStyle(fontWeight: FontWeight.w800))),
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

          // Premium Authentic KHQR Scan Card
          if (_paymentMethod == 'khqr') ...[
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF161E2E),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Official Crimson KHQR Header Bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFC8102E), Color(0xFF9E0B22)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'KHQR',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'ABA PAYWAY',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.timer_outlined, color: Colors.white, size: 13),
                              const SizedBox(width: 4),
                              Text(
                                _formattedCountdown,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Merchant & Amount Section
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/logo.png',
                                width: 38,
                                height: 38,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MOTOCAR CUSTOM CAMBODIA',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  Text(
                                    'Verified Merchant • Instant Confirmation',
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: _loadingQr ? null : _generateAbapayKhqr,
                              tooltip: 'បង្កើត QR ថ្មី',
                              icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryLight),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // Amount Pill
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.bgDarkest,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('ទឹកប្រាក់ត្រូវទូទាត់',
                                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '\$${cart.total.toStringAsFixed(2)} USD',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primaryLight,
                                    ),
                                  ),
                                  Text(
                                    '≈ $khrAmount KHR',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // QR Frame
                        if (_loadingQr)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 44),
                            child: Column(
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 12),
                                Text('កំពុងបង្កើត ABA KHQR...',
                                    style: TextStyle(color: AppColors.textSecondary)),
                              ],
                            ),
                          )
                        else if (_qrError != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Column(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 38),
                                const SizedBox(height: 8),
                                Text(_qrError!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: _generateAbapayKhqr,
                                  icon: const Icon(Icons.refresh_rounded, size: 17),
                                  label: const Text('សាកល្បងម្តងទៀត'),
                                ),
                              ],
                            ),
                          )
                        else if (_qrBytes != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _isPaid ? AppColors.success : AppColors.primaryLight,
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (_isPaid ? AppColors.success : AppColors.primary)
                                      .withValues(alpha: 0.25),
                                  blurRadius: 22,
                                ),
                              ],
                            ),
                            child: Image.memory(
                              _qrBytes!,
                              width: 225,
                              height: 225,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: (_isPaid ? AppColors.success : AppColors.primary)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: (_isPaid ? AppColors.success : AppColors.primary)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isPaid ? Icons.check_circle_rounded : Icons.radar_rounded,
                                  size: 16,
                                  color: _isPaid ? AppColors.success : AppColors.primaryLight,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isPaid
                                      ? 'បានទូទាត់ជោគជ័យ! (${_tranId ?? "Verified"})'
                                      : 'កំពុងរង់ចាំការស្កេនទូទាត់ស្វ័យប្រវត្តិ...',
                                  style: TextStyle(
                                    color: _isPaid ? AppColors.success : AppColors.primaryLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: ['ABA', 'ACLEDA', 'Wing', 'Bakong', 'Canadia']
                                .map(
                                  (bank) => Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.bgDarkest,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      bank,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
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
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _submitting || cart.isEmpty ? null : _submitOrder,
              icon: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 19),
              label: Text(_paymentMethod == 'khqr'
                  ? 'បញ្ជាក់ការបញ្ជាទិញ (បានស្កេនរួច)'
                  : 'បញ្ជាក់ការបញ្ជាទិញ (COD)'),
            ),
          ),
          const SizedBox(height: 12),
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
