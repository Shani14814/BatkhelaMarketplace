import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../models/product.dart';

/// Single item in the Customer's shopping cart
class CartItem {
  final Product product;
  int quantity;
  final String vendorId;
  final String vendorName;
  final String? specialInstructions;

  CartItem({
    required this.product,
    this.quantity = 1,
    required this.vendorId,
    required this.vendorName,
    this.specialInstructions,
  });

  double get unitPrice => product.effectivePrice;
  double get totalPrice => unitPrice * quantity;

  CartItem copyWith({
    Product? product,
    int? quantity,
    String? vendorId,
    String? vendorName,
    String? specialInstructions,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      specialInstructions: specialInstructions ?? this.specialInstructions,
    );
  }
}

/// Central Shopping Cart State Controller for Batkhela Marketplace
class CartController {
  static final CartController instance = CartController._internal();
  CartController._internal();

  /// Reactive notifier holding current items in cart
  final ValueNotifier<List<CartItem>> itemsNotifier = ValueNotifier<List<CartItem>>([]);

  /// Reactive counter bumped when admin platform settings or delivery distance change
  final ValueNotifier<int> settingsRevisionNotifier = ValueNotifier<int>(0);

  double _baseDeliveryFee = 50.0;
  double _perKmDeliveryFee = 15.0;
  double _freeDeliveryThreshold = 1500.0;
  double _configuredPlatformFee = 20.0;
  double _defaultCommissionPercent = 10.0;
  double? _estimatedDistanceKm;

  String jazzcashTitle = 'Batkhela Marketplace';
  String jazzcashNumber = '0300-0000000';
  String easypaisaTitle = 'Batkhela Marketplace';
  String easypaisaNumber = '0345-0000000';

  double get baseDeliveryFee => _baseDeliveryFee;
  double get perKmDeliveryFee => _perKmDeliveryFee;
  double get freeDeliveryThreshold => _freeDeliveryThreshold;
  double get configuredPlatformFee => _configuredPlatformFee;
  double get defaultCommissionPercent => _defaultCommissionPercent;
  double? get estimatedDistanceKm => _estimatedDistanceKm;

  List<CartItem> get items => List.unmodifiable(itemsNotifier.value);
  bool get isEmpty => itemsNotifier.value.isEmpty;
  bool get isNotEmpty => itemsNotifier.value.isNotEmpty;

  int get totalItemCount => itemsNotifier.value.fold(0, (sum, i) => sum + i.quantity);

  double get subtotal => itemsNotifier.value.fold(0.0, (sum, i) => sum + i.totalPrice);

  /// Distance-aware delivery fee synchronized from btk_platform_settings
  double get deliveryFee {
    if (subtotal == 0) return 0.0;
    if (_freeDeliveryThreshold > 0 && subtotal >= _freeDeliveryThreshold) {
      return 0.0;
    }
    var fee = _baseDeliveryFee;
    final dist = _estimatedDistanceKm;
    if (dist != null && dist > 2.0 && _perKmDeliveryFee > 0) {
      fee += (dist - 2.0) * _perKmDeliveryFee;
    }
    return fee.roundToDouble();
  }

  /// Dynamic platform fee synchronized from btk_platform_settings
  double get platformFee => subtotal == 0 ? 0.0 : _configuredPlatformFee;

  double get totalAmount => subtotal == 0 ? 0.0 : subtotal + deliveryFee + platformFee;

  /// Updates fee thresholds and merchant payout accounts from MySQL btk_platform_settings
  void applyPlatformSettings(Map<String, dynamic> raw) {
    final baseFee = raw['baseDeliveryFee'] ?? raw['base_delivery_fee'];
    final perKmFee = raw['perKmDeliveryFee'] ?? raw['per_km_delivery_fee'];
    final freeThreshold = raw['freeDeliveryThreshold'] ?? raw['free_delivery_threshold'];
    final platFee = raw['platformFee'] ?? raw['platform_fee'];
    final commPct = raw['platformCommissionPercent'] ?? raw['default_commission_rate'];
    final jcTitle = raw['jazzcashTitle'] ?? raw['jazzcash_title'];
    final jcNumber = raw['jazzcashNumber'] ?? raw['jazzcash_number'];
    final epTitle = raw['easypaisaTitle'] ?? raw['easypaisa_title'];
    final epNumber = raw['easypaisaNumber'] ?? raw['easypaisa_number'];

    if (baseFee is num) _baseDeliveryFee = math.max(0.0, baseFee.toDouble());
    if (perKmFee is num) _perKmDeliveryFee = math.max(0.0, perKmFee.toDouble());
    if (freeThreshold is num) _freeDeliveryThreshold = math.max(0.0, freeThreshold.toDouble());
    if (platFee is num) _configuredPlatformFee = math.max(0.0, platFee.toDouble());
    if (commPct is num) _defaultCommissionPercent = commPct.toDouble().clamp(0.0, 100.0);
    if (jcTitle != null && jcTitle.toString().trim().isNotEmpty) {
      jazzcashTitle = jcTitle.toString().trim();
    }
    if (jcNumber != null && jcNumber.toString().trim().isNotEmpty) {
      jazzcashNumber = jcNumber.toString().trim();
    }
    if (epTitle != null && epTitle.toString().trim().isNotEmpty) {
      easypaisaTitle = epTitle.toString().trim();
    }
    if (epNumber != null && epNumber.toString().trim().isNotEmpty) {
      easypaisaNumber = epNumber.toString().trim();
    }
    settingsRevisionNotifier.value++;
  }

