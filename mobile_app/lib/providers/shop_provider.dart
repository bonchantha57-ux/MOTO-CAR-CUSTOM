import 'package:flutter/material.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class ShopProvider extends ChangeNotifier {
  List<Product> _products = [];
  List<CategoryModel> _categories = [];
  bool _isLoading = false;
  String? _error;

  String _searchQuery = '';
  String? _selectedCategorySlug;
  String _sortBy = 'latest';

  List<Product> get products => _products;
  List<CategoryModel> get categories => _categories;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  String? get selectedCategorySlug => _selectedCategorySlug;
  String get sortBy => _sortBy;

  Future<void> loadInitialData() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        ApiService.getCategories(),
        ApiService.getProducts(
          query: _searchQuery,
          category: _selectedCategorySlug,
          sort: _sortBy,
        ),
      ]);
      _categories = results[0] as List<CategoryModel>;
      _products = results[1] as List<Product>;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchProducts({
    String? query,
    String? categorySlug,
    bool clearCategory = false,
    String? sort,
  }) async {
    if (query != null) _searchQuery = query;
    if (clearCategory) {
      _selectedCategorySlug = null;
    } else if (categorySlug != null) {
      _selectedCategorySlug = categorySlug;
    }
    if (sort != null) _sortBy = sort;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _products = await ApiService.getProducts(
        query: _searchQuery,
        category: _selectedCategorySlug,
        sort: _sortBy,
      );
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
