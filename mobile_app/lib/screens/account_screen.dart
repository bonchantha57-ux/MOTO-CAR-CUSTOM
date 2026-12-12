import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/order.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _isRegisterMode = false;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  List<OrderModel> _orders = [];
  bool _loadingOrders = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.read<AuthProvider>().isAuthenticated) {
        _loadOrders();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() => _loadingOrders = true);
    try {
      final list = await ApiService.getMyOrders();
      if (mounted) setState(() => _orders = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOrders = false);
    }
  }

  Future<void> _submitAuth() async {
    final auth = context.read<AuthProvider>();
    bool ok;
    if (_isRegisterMode) {
      ok = await auth.register(
        name: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passCtrl.text,
        phone: _phoneCtrl.text,
      );
    } else {
      ok = await auth.login(_emailCtrl.text, _passCtrl.text);
    }

    if (ok && mounted) {
      _loadOrders();
    } else if (auth.error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error!), backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('គណនីរបស់ខ្ញុំ', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (auth.isAuthenticated)
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
              tooltip: 'ចាកចេញ',
              onPressed: () async {
                await auth.logout();
                setState(() => _orders = []);
              },
            ),
        ],
      ),
      body: auth.isAuthenticated ? _buildProfileView(auth) : _buildAuthForm(auth),
    );
  }

  Widget _buildAuthForm(AuthProvider auth) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded, size: 44, color: AppColors.primaryLight),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _isRegisterMode ? 'បង្កើតគណនីថ្មី' : 'ចូលគណនី MotoCar Custom',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 20),
        if (_isRegisterMode) ...[
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(hintText: 'ឈ្មោះពេញ', prefixIcon: Icon(Icons.badge_outlined)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'លេខទូរស័ព្ទ', prefixIcon: Icon(Icons.phone_outlined)),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(hintText: 'អ៊ីមែល (Email)', prefixIcon: Icon(Icons.email_outlined)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passCtrl,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'ពាក្យសម្ងាត់ (Password)', prefixIcon: Icon(Icons.lock_outline)),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: auth.isLoading ? null : _submitAuth,
            child: auth.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(_isRegisterMode ? 'ចុះឈ្មោះ' : 'ចូលគណនី'),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => setState(() => _isRegisterMode = !_isRegisterMode),
          child: Text(
            _isRegisterMode ? 'មានគណនីរួចហើយ? ចូលគណនី' : 'មិនទាន់មានគណនី? ចុះឈ្មោះថ្មី',
            style: const TextStyle(color: AppColors.primaryLight),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileView(AuthProvider auth) {
    final user = auth.user!;
    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.primaryDark,
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'M',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text(user.email, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      if (user.phone != null && user.phone!.isNotEmpty)
                        Text(user.phone!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('ប្រវត្តិការបញ្ជាទិញរបស់ខ្ញុំ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          if (_loadingOrders)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_orders.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Center(
                child: Text('មិនទាន់មានប្រវត្តិការបញ្ជាទិញនៅឡើយទេ',
                    style: TextStyle(color: AppColors.textSecondary)),
              ),
            )
          else
            ..._orders.map(
              (o) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.orderNumber,
                            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryLight)),
                        const SizedBox(height: 4),
                        Text('ស្ថានភាព៖ ${o.status.toUpperCase()}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                    Text(
                      '\$${o.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
