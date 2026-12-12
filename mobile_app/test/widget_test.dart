import 'package:flutter_test/flutter_test.dart';
import 'package:motocar_custom_app/config/api_config.dart';

void main() {
  test('ApiConfig resolves relative and absolute URLs cleanly', () {
    expect(
      ApiConfig.resolveImageUrl('/images/exhaust-akrapovic.jpg'),
      'https://moto-car-custom-ten.vercel.app/images/exhaust-akrapovic.jpg',
    );
    expect(
      ApiConfig.resolveImageUrl('https://example.com/a.jpg'),
      'https://example.com/a.jpg',
    );
  });
}
