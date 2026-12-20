import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user.dart';

class ApiService {
  static String? _token;

  static void setToken(String? token) {
    _token = token;
  }

  static Map<String, String> _headers() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body is Map<String, dynamic> ? body : {'data': body};
    }
    final msg = (body is Map && body['message'] != null)
        ? body['message'].toString()
        : 'Request failed (${response.statusCode})';
    throw Exception(msg);
  }

  // -------------------- PRODUCTS & CATEGORIES --------------------

  static Future<List<Product>> getProducts({
    String? query,
    String? category,
    String sort = 'latest',
    int perPage = 20,
  }) async {
    final params = <String, String>{
      'per_page': perPage.toString(),
      'sort': sort,
    };
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (category != null && category.trim().isNotEmpty) {
      params['category'] = category.trim();
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/products')
        .replace(queryParameters: params);
    final res = await http.get(uri, headers: _headers());
    final data = _decodeResponse(res);
    final list = (data['data'] as List?) ?? [];
    return list
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<Product> getProductDetail(String slug) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/products/$slug');
    final res = await http.get(uri, headers: _headers());
    final data = _decodeResponse(res);
    final raw = data['product'] ?? data['data'] ?? data;
    return Product.fromJson(Map<String, dynamic>.from(raw));
  }

  static Future<List<CategoryModel>> getCategories() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/categories');
    final res = await http.get(uri, headers: _headers());
    final data = _decodeResponse(res);
    final list = (data['data'] as List?) ?? [];
    return list
        .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  // -------------------- AUTHENTICATION --------------------

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/login');
    final res = await http.post(
      uri,
      headers: _headers(),
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );
    final data = _decodeResponse(res);
    return {
      'token': data['token']?.toString() ?? '',
      'user': UserModel.fromJson(Map<String, dynamic>.from(data['user'])),
    };
  }

  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/register');
    final res = await http.post(
      uri,
      headers: _headers(),
      body: jsonEncode({
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'phone': phone?.trim(),
      }),
    );
    final data = _decodeResponse(res);
    return {
      'token': data['token']?.toString() ?? '',
      'user': UserModel.fromJson(Map<String, dynamic>.from(data['user'])),
    };
  }

  static Future<void> logout() async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/auth/logout');
      await http.post(uri, headers: _headers());
    } catch (_) {}
  }

  // -------------------- ORDERS & TRACKING --------------------

  static Future<OrderModel> checkout({
    required List<Map<String, dynamic>> items,
    required double subtotal,
    required double shippingFee,
    required double totalAmount,
    required String paymentMethod,
    String? paymentSessionId,
    String? paymentReference,
    String? notes,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/orders');
    final res = await http.post(
      uri,
      headers: _headers(),
      body: jsonEncode({
        'items': items,
        'subtotal': subtotal,
        'shipping_fee': shippingFee,
        'total_amount': totalAmount,
        'payment_method': paymentMethod,
        if (paymentSessionId != null && paymentSessionId.isNotEmpty)
          'payment_session_id': paymentSessionId,
        if (paymentReference != null && paymentReference.isNotEmpty)
          'payment_reference': paymentReference,
        'order_type': 'b2c',
        'notes': notes ?? 'Mobile App Order (MotoCar Custom Flutter)',
      }),
    );
    final data = _decodeResponse(res);
    return OrderModel.fromJson(Map<String, dynamic>.from(data['data']));
  }

  static Future<OrderModel> trackOrder(String orderNumber) async {
    final clean = Uri.encodeComponent(orderNumber.trim());
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/orders/track/$clean');
    final res = await http.get(uri, headers: _headers());
    final data = _decodeResponse(res);
    final raw = Map<String, dynamic>.from(data['data'] ?? data['order'] ?? data);
    if (data['steps'] != null && raw['steps'] == null) {
      raw['steps'] = data['steps'];
    }
    if (data['items'] != null && raw['items'] == null) {
      raw['items'] = data['items'];
    }
    return OrderModel.fromJson(raw);
  }

  static Future<List<OrderModel>> getMyOrders() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/account/orders');
    final res = await http.get(uri, headers: _headers());
    final data = _decodeResponse(res);
    final list = (data['data'] as List?) ?? [];
    return list
        .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  // -------------------- REAL ABA KHQR AUTO-PAYMENT --------------------

  static Future<Map<String, dynamic>> generateKhqr({
    required String amount,
    required String orderId,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/payment/khqr/generate');
    final res = await http.post(
      uri,
      headers: _headers(),
      body: jsonEncode({
        'amount': amount,
        'order_id': orderId,
      }),
    );
    return _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> checkKhqrStatus(String sessionId) async {
    final clean = Uri.encodeComponent(sessionId);
    final uri = Uri.parse('${ApiConfig.baseUrl}/v1/payment/khqr/status/$clean');
    final res = await http.get(uri, headers: _headers());
    return _decodeResponse(res);
  }
}
