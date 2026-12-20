class ApiConfig {
  /// Live Render Backend API (shared with the MotoCar Custom web app)
  static const String baseUrl = 'https://motocar-custom-api-jmzn.onrender.com/api';

  /// Live Vercel Frontend URL for resolving relative product/brand images (e.g. /images/...)
  static const String webAssetBaseUrl = 'https://moto-car-custom-ten.vercel.app';

  /// Resolve relative or absolute image URLs cleanly for mobile Image widgets
  static String resolveImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) {
      return 'https://images.unsplash.com/photo-1558981403-c5f9899a28bc?auto=format&fit=crop&w=800&q=80';
    }
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/storage/')) {
      return 'https://motocar-custom-api-jmzn.onrender.com$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return '$webAssetBaseUrl$trimmed';
    }
    return '$webAssetBaseUrl/$trimmed';
  }
}
