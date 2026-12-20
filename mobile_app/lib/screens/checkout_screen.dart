import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  // 0 = Shipping Info Form, 1 = Payment & ABA KHQR
  int _step = 0;

  // Shipping Form Controllers
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _selectedCity = 'Phnom Penh (ភ្នំពេញ)';

  static const List<String> _cities = [
    'Phnom Penh (ភ្នំពេញ)',
    'Kandal (កណ្តាល)',
    'Siem Reap (សៀមរាប)',
    'Preah Sihanouk (ព្រះសីហនុ)',
    'Battambang (បាត់ដំបង)',
    'Kampot (កំពត)',
    'Kampong Cham (កំពង់ចាម)',
    'Other Province (ខេត្តផ្សេងៗ)',
  ];

  String _paymentMethod = 'khqr';
  bool _submitting = false;

  // Real ABA KHQR Gateway State
  bool _loadingQr = false;
  String? _qrError;
  String? _sessionId;
  Uint8List? _qrBytes;
  bool _isPaid = false;
  String? _tranId;
  int _countdownSeconds = 180;
  Timer? _pollTimer;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      _nameCtrl.text = user.name;
      if (user.phone != null && user.phone!.isNotEmpty) {
        _phoneCtrl.text = user.phone!;
      }
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _step != 1 || _isPaid) return;
      if (_countdownSeconds > 1) {
        setState(() => _countdownSeconds--);
      } else if (_countdownSeconds == 1) {
        setState(() => _countdownSeconds = 0);
        if (_paymentMethod == 'khqr' && !_loadingQr && !_submitting) {
          _generateAbapayKhqr();
        }
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _vehicleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String get _formattedCountdown {
    final m = (_countdownSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_countdownSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool _validateShippingInfo() {
    final name = _nameCtrl.text.trim();
    final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final address = _addressCtrl.text.trim();

    if (name.length < 2) {
      _showError('សូមបញ្ចូលឈ្មោះពេញអ្នកទទួលឱ្យបានត្រឹមត្រូវ');
      return false;
    }
    if (phoneDigits.length < 8) {
      _showError('សូមបញ្ចូលលេខទូរស័ព្ទឱ្យបានត្រឹមត្រូវ (យ៉ាងតិច ៨ ខ្ទង់)');
      return false;
    }
    if (address.length < 5) {
      _showError('សូមបញ្ចូលអាសយដ្ឋានដឹកជញ្ជូនលម្អិត (ផ្ទះលេខ / ផ្លូវ / ខណ្ឌ)');
      return false;
    }
    return true;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
    );
  }

  void _proceedToPayment() {
    if (!_validateShippingInfo()) return;
    setState(() => _step = 1);
    if (_paymentMethod == 'khqr' && _qrBytes == null) {
      _generateAbapayKhqr();
    }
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
      _countdownSeconds = 180;
    });

    final orderRef = 'MCC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final amountStr = cart.total.clamp(0.03, 999999.0).toStringAsFixed(2);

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

      final expireRaw = res['expireSeconds'] ?? (res['raw'] is Map ? (res['raw'] as Map)['expireSeconds'] : null);
      final expireSec = int.tryParse(expireRaw?.toString() ?? '') ?? 180;

      if (!mounted) return;
      setState(() {
        _qrBytes = bytes;
        _sessionId = sid;
        _loadingQr = false;
        _countdownSeconds = expireSec;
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
    if (_paymentMethod == 'khqr' && !_isPaid) {
      _showError('មិនទាន់មានការទូទាត់ចូលធនាគារទេ! សូមស្កេន KHQR និងរង់ចាំ Auto-Verify ជាមុនសិន។');
      return;
    }
    if (!_validateShippingInfo()) {
      setState(() => _step = 0);
      return;
    }

    _pollTimer?.cancel();
    setState(() => _submitting = true);
    try {
      final details = [
        'Recipient: ${_nameCtrl.text.trim()}',
        'Phone: ${_phoneCtrl.text.trim()}',
        'Location: ${_addressCtrl.text.trim()}, $_selectedCity',
        if (_vehicleCtrl.text.trim().isNotEmpty) 'Vehicle: ${_vehicleCtrl.text.trim()}',
        if (_notesCtrl.text.trim().isNotEmpty) 'Note: ${_notesCtrl.text.trim()}',
        if (_tranId != null) 'ABA Tran ID: $_tranId',
      ].join(' | ');

      final order = await ApiService.checkout(
        items: cart.items.map((e) => e.toOrderItemJson()).toList(),
        subtotal: cart.subtotal,
        shippingFee: cart.shippingFee,
        totalAmount: cart.total,
        paymentMethod: _paymentMethod,
        paymentSessionId: _sessionId,
        paymentReference: _tranId,
        notes: details,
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
              Text('អ្នកទទួល: ${_nameCtrl.text.trim()} (${_phoneCtrl.text.trim()})'),
              const SizedBox(height: 4),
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
      _showError('បរាជ័យ៖ ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final khrAmount = cart.total <= 0 ? 0 : (cart.total * 4100).round().clamp(100, 999999999);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _step == 0 ? '១. បំពេញព័ត៌មានដឹកជញ្ជូន' : '២. ទូទាត់ការបញ្ជាទិញ',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 2-Step Progress Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _stepPill(
                    index: 1,
                    title: 'ព័ត៌មានដឹកជញ្ជូន',
                    active: _step == 0,
                    done: _step > 0,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary, size: 18),
                ),
                Expanded(
                  child: _stepPill(
                    index: 2,
                    title: 'បង់ប្រាក់ KHQR',
                    active: _step == 1,
                    done: _isPaid,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (_step == 0) ...[
            _buildShippingStep(cart),
          ] else ...[
            _buildPaymentStep(cart, khrAmount),
          ],
        ],
      ),
    );
  }

  Widget _stepPill({
    required int index,
    required String title,
    required bool active,
    required bool done,
  }) {
    final color = done
        ? AppColors.success
        : (active ? AppColors.primaryLight : AppColors.textSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: active ? AppColors.primary.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: active ? Border.all(color: AppColors.primary.withValues(alpha: 0.4)) : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.looks_one_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$index. $title',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active || done ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShippingStep(CartProvider cart) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'សូមបំពេញព័ត៌មានអ្នកទទួលឱ្យបានត្រឹមត្រូវមុននឹងបង់ប្រាក់',
                style: TextStyle(fontSize: 13, color: AppColors.primaryLight, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              const Text('ឈ្មោះពេញអ្នកទទួល *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  hintText: 'ឧ. Sok Dara',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              const Text('លេខទូរស័ព្ទទំនាក់ទំនង *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: 'ឧ. 012 345 678',
                  prefixIcon: Icon(Icons.phone_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              const Text('រាជធានី / ខេត្ត *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _selectedCity,
                dropdownColor: AppColors.bgCard,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.location_city_outlined, size: 20),
                ),
                items: _cities
                    .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13.5))))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCity = val);
                },
              ),
              const SizedBox(height: 14),
              const Text('អាសយដ្ឋានដឹកជញ្ជូនលម្អិត *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'ផ្ទះលេខ, ផ្លូវ, សង្កាត់, ខណ្ឌ (ឬទីតាំងសម្គាល់)',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              const Text('ម៉ូដែលម៉ូតូ ឬរថយន្ត (ជម្រើសបន្ថែម)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _vehicleCtrl,
                decoration: const InputDecoration(
                  hintText: 'ឧ. Honda CB650R 2024 / Ford Raptor',
                  prefixIcon: Icon(Icons.directions_car_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              const Text('កំណត់ចំណាំបន្ថែម (ជម្រើសបន្ថែម)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'ឧ. សូមទូរស័ព្ទមកមុនពេលដឹកជញ្ជូន ៣០ នាទី...',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('សរុប (${cart.itemCount} មុខ + ដឹកជញ្ជូន)',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              Text(
                '\$${cart.total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primaryLight,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: cart.isEmpty ? null : _proceedToPayment,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('បន្តទៅការបង់ប្រាក់ (Continue to Payment)'),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPaymentStep(CartProvider cart, int khrAmount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Confirmed Shipping Info Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_nameCtrl.text.trim()} • ${_phoneCtrl.text.trim()}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_addressCtrl.text.trim()}, $_selectedCity',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _step = 0),
                child: const Text('កែសម្រួល', style: TextStyle(color: AppColors.primaryLight)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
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
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _submitting || cart.isEmpty || (_paymentMethod == 'khqr' && !_isPaid)
                ? null
                : _submitOrder,
            icon: _submitting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Icon(
                    _paymentMethod == 'khqr' && !_isPaid
                        ? Icons.lock_clock_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 19,
                  ),
            label: Text(_paymentMethod == 'khqr'
                ? (_isPaid ? 'បានទូទាត់ជោគជ័យ! បញ្ចប់ការបញ្ជាទិញ' : 'កំពុងរង់ចាំ Auto-Verify ពីធនាគារ...')
                : 'បញ្ជាក់ការបញ្ជាទិញ (COD)'),
          ),
        ),
        const SizedBox(height: 12),
      ],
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
