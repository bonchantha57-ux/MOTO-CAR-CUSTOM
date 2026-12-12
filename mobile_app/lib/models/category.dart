class CategoryModel {
  final int id;
  final String name;
  final String slug;
  final String description;
  final int productsCount;

  CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.productsCount,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      productsCount: int.tryParse(json['products_count']?.toString() ?? '0') ?? 0,
    );
  }
}
