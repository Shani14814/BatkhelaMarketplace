enum OrderStatus {
  placed,
  accepted,
  preparing,
  readyForPickup,
  outForDelivery,
  delivered,
  cancelled;

  static OrderStatus fromString(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return OrderStatus.accepted;
      case 'preparing':
        return OrderStatus.preparing;
      case 'ready_for_pickup':
        return OrderStatus.readyForPickup;
      case 'out_for_delivery':
        return OrderStatus.outForDelivery;
      case 'delivered':
        return OrderStatus.delivered;
      case 'cancelled':
        return OrderStatus.cancelled;
      case 'placed':
      default:
        return OrderStatus.placed;
    }
  }

  String toDbString() {
    switch (this) {
      case OrderStatus.accepted:
        return 'accepted';
      case OrderStatus.preparing:
        return 'preparing';
      case OrderStatus.readyForPickup:
        return 'ready_for_pickup';
      case OrderStatus.outForDelivery:
        return 'out_for_delivery';
      case OrderStatus.delivered:
        return 'delivered';
      case OrderStatus.cancelled:
        return 'cancelled';
      case OrderStatus.placed:
        return 'placed';
    }
  }

  String get displayName {
    switch (this) {
      case OrderStatus.placed:
        return 'Order Placed';
      case OrderStatus.accepted:
        return 'Accepted by Store';
      case OrderStatus.preparing:
        return 'Preparing Food/Items';
      case OrderStatus.readyForPickup:
        return 'Ready for Rider';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class OrderItem {
  final String id;
  final String orderId;
  final String? productId;
  final String productName;
  final double unitPrice;
  final int quantity;
  final double totalPrice;

  const OrderItem({
    required this.id,
    required this.orderId,
    this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.totalPrice,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] as String,
      orderId: json['order_id'] as String,
      productId: json['product_id'] as String?,
      productName: json['product_name'] as String? ?? '',
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      totalPrice: (json['total_price'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'order_id': orderId,
      'product_id': productId,
      'product_name': productName,
      'unit_price': unitPrice,
      'quantity': quantity,
      'total_price': totalPrice,
    };
  }
}

class MarketplaceOrder {
  final String id;
  final int? orderNumber;
  final String customerId;
  final String? customerPhone;
  final String vendorId;
  final double subtotal;
  final double deliveryFee;
  final double platformFee;
  final double totalAmount;
  final OrderStatus status;
  final String paymentMethod;
  final String paymentStatus;
  final String? paymentTid;
  final String? paymentProofUrl;
  final double? distanceKm;
  final String deliveryAddress;
  final double? deliveryLat;
  final double? deliveryLng;
  final double? riderLat;
  final double? riderLng;
  final double? riderHeading;
  final String? riderLocationName;
  final DateTime? riderUpdatedAt;
  final double? storeLat;
  final double? storeLng;
  final String? storeName;
  final String? storeAddress;
  final String? assignedRiderId;
  final String? assignedRiderName;
  final String? riderPhone;
  final DateTime? assignedAt;
  final String? deliveryAssignmentType; // 'vendor_self' or 'rider'
  final String? customerNotes;
  final List<OrderItem> items;
  final DateTime createdAt;

  const MarketplaceOrder({
    required this.id,
    this.orderNumber,
    required this.customerId,
    this.customerPhone,
    required this.vendorId,
    required this.subtotal,
    this.deliveryFee = 0.0,
    this.platformFee = 0.0,
    required this.totalAmount,
    required this.status,
    this.paymentMethod = 'jazzcash',
    this.paymentStatus = 'pending_verification',
    this.paymentTid,
    this.paymentProofUrl,
    this.distanceKm,
    required this.deliveryAddress,
    this.deliveryLat,
    this.deliveryLng,
    this.riderLat,
    this.riderLng,
    this.riderHeading,
    this.riderLocationName,
    this.riderUpdatedAt,
    this.storeLat,
    this.storeLng,
    this.storeName,
    this.storeAddress,
    this.assignedRiderId,
    this.assignedRiderName,
    this.riderPhone,
    this.assignedAt,
    this.deliveryAssignmentType,
    this.customerNotes,
    this.items = const [],
    required this.createdAt,
  });

  MarketplaceOrder copyWith({
    String? customerPhone,
    OrderStatus? status,
    String? paymentMethod,
    String? paymentStatus,
    String? paymentTid,
    String? paymentProofUrl,
    double? distanceKm,
    String? deliveryAddress,
    double? deliveryLat,
    double? deliveryLng,
    double? riderLat,
    double? riderLng,
    double? riderHeading,
    String? riderLocationName,
    DateTime? riderUpdatedAt,
    double? storeLat,
    double? storeLng,
    String? storeName,
    String? storeAddress,
    String? assignedRiderId,
    String? assignedRiderName,
    String? riderPhone,
    DateTime? assignedAt,
    String? deliveryAssignmentType,
  }) {
    return MarketplaceOrder(
      id: id,
      orderNumber: orderNumber,
      customerId: customerId,
      customerPhone: customerPhone ?? this.customerPhone,
      vendorId: vendorId,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      platformFee: platformFee,
      totalAmount: totalAmount,
      status: status ?? this.status,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentTid: paymentTid ?? this.paymentTid,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      distanceKm: distanceKm ?? this.distanceKm,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliveryLat: deliveryLat ?? this.deliveryLat,
      deliveryLng: deliveryLng ?? this.deliveryLng,
      riderLat: riderLat ?? this.riderLat,
      riderLng: riderLng ?? this.riderLng,
      riderHeading: riderHeading ?? this.riderHeading,
      riderLocationName: riderLocationName ?? this.riderLocationName,
      riderUpdatedAt: riderUpdatedAt ?? this.riderUpdatedAt,
      storeLat: storeLat ?? this.storeLat,
      storeLng: storeLng ?? this.storeLng,
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      assignedRiderId: assignedRiderId ?? this.assignedRiderId,
      assignedRiderName: assignedRiderName ?? this.assignedRiderName,
      riderPhone: riderPhone ?? this.riderPhone,
      assignedAt: assignedAt ?? this.assignedAt,
      deliveryAssignmentType: deliveryAssignmentType ?? this.deliveryAssignmentType,
      customerNotes: customerNotes,
      items: items,
      createdAt: createdAt,
    );
  }

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json, {List<OrderItem> items = const []}) {
    final parsedItems = items.isNotEmpty
        ? items
        : (json['items'] is List)
            ? (json['items'] as List)
                .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList()
            : const <OrderItem>[];
    final rawRiderId = (json['assigned_rider_id'] ?? json['rider_id'])?.toString().trim();
    final rawRiderName = (json['assigned_rider_name'] ?? json['rider_name'])?.toString().trim();
    final rawRiderPhone = json['rider_phone']?.toString().trim();
    final rawCustomerPhone = json['customer_phone']?.toString().trim();
    final rawAssignedAt = json['assigned_at']?.toString();
    return MarketplaceOrder(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['order_number'] as num?)?.toInt(),
      customerId: (json['customer_id'] ?? '').toString(),
      customerPhone: (rawCustomerPhone != null && rawCustomerPhone.isNotEmpty) ? rawCustomerPhone : null,
      vendorId: (json['vendor_id'] ?? '').toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0.0,
      platformFee: (json['platform_fee'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      status: OrderStatus.fromString((json['status'] ?? 'placed').toString()),
      paymentMethod: (json['payment_method'] ?? 'jazzcash').toString(),
      paymentStatus: (json['payment_status'] ?? 'pending_verification').toString(),
      paymentTid: json['payment_tid']?.toString(),
      paymentProofUrl: json['payment_proof_url']?.toString(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      deliveryAddress: (json['delivery_address'] ?? '').toString(),
      deliveryLat: (json['delivery_lat'] as num?)?.toDouble() ?? (json['customer_lat'] as num?)?.toDouble(),
      deliveryLng: (json['delivery_lng'] as num?)?.toDouble() ?? (json['customer_lng'] as num?)?.toDouble(),
      riderLat: (json['rider_lat'] as num?)?.toDouble(),
      riderLng: (json['rider_lng'] as num?)?.toDouble(),
      riderHeading: (json['rider_heading'] as num?)?.toDouble(),
      riderLocationName: json['rider_location_name']?.toString(),
      riderUpdatedAt: json['rider_updated_at'] != null
          ? DateTime.tryParse(json['rider_updated_at'].toString())
          : null,
      storeLat: (json['store_lat'] as num?)?.toDouble(),
      storeLng: (json['store_lng'] as num?)?.toDouble(),
      storeName: json['store_name']?.toString(),
      storeAddress: json['store_address']?.toString(),
      assignedRiderId: (rawRiderId != null && rawRiderId.isNotEmpty) ? rawRiderId : null,
      assignedRiderName: (rawRiderName != null && rawRiderName.isNotEmpty) ? rawRiderName : null,
      riderPhone: (rawRiderPhone != null && rawRiderPhone.isNotEmpty) ? rawRiderPhone : null,
      assignedAt: rawAssignedAt != null ? DateTime.tryParse(rawAssignedAt) : null,
      deliveryAssignmentType: json['delivery_assignment_type']?.toString(),
      customerNotes: json['customer_notes']?.toString(),
      items: parsedItems,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'order_number': orderNumber,
      'customer_id': customerId,
      if (customerPhone != null) 'customer_phone': customerPhone,
      'vendor_id': vendorId,
      'subtotal': subtotal,
      'delivery_fee': deliveryFee,
      'platform_fee': platformFee,
      'total_amount': totalAmount,
      'status': status.toDbString(),
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      if (paymentTid != null) 'payment_tid': paymentTid,
      if (paymentProofUrl != null) 'payment_proof_url': paymentProofUrl,
      if (distanceKm != null) 'distance_km': distanceKm,
      'delivery_address': deliveryAddress,
      'delivery_lat': deliveryLat,
      'delivery_lng': deliveryLng,
      'rider_lat': riderLat,
      'rider_lng': riderLng,
      'rider_heading': riderHeading,
      if (riderLocationName != null) 'rider_location_name': riderLocationName,
      if (riderUpdatedAt != null) 'rider_updated_at': riderUpdatedAt!.toIso8601String(),
      if (storeLat != null) 'store_lat': storeLat,
      if (storeLng != null) 'store_lng': storeLng,
      if (storeName != null) 'store_name': storeName,
      if (storeAddress != null) 'store_address': storeAddress,
      'assigned_rider_id': assignedRiderId,
      if (assignedRiderId != null) 'rider_id': assignedRiderId,
      'assigned_rider_name': assignedRiderName,
      if (assignedRiderName != null) 'rider_name': assignedRiderName,
      if (riderPhone != null) 'rider_phone': riderPhone,
      if (assignedAt != null) 'assigned_at': assignedAt!.toIso8601String(),
      'delivery_assignment_type': deliveryAssignmentType,
      'customer_notes': customerNotes,
      'items': items.map((i) => i.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}
