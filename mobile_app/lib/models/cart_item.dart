import 'product.dart';

class CartItem {
  final Product product;
  int quantity;

  CartItem({
    required this.product,
    this.quantity = 1,
  });

  double get lineTotal => product.b2cPrice * quantity;

  Map<String, dynamic> toOrderItemJson() => {
        'id': product.id,
        'product_id': product.id,
        'name': product.name,
        'sku': product.sku,
        'thumbnail': product.thumbnail,
        'price': product.b2cPrice,
        'quantity': quantity,
      };
}
