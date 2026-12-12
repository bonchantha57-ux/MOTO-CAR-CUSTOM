import '../config/api_config.dart';

class Product {
  final int id;
  final String name;
  final String slug;
  final String sku;
  final String shortDescription;
  final String description;
  final String thumbnail;
  final double b2cPrice;
  final double? b2bPrice;
  final double? compareAtPrice;
  final int stockQuantity;
  final String categoryName;
  final String categorySlug;
  final String brandName;
  final double ratingAverage;
  final int ratingCount;
  final bool isFeatured;
  final String? badge;

  Product({
    required this.id,
    required this.name,
    required this.slug,
    required this.sku,
    required this.shortDescription,
    required this.description,
    required this.thumbnail,
    required this.b2cPrice,
    this.b2bPrice,
    this.compareAtPrice,
    required this.stockQuantity,
    required this.categoryName,
    required this.categorySlug,
    required this.brandName,
    required this.ratingAverage,
    required this.ratingCount,
    required this.isFeatured,
    this.badge,
  });

  static double _parseDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }

  static int _parseInt(dynamic value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? fallback;
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: _parseInt(json['id']),
      name: (json['name'] ?? 'Performance Part').toString(),
      slug: (json['slug'] ?? '').toString(),
      sku: (json['sku'] ?? 'MCC-GEN').toString(),
      shortDescription: (json['short_description'] ?? '').toString(),
      description: (json['description'] ?? json['short_description'] ?? '').toString(),
      thumbnail: ApiConfig.resolveImageUrl(json['thumbnail']?.toString()),
      b2cPrice: _parseDouble(json['b2c_price']),
      b2bPrice: json['b2b_price'] != null ? _parseDouble(json['b2b_price']) : null,
      compareAtPrice: json['compare_at_price'] != null
          ? _parseDouble(json['compare_at_price'])
          : null,
      stockQuantity: _parseInt(json['stock_quantity'], 10),
      categoryName: (json['category_name'] ?? 'Parts').toString(),
      categorySlug: (json['category_slug'] ?? '').toString(),
      brandName: (json['brand_name'] ?? 'MotoCar').toString(),
      ratingAverage: _parseDouble(json['rating_average'], 4.9),
      ratingCount: _parseInt(json['rating_count'], 12),
      isFeatured: json['is_featured'] == true || json['is_featured'] == 1,
      badge: json['badge']?.toString(),
    );
  }
}
