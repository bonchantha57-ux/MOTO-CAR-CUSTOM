class OrderStep {
  final int step;
  final String title;
  final String desc;
  final String time;
  final bool done;
  final bool active;
  final bool cancelled;

  OrderStep({
    required this.step,
    required this.title,
    required this.desc,
    required this.time,
    required this.done,
    required this.active,
    required this.cancelled,
  });

  factory OrderStep.fromJson(Map<String, dynamic> json) {
    return OrderStep(
      step: int.tryParse(json['step']?.toString() ?? '0') ?? 0,
      title: (json['title'] ?? '').toString(),
      desc: (json['desc'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      done: json['done'] == true,
      active: json['active'] == true,
      cancelled: json['cancelled'] == true,
    );
  }
}

class OrderItemSummary {
  final String productName;
  final String productSku;
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  OrderItemSummary({
    required this.productName,
    required this.productSku,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
  });

  factory OrderItemSummary.fromJson(Map<String, dynamic> json) {
    return OrderItemSummary(
      productName: (json['product_name'] ?? 'Part').toString(),
      productSku: (json['product_sku'] ?? '').toString(),
      quantity: int.tryParse(json['quantity']?.toString() ?? '1') ?? 1,
      unitPrice: double.tryParse(json['unit_price']?.toString() ?? '0') ?? 0,
      totalPrice: double.tryParse(json['total_price']?.toString() ?? '0') ?? 0,
    );
  }
}

class OrderModel {
  final int id;
  final String orderNumber;
  final String trackingNumber;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double totalAmount;
  final String courierName;
  final String createdAt;
  final List<OrderItemSummary> items;
  final List<OrderStep> steps;

  OrderModel({
    required this.id,
    required this.orderNumber,
    required this.trackingNumber,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.totalAmount,
    required this.courierName,
    required this.createdAt,
    required this.items,
    this.steps = const [],
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    final rawSteps = (json['steps'] as List?) ?? [];

    return OrderModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      orderNumber: (json['order_number'] ?? '').toString(),
      trackingNumber: (json['tracking_number'] ?? '').toString(),
      status: (json['status'] ?? json['order_status'] ?? 'confirmed').toString(),
      paymentMethod: (json['payment_method'] ?? 'khqr').toString(),
      paymentStatus: (json['payment_status'] ?? 'paid').toString(),
      totalAmount: double.tryParse(json['total_amount']?.toString() ?? '0') ?? 0,
      courierName: (json['courier_name'] ?? 'Apex Express').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      items: rawItems
          .map((e) => OrderItemSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      steps: rawSteps
          .map((e) => OrderStep.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