  /// Calculates road/Haversine distance in KM matching backend place_order logic
  void updateDeliveryCoordinates({
    required double storeLat,
    required double storeLng,
    required double customerLat,
    required double customerLng,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = (customerLat - storeLat) * (math.pi / 180.0);
    final dLng = (customerLng - storeLng) * (math.pi / 180.0);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(storeLat * (math.pi / 180.0)) *
            math.cos(customerLat * (math.pi / 180.0)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));
    _estimatedDistanceKm = double.parse((earthRadiusKm * c).toStringAsFixed(2));
    settingsRevisionNotifier.value++;
  }

  void setEstimatedDistanceKm(double? distanceKm) {
    _estimatedDistanceKm = distanceKm;
    settingsRevisionNotifier.value++;
  }

  void resetSettingsToDefaults() {
    _baseDeliveryFee = 50.0;
    _perKmDeliveryFee = 15.0;
    _freeDeliveryThreshold = 1500.0;
    _configuredPlatformFee = 20.0;
    _defaultCommissionPercent = 10.0;
    _estimatedDistanceKm = null;
    jazzcashTitle = 'Batkhela Marketplace';
    jazzcashNumber = '0300-0000000';
    easypaisaTitle = 'Batkhela Marketplace';
    easypaisaNumber = '0345-0000000';
    settingsRevisionNotifier.value++;
  }

  String? get currentVendorId => itemsNotifier.value.isEmpty ? null : itemsNotifier.value.first.vendorId;
  String? get currentVendorName => itemsNotifier.value.isEmpty ? null : itemsNotifier.value.first.vendorName;

  /// Add product to cart. Returns true if added, false if item from another vendor and prompt needed.
  bool addItem(
    Product product, {
    int quantity = 1,
    required String vendorId,
    required String vendorName,
    String? specialInstructions,
    bool clearIfDifferentVendor = false,
  }) {
    if (quantity <= 0) return false;

    var currentList = List<CartItem>.from(itemsNotifier.value);

    // If cart has items from another store
    if (currentList.isNotEmpty && currentList.first.vendorId != vendorId) {
      if (!clearIfDifferentVendor) {
        return false;
      }
      currentList.clear();
    }

    final existingIndex = currentList.indexWhere((i) => i.product.id == product.id);
    if (existingIndex >= 0) {
      currentList[existingIndex].quantity += quantity;
      if (specialInstructions != null && specialInstructions.isNotEmpty) {
        currentList[existingIndex] = currentList[existingIndex].copyWith(
          specialInstructions: specialInstructions,
        );
      }
    } else {
      currentList.add(
        CartItem(
          product: product,
          quantity: quantity,
          vendorId: vendorId,
          vendorName: vendorName,
          specialInstructions: specialInstructions,
        ),
      );
    }

    itemsNotifier.value = currentList;
    return true;
  }

  void updateQuantity(String productId, int delta) {
    var currentList = List<CartItem>.from(itemsNotifier.value);
    final index = currentList.indexWhere((i) => i.product.id == productId);
    if (index >= 0) {
      final newQty = currentList[index].quantity + delta;
      if (newQty <= 0) {
        currentList.removeAt(index);
      } else {
        currentList[index].quantity = newQty;
      }
      itemsNotifier.value = currentList;
    }
  }

  void removeItem(String productId) {
    var currentList = List<CartItem>.from(itemsNotifier.value);
    currentList.removeWhere((i) => i.product.id == productId);
    itemsNotifier.value = currentList;
  }

  void clear() {
    itemsNotifier.value = [];
  }
}
