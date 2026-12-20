import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'customer_demo_data.dart';
import 'rider_demo_data.dart';

/// Rider Application Status
enum RiderApplicationStatus { pending, approved, rejected }

/// Rider model for Vendor Rider Hub & Order Dispatch
class DemoRiderApplication {
  final String id;
  final String name;
  final String phone;
  final String vehicleType;
  final String cnic;
  final double rating;
  final int completedDeliveries;
  final String assignedStoreId; // 'ALL' or specific store_id
  final String assignedStoreName;
  final String availabilityStatus; // 'free', 'out_for_delivery', 'offline'
  final double? lat;
  final double? lng;
  final String? locationName;
  final String? lastSeenAt;
  RiderApplicationStatus status;

  DemoRiderApplication({
    required this.id,
    required this.name,
    required this.phone,
    required this.vehicleType,
    required this.cnic,
    this.rating = 4.8,
    this.completedDeliveries = 142,
    this.assignedStoreId = 'ALL',
    this.assignedStoreName = 'All Vendors',
    this.availabilityStatus = 'free',
    this.lat,
    this.lng,
    this.locationName,
    this.lastSeenAt,
    this.status = RiderApplicationStatus.pending,
  });

  bool get isFree => availabilityStatus == 'free';
  bool get isOutForDelivery => availabilityStatus == 'out_for_delivery';
  bool get isOffline => availabilityStatus == 'offline';
}

/// Vendor Store Profile Model
class VendorStoreProfile {
  String name;
  String category;
  String phone;
  String address;
  String operatingHours;
  String? ownerName;
  String? cnic;
  String? logoUrl;
  String? bannerUrl;
  double? lat;
  double? lng;
  double deliveryRadiusKm;
  bool isOpen;
  bool isVerified;
  String applicationStatus; // 'submitted', 'approved', 'rejected'
  double rating;
  int reviewCount;

  VendorStoreProfile({
    required this.name,
    required this.category,
    required this.phone,
    required this.address,
    required this.operatingHours,
    this.ownerName = '',
    this.cnic = '',
    this.logoUrl,
    this.bannerUrl,
    this.lat,
    this.lng,
    this.deliveryRadiusKm = 5.0,
    this.isOpen = true,
    this.isVerified = false,
    this.applicationStatus = 'pending',
    this.rating = 5.0,
    this.reviewCount = 0,
  });
}

/// Centralized Vendor State Controller (STRICTLY EMPTY until synced from MySQL)
class VendorDemoController extends ChangeNotifier {
  static final VendorDemoController instance = VendorDemoController._();
  VendorDemoController._();

  String activeStoreId = '';

  // Store Profile (populated strictly from authenticated merchant's live MySQL record)
  final VendorStoreProfile store = VendorStoreProfile(
    name: 'Your Store',
    category: 'Restaurants & BBQ',
    phone: '',
    address: '',
    operatingHours: '09:00 AM – 11:00 PM (Daily)',
    ownerName: '',
    cnic: '',
    logoUrl: null,
    bannerUrl: null,
    isOpen: true,
    isVerified: false,
    applicationStatus: 'pending',
    rating: 5.0,
    reviewCount: 0,
  );

  bool get isCurrentVendorVerified => store.isVerified;

  /// Orders belonging strictly to the currently authenticated vendor's store
  List<MarketplaceOrder> get storeOrders =>
      orders.where((o) => o.vendorId == activeStoreId).toList();

  /// Locks vendor controller strictly to the authenticated vendor's store and verification status
  void lockToAuthenticatedStore({
    String? storeId,
    bool? isVerified,
    String? applicationStatus,
    bool notify = true,
  }) {
    final targetId = (storeId != null && storeId.isNotEmpty) ? storeId : activeStoreId;
    activeStoreId = targetId;

    final targetIndex = CustomerDemoData.stores.indexWhere((s) => s.id == targetId);
    if (targetIndex != -1) {
      final target = CustomerDemoData.stores[targetIndex];
      store.name = target.name;
      store.category = target.categoryName;
      store.phone = target.phone;
      store.address = target.address;
      store.operatingHours = target.operatingHours;
      store.ownerName = target.ownerName;
      store.logoUrl = target.logoUrl ?? target.imageUrl;
      store.bannerUrl = target.imageUrl;
      store.lat = target.lat;
      store.lng = target.lng;
      store.deliveryRadiusKm = target.deliveryRadiusKm;
      store.isOpen = target.isOpen;
      store.rating = target.rating;
      store.reviewCount = target.reviewCount;
      products
        ..clear()
        ..addAll(target.products);
    }

    if (isVerified != null) {
      store.isVerified = isVerified;
    }
    if (applicationStatus != null && applicationStatus.isNotEmpty) {
      store.applicationStatus = applicationStatus;
      store.isVerified =
          applicationStatus == 'approved' || applicationStatus == 'active';
    }
    if (notify) {
      notifyListeners();
    }
  }

  /// Switch active demo vendor store (Debug / Demo testing only)
  void switchActiveVendorStore(String storeId) {
    if (const bool.fromEnvironment('dart.vm.product')) return;
    final targetIndex = CustomerDemoData.stores.indexWhere((s) => s.id == storeId);
    if (targetIndex == -1) return;
    final target = CustomerDemoData.stores[targetIndex];

    activeStoreId = target.id;
    store.name = target.name;
    store.category = target.categoryName;
    store.phone = target.phone;
    store.address = target.address;
    store.operatingHours = target.operatingHours;
    store.ownerName = target.ownerName;
    store.logoUrl = target.logoUrl ?? target.imageUrl;
    store.bannerUrl = target.imageUrl;
    store.isOpen = target.isOpen;
    store.isVerified = true;
    store.applicationStatus = 'approved';
    store.rating = target.rating;
    store.reviewCount = target.reviewCount;

    products
      ..clear()
      ..addAll(target.products);

    notifyListeners();
  }

  void registerVendorStore({
    required String name,
    required String category,
    required String ownerName,
    required String phone,
    required String address,
    required String cnic,
    double? lat,
    double? lng,
    double deliveryRadiusKm = 5.0,
    String? logoUrl,
    String? bannerUrl,
    String operatingHours = '10:00 AM – 10:00 PM',
  }) {
    store.name = name;
    store.category = category;
    store.ownerName = ownerName;
    store.phone = phone;
    store.address = address;
    store.cnic = cnic;
    store.lat = lat;
    store.lng = lng;
    store.deliveryRadiusKm = deliveryRadiusKm.clamp(1.0, 50.0).toDouble();
    if (logoUrl != null) store.logoUrl = logoUrl;
    if (bannerUrl != null) store.bannerUrl = bannerUrl;
    store.operatingHours = operatingHours;
    store.isVerified = false;
    store.applicationStatus = 'submitted';
    notifyListeners();
  }

  void approveVendorStore() {
    store.isVerified = true;
    store.applicationStatus = 'approved';
    notifyListeners();
  }

  void rejectVendorStore() {
    store.isVerified = false;
    store.applicationStatus = 'rejected';
    notifyListeners();
  }

  void resetToUnverifiedForTesting() {
    store.isVerified = false;
    store.applicationStatus = 'submitted';
    notifyListeners();
  }

  void toggleStoreOpenStatus(bool isOpen) {
    store.isOpen = isOpen;
    _syncWithCustomerCatalog();
    notifyListeners();
  }

  Future<bool> updateStoreProfile({
    required String name,
    required String category,
    required String phone,
    required String address,
    required String operatingHours,
    double? lat,
    double? lng,
    double? deliveryRadiusKm,
    String? logoUrl,
    String? bannerUrl,
  }) async {
    store.name = name;
    store.category = category;
    store.phone = phone;
    store.address = address;
    store.operatingHours = operatingHours;
    if (lat != null) store.lat = lat;
    if (lng != null) store.lng = lng;
    if (deliveryRadiusKm != null) {
      store.deliveryRadiusKm = deliveryRadiusKm.clamp(1.0, 50.0).toDouble();
    }
    if (logoUrl != null) store.logoUrl = logoUrl;
    if (bannerUrl != null) store.bannerUrl = bannerUrl;
    final ok = await _syncWithCustomerCatalog();
    notifyListeners();
    return ok;
  }

  // Live Orders (STRICTLY EMPTY until synced from MySQL)
  final List<MarketplaceOrder> orders = [];

  /// Resets vendor state to empty (used on sign-out and tests)
  void resetToEmpty() {
    activeStoreId = '';
    store.name = 'Your Store';
    store.category = 'Restaurants & BBQ';
    store.phone = '';
    store.address = '';
    store.ownerName = '';
    store.cnic = '';
    store.logoUrl = null;
    store.bannerUrl = null;
    store.isOpen = true;
    store.isVerified = false;
    store.applicationStatus = 'pending';
    orders.clear();
    products.clear();
    liveApprovedRiders.clear();
    riderApplications.clear();
    _hasSyncedLiveRiders = false;
    notifyListeners();
  }

  /// Isolated test-only fixture seeder — NEVER called in live production runtime.
  @visibleForTesting
  void seedDemoFixturesForTesting() {
    activeStoreId = 'store-test-1';
    store.name = 'Test Shinwari Kitchen';
    store.category = 'Restaurants & BBQ';
    store.phone = '+92 300 0000001';
    store.address = 'Main GT Road, Batkhela';
    store.operatingHours = '11:00 AM – 11:30 PM (Daily)';
    store.ownerName = 'Test Merchant Owner';
    store.cnic = '15402-0000001-1';
    store.isOpen = true;
    store.isVerified = true;
    store.applicationStatus = 'approved';
    store.rating = 4.9;
    store.reviewCount = 42;

    orders
      ..clear()
      ..addAll([
        MarketplaceOrder(
          id: 'ORD-TEST-501',
          orderNumber: 1042,
          customerId: 'CUST-01',
          vendorId: 'store-test-1',
          subtotal: 2150.0,
          deliveryFee: 100.0,
          platformFee: 30.0,
          totalAmount: 2280.0,
          status: OrderStatus.placed,
          deliveryAddress: 'Main Bazaar Road, Near GPO, Batkhela',
          customerNotes: 'Please prepare medium spicy.',
          createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          items: const [
            OrderItem(
              id: 'it-test-1',
              orderId: 'ORD-TEST-501',
              productName: 'Shinwari Mutton Karahi (Full KG)',
              unitPrice: 2150.0,
              quantity: 1,
              totalPrice: 2150.0,
            ),
          ],
        ),
        MarketplaceOrder(
          id: 'ORD-TEST-502',
          orderNumber: 1043,
          customerId: 'CUST-02',
          vendorId: 'store-test-1',
          subtotal: 1300.0,
          deliveryFee: 80.0,
          platformFee: 20.0,
          totalAmount: 1400.0,
          status: OrderStatus.accepted,
          deliveryAddress: 'Civil Hospital Colony, Batkhela',
          createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
          items: const [
            OrderItem(
              id: 'it-test-2',
              orderId: 'ORD-TEST-502',
              productName: 'Dumba Namkeen Tikka Skewer',
              unitPrice: 580.0,
              quantity: 2,
              totalPrice: 1160.0,
            ),
          ],
        ),
      ]);

    products
      ..clear()
      ..addAll([
        Product(
          id: 'prod-test-1',
          vendorId: 'store-test-1',
          name: 'Shinwari Mutton Karahi (Full KG)',
          description: 'Prepared with fresh tomatoes, green chillies & ginger',
          price: 2400.0,
          discountPrice: 2150.0,
          category: 'Karahi Special',
          imageUrl: 'https://images.unsplash.com/photo-1603894584373-5ac82b2ae398?w=400&auto=format&fit=crop&q=80',
          isAvailable: true,
          stockQuantity: 25,
          createdAt: DateTime(2026, 1, 1),
        ),
        Product(
          id: 'prod-test-2',
          vendorId: 'store-test-1',
          name: 'Peshawari Chapli Kabab (Per Piece)',
          description: 'Spiced beef patty',
          price: 180.0,
          category: 'Kababs & BBQ',
          imageUrl: 'https://images.unsplash.com/photo-1599488615731-7e5c2823ff28?w=400&auto=format&fit=crop&q=80',
          isAvailable: true,
          stockQuantity: 60,
          createdAt: DateTime(2026, 1, 1),
        ),
      ]);

    riderApplications
      ..clear()
      ..add(
        DemoRiderApplication(
          id: 'rider-test-01',
          name: 'Test Fleet Rider',
          phone: '+92 300 0000011',
          vehicleType: 'Honda CG 125cc',
          cnic: '15402-0000001-1',
          rating: 4.9,
          completedDeliveries: 15,
          assignedStoreId: 'store-test-1',
          assignedStoreName: 'Test Shinwari Kitchen',
          availabilityStatus: 'free',
          lat: 34.6194,
          lng: 71.9735,
          locationName: 'Main Bazaar, Batkhela',
          status: RiderApplicationStatus.approved,
        ),
      );
    _hasSyncedLiveRiders = false;
    notifyListeners();
  }

  // Real approved riders synced from backend action=state
  bool _hasSyncedLiveRiders = false;
  final List<DemoRiderApplication> liveApprovedRiders = [];

  /// Order ID currently awaiting a backend status/assignment update (for UI spinner)
  String? updatingOrderId;

  /// Riders eligible for order dispatch (uses real MySQL approved riders for real vendor accounts)
  List<DemoRiderApplication> get assignableRiders {
    final profile = AuthService.instance.currentProfile;
    final isRealVendor = profile != null && !profile.id.startsWith('demo-role-');
    if (isRealVendor || _hasSyncedLiveRiders) {
      return List<DemoRiderApplication>.unmodifiable(liveApprovedRiders);
    }
    return riderApplications
        .where((r) => r.status == RiderApplicationStatus.approved)
        .toList();
  }

  /// Haversine distance in km between this store's GPS pin and a rider's last telemetry
  double? distanceFromStoreKm(DemoRiderApplication rider) {
    final sLat = store.lat;
    final sLng = store.lng;
    final rLat = rider.lat;
    final rLng = rider.lng;
    if (sLat == null || sLng == null || rLat == null || rLng == null) {
      return null;
    }
    const earthRadiusKm = 6371.0;
    final dLat = (rLat - sLat) * (math.pi / 180.0);
    final dLng = (rLng - sLng) * (math.pi / 180.0);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(sLat * (math.pi / 180.0)) *
            math.cos(rLat * (math.pi / 180.0)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return double.parse((earthRadiusKm * c).toStringAsFixed(1));
  }

  int _compareRidersByPriority(DemoRiderApplication a, DemoRiderApplication b) {
    int statusRank(String s) {
      if (s == 'free') return 0;
      if (s == 'out_for_delivery') return 1;
      return 2;
    }

    final dA = distanceFromStoreKm(a);
    final dB = distanceFromStoreKm(b);
    final nearA = dA != null && dA <= 5.0 ? 0 : 1;
    final nearB = dB != null && dB <= 5.0 ? 0 : 1;

    final rankA = statusRank(a.availabilityStatus);
    final rankB = statusRank(b.availabilityStatus);
    // Prioritize Free + Nearby first
    if ((rankA == 0 && nearA == 0) != (rankB == 0 && nearB == 0)) {
      return (rankA == 0 && nearA == 0) ? -1 : 1;
    }
    if (rankA != rankB) return rankA.compareTo(rankB);
    if (dA != null && dB != null) return dA.compareTo(dB);
    if (dA != null) return -1;
    if (dB != null) return 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  /// Section 1 of Vendor Rider Hub: Riders explicitly assigned to THIS store by Super Admin
  List<DemoRiderApplication> get yourAssignedRiders {
    final storeId = _resolveEffectiveStoreId();
    final list = assignableRiders
        .where((r) => r.assignedStoreId == storeId)
        .toList()
      ..sort(_compareRidersByPriority);
    return list;
  }

  /// Section 2 of Vendor Rider Hub: All other Super Admin-approved platform riders (Nearby + Free first)
  List<DemoRiderApplication> get allAndNearbyPlatformRiders {
    final storeId = _resolveEffectiveStoreId();
    final list = assignableRiders
        .where((r) => r.assignedStoreId != storeId)
        .toList()
      ..sort(_compareRidersByPriority);
    return list;
  }

  /// Syncs real approved riders returned by action=state for authenticated Vendors
  void applySyncedRiders(List<dynamic> rawRiders) {
    _hasSyncedLiveRiders = true;
    final parsed = <DemoRiderApplication>[];
    for (final item in rawRiders) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final name = (map['full_name'] ?? map['name'] ?? 'Parsalpanda Rider').toString().trim();
      final phone = (map['phone'] ?? '').toString().trim();
      final vehicleType = (map['vehicle_type'] ?? 'Motorcycle').toString().trim();
      final vehicleModel = (map['vehicle_model'] ?? '').toString().trim();
      final vehicleLabel = vehicleModel.isNotEmpty && !vehicleType.contains(vehicleModel)
          ? '$vehicleType • $vehicleModel'
          : vehicleType;
      final assignedId = (map['assigned_store_id'] ?? 'ALL').toString().trim();
      final assignedName = (map['assigned_store_name'] ?? (assignedId == 'ALL' ? 'All Vendors' : 'Assigned Vendor'))
          .toString()
          .trim();
      final avail = (map['availability_status'] ?? 'free').toString().trim().toLowerCase();
      final rLat = (map['lat'] as num?)?.toDouble();
      final rLng = (map['lng'] as num?)?.toDouble();
      final locName = (map['location_name'] ?? map['area'])?.toString().trim();
      final lastSeen = map['last_seen_at']?.toString().trim();

      parsed.add(
        DemoRiderApplication(
          id: id,
          name: name.isNotEmpty ? name : 'Parsalpanda Rider',
          phone: phone,
          vehicleType: vehicleLabel,
          cnic: '',
          rating: 4.9,
          completedDeliveries: 0,
          assignedStoreId: assignedId.isNotEmpty ? assignedId : 'ALL',
          assignedStoreName: assignedName.isNotEmpty ? assignedName : 'All Vendors',
          availabilityStatus: avail.isNotEmpty ? avail : 'free',
          lat: rLat,
          lng: rLng,
          locationName: (locName != null && locName.isNotEmpty) ? locName : null,
          lastSeenAt: (lastSeen != null && lastSeen.isNotEmpty) ? lastSeen : null,
          status: RiderApplicationStatus.approved,
        ),
      );
    }
    liveApprovedRiders
      ..clear()
      ..addAll(parsed);
  }

  // Order Lifecycle Transitions (awaited against live backend API)
  Future<String?> acceptOrder(String orderId) {
    return _updateOrderStatus(orderId, OrderStatus.accepted);
  }

  Future<String?> rejectOrder(String orderId) {
    return _updateOrderStatus(orderId, OrderStatus.cancelled);
  }

  Future<String?> startPreparing(String orderId) {
    return _updateOrderStatus(orderId, OrderStatus.preparing);
  }

  Future<String?> markReadyForPickup(String orderId) {
    return _updateOrderStatus(orderId, OrderStatus.readyForPickup);
  }

  /// Vendor assigns the ready order to HIMSELF ("Khud Le Jayein / Vendor Self-Delivery")
  /// and starts Out for Delivery with live GPS broadcast to Customer!
  Future<String?> assignOrderToVendorSelf(String orderId) async {
    double lat = RiderDemoController.instance.liveRiderLat;
    double lng = RiderDemoController.instance.liveRiderLng;
    final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
    if (gps != null) {
      lat = gps.latitude;
      lng = gps.longitude;
      RiderDemoController.instance.liveRiderLat = lat;
      RiderDemoController.instance.liveRiderLng = lng;
    }

    final selfDisplayName = '${store.name} (Vendor Self-Delivery)';
    final err = await _updateOrderStatus(
      orderId,
      OrderStatus.outForDelivery,
      riderLat: lat,
      riderLng: lng,
      assignedRiderId: activeStoreId,
      assignedRiderName: selfDisplayName,
      deliveryAssignmentType: 'vendor_self',
    );
    if (err == null) {
      unawaited(
        HostingerApiClient.instance.updateRiderLocation(
          orderId: orderId,
          riderLat: lat,
          riderLng: lng,
        ),
      );
    }
    return err;
  }

  /// Vendor assigns the order to a specific Rider (or broadcasts to available riders)
  Future<String?> assignOrderToRider(
    String orderId, {
    required String riderId,
    required String riderName,
    String? riderPhone,
  }) async {
    final err = await _updateOrderStatus(
      orderId,
      OrderStatus.readyForPickup,
      assignedRiderId: riderId,
      assignedRiderName: riderName,
      riderPhone: riderPhone,
      deliveryAssignmentType: 'rider',
    );
    if (err != null) {
      return err;
    }

    final ordIndex = orders.indexWhere((o) => o.id == orderId);
    if (ordIndex != -1) {
      final ord = orders[ordIndex];
      final rCtrl = RiderDemoController.instance;
      final existingIdx = rCtrl.assignments.indexWhere((a) => a.orderId == orderId);
      if (existingIdx == -1) {
        rCtrl.assignments.insert(
          0,
          RiderDeliveryAssignment(
            id: 'DEL-${ord.orderNumber ?? ord.id}',
            orderId: ord.id,
            orderNumber: ord.orderNumber ?? 1000,
            storeName: store.name,
            pickupAddress: store.address,
            customerArea: 'Batkhela Delivery Zone',
            customerAddress: ord.deliveryAddress,
            customerLat: ord.deliveryLat,
            customerLng: ord.deliveryLng,
            customerNotes: ord.customerNotes,
            itemNames: ord.items.isNotEmpty
                ? ord.items.map((i) => '${i.quantity}x ${i.productName}').toList()
                : ['Order #${ord.orderNumber ?? ord.id}'],
            cashToCollect: ord.totalAmount,
            deliveryFeeEarnings: ord.deliveryFee > 0 ? ord.deliveryFee : 100.0,
            distanceKm: 2.1,
            estimatedMinutes: 8,
            stage: DeliveryStage.accepted,
            createdAt: DateTime.now(),
          ),
        );
      } else {
        rCtrl.assignments[existingIdx].stage = DeliveryStage.accepted;
      }
      rCtrl.notifyListeners();
    }
    return null;
  }

  /// Broadcast Vendor's live GPS while Vendor is personally delivering the order
  Future<void> broadcastVendorSelfDeliveryGps(String orderId) async {
    final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
    final lat = gps?.latitude ?? RiderDemoController.instance.liveRiderLat;
    final lng = gps?.longitude ?? RiderDemoController.instance.liveRiderLng;
    RiderDemoController.instance.liveRiderLat = lat;
    RiderDemoController.instance.liveRiderLng = lng;

    final idx = orders.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      orders[idx] = orders[idx].copyWith(riderLat: lat, riderLng: lng);
    }
    final cIdx = CustomerDemoData.demoOrders.indexWhere((o) => o.id == orderId);
    if (cIdx != -1) {
      CustomerDemoData.demoOrders[cIdx] =
          CustomerDemoData.demoOrders[cIdx].copyWith(riderLat: lat, riderLng: lng);
    }
    await HostingerApiClient.instance.updateRiderLocation(
      orderId: orderId,
      riderLat: lat,
      riderLng: lng,
    );
    notifyListeners();
  }

  /// Vendor completes delivery and marks order Delivered
  Future<String?> markOrderDeliveredByVendor(String orderId) {
    return _updateOrderStatus(orderId, OrderStatus.delivered);
  }

  /// Verify or reject digital payment proof for an order
  Future<bool> verifyOrderPayment(String orderId, String paymentStatus, {String? note}) async {
    final res = await HostingerApiClient.instance.verifyOrderPayment(
      orderId: orderId,
      paymentStatus: paymentStatus,
      note: note,
    );
    if (!HostingerApiClient.instance.isTestEnvironment && (res == null || res['ok'] != true)) {
      return false;
    }
    final idx = orders.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      orders[idx] = orders[idx].copyWith(paymentStatus: paymentStatus);
    }
    final cIdx = CustomerDemoData.demoOrders.indexWhere((o) => o.id == orderId);
    if (cIdx != -1) {
      CustomerDemoData.demoOrders[cIdx] =
          CustomerDemoData.demoOrders[cIdx].copyWith(paymentStatus: paymentStatus);
    }
    notifyListeners();
    return true;
  }

  Future<String?> _updateOrderStatus(
    String orderId,
    OrderStatus newStatus, {
    double? riderLat,
    double? riderLng,
    String? assignedRiderId,
    String? assignedRiderName,
    String? riderPhone,
    String? deliveryAssignmentType,
  }) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return 'Order not found';
    final old = orders[index];

    updatingOrderId = orderId;
    notifyListeners();

    try {
      final res = await HostingerApiClient.instance.updateOrderStatusWithResult(
        orderId,
        newStatus,
        riderLat: riderLat,
        riderLng: riderLng,
        assignedRiderId: assignedRiderId ?? old.assignedRiderId,
        assignedRiderName: assignedRiderName ?? old.assignedRiderName,
        riderPhone: riderPhone ?? old.riderPhone,
        deliveryAssignmentType: deliveryAssignmentType ?? old.deliveryAssignmentType,
      );

      if (!HostingerApiClient.instance.isTestEnvironment &&
          (res == null || res['ok'] != true)) {
        return res?['error']?.toString() ??
            HostingerApiClient.instance.lastError ??
            'Failed to update order on server';
      }

      MarketplaceOrder updated;
      if (res != null && res['order'] is Map) {
        updated = MarketplaceOrder.fromJson(
          Map<String, dynamic>.from(res['order'] as Map),
        );
      } else {
        updated = old.copyWith(
          status: newStatus,
          riderLat: riderLat,
          riderLng: riderLng,
          assignedRiderId: assignedRiderId,
          assignedRiderName: assignedRiderName,
          riderPhone: riderPhone,
          assignedAt: assignedRiderId != null ? DateTime.now() : null,
          deliveryAssignmentType: deliveryAssignmentType,
        );
      }

      final liveIdx = orders.indexWhere((o) => o.id == orderId);
      if (liveIdx != -1) {
        orders[liveIdx] = updated;
      }

      final cIdx = CustomerDemoData.demoOrders.indexWhere((o) => o.id == orderId);
      if (cIdx != -1) {
        CustomerDemoData.demoOrders[cIdx] = updated;
      }
      return null;
    } finally {
      updatingOrderId = null;
      notifyListeners();
    }
  }

  // Live Product Catalog for Vendor (STRICTLY EMPTY until synced from MySQL)
  final List<Product> products = [];

  String _resolveEffectiveStoreId() {
    final profile = AuthService.instance.currentProfile;
    if (profile != null &&
        !profile.id.startsWith('demo-role-') &&
        profile.role == UserRole.vendor &&
        profile.storeId != null &&
        profile.storeId!.isNotEmpty) {
      activeStoreId = profile.storeId!;
    }
    return activeStoreId;
  }

  Future<String?> toggleProductAvailability(String productId) async {
    final index = products.indexWhere((p) => p.id == productId);
    if (index == -1) return 'Product not found';
    final old = products[index];
    final effectiveStoreId = _resolveEffectiveStoreId();
    final updated = Product(
      id: old.id,
      vendorId: effectiveStoreId,
      categoryId: old.categoryId,
      category: old.category,
      name: old.name,
      description: old.description,
      price: old.price,
      discountPrice: old.discountPrice,
      stockQuantity: old.stockQuantity,
      isAvailable: !old.isAvailable,
      imageUrl: old.imageUrl,
      createdAt: old.createdAt,
    );
    final res = await HostingerApiClient.instance.saveProductWithResult(updated);
    if (!HostingerApiClient.instance.isTestEnvironment &&
        (res == null || res['ok'] != true)) {
      return res?['error']?.toString() ??
          HostingerApiClient.instance.lastError ??
          'Failed to update product availability';
    }
    products[index] = updated;
    _syncProductsInLocalCustomerCatalog();
    notifyListeners();
    return null;
  }

  Future<String?> addProduct({
    required String name,
    required String category,
    required double price,
    double? discountPrice,
    required String description,
    String? imageUrl,
    int stockQuantity = 50,
    bool isAvailable = true,
  }) async {
    final effectiveStoreId = _resolveEffectiveStoreId();
    final newProduct = Product(
      id: 'prod-${DateTime.now().millisecondsSinceEpoch}',
      vendorId: effectiveStoreId,
      name: name,
      category: category,
      price: price,
      discountPrice: discountPrice,
      description: description,
      imageUrl: imageUrl ?? 'https://images.unsplash.com/photo-1544025162-d76694265947?w=400&auto=format&fit=crop&q=80',
      isAvailable: isAvailable,
      stockQuantity: stockQuantity,
      createdAt: DateTime.now(),
    );
    final res = await HostingerApiClient.instance.saveProductWithResult(newProduct);
    if (!HostingerApiClient.instance.isTestEnvironment &&
        (res == null || res['ok'] != true)) {
      return res?['error']?.toString() ??
          HostingerApiClient.instance.lastError ??
          'Unable to save product. Please verify your store approval and connection.';
    }
    products.insert(0, newProduct);
    _syncProductsInLocalCustomerCatalog();
    notifyListeners();
    return null;
  }

  Future<String?> editProduct({
    required String id,
    required String name,
    required String category,
    required double price,
    double? discountPrice,
    required String description,
    String? imageUrl,
    int? stockQuantity,
    bool? isAvailable,
  }) async {
    final index = products.indexWhere((p) => p.id == id);
    if (index == -1) return 'Product not found';
    final old = products[index];
    final effectiveStoreId = _resolveEffectiveStoreId();
    final updated = Product(
      id: old.id,
      vendorId: effectiveStoreId,
      categoryId: old.categoryId,
      category: category,
      name: name,
      description: description,
      price: price,
      discountPrice: discountPrice,
      stockQuantity: stockQuantity ?? old.stockQuantity,
      isAvailable: isAvailable ?? old.isAvailable,
      imageUrl: imageUrl ?? old.imageUrl,
      createdAt: old.createdAt,
    );
    final res = await HostingerApiClient.instance.saveProductWithResult(updated);
    if (!HostingerApiClient.instance.isTestEnvironment &&
        (res == null || res['ok'] != true)) {
      return res?['error']?.toString() ??
          HostingerApiClient.instance.lastError ??
          'Failed to update product on server';
    }
    products[index] = updated;
    _syncProductsInLocalCustomerCatalog();
    notifyListeners();
    return null;
  }

  Future<String?> deleteProduct(String id) async {
    final effectiveStoreId = _resolveEffectiveStoreId();
    final ok = await HostingerApiClient.instance.deleteProduct(id, vendorId: effectiveStoreId);
    if (!HostingerApiClient.instance.isTestEnvironment && !ok) {
      return HostingerApiClient.instance.lastError ?? 'Failed to delete product on server';
    }
    products.removeWhere((p) => p.id == id);
    _syncProductsInLocalCustomerCatalog();
    notifyListeners();
    return null;
  }

  void _syncProductsInLocalCustomerCatalog() {
    final idx = CustomerDemoData.stores.indexWhere((s) => s.id == activeStoreId);
    if (idx != -1) {
      final oldStore = CustomerDemoData.stores[idx];
      CustomerDemoData.stores[idx] = DemoStore(
        id: oldStore.id,
        name: store.name,
        categoryId: oldStore.categoryId,
        categoryName: store.category,
        description: oldStore.description,
        address: store.address,
        rating: store.rating,
        reviewCount: store.reviewCount,
        deliveryTime: oldStore.deliveryTime,
        deliveryFee: oldStore.deliveryFee,
        badges: oldStore.badges,
        isOpen: store.isOpen,
        imageUrl: store.bannerUrl ?? oldStore.imageUrl,
        logoUrl: store.logoUrl ?? oldStore.logoUrl,
        ownerName: store.ownerName ?? oldStore.ownerName,
        phone: store.phone,
        operatingHours: store.operatingHours,
        lat: store.lat ?? oldStore.lat,
        lng: store.lng ?? oldStore.lng,
        deliveryRadiusKm: store.deliveryRadiusKm,
        distanceKm: oldStore.distanceKm,
        products: List<Product>.from(products),
      );
    }
  }

  Future<bool> _syncWithCustomerCatalog() async {
    final effectiveStoreId = _resolveEffectiveStoreId();
    // Synchronize active store in Customer Demo Data with current Vendor state
    final idx = CustomerDemoData.stores.indexWhere((s) => s.id == effectiveStoreId);
    Map<String, dynamic> payload;
    if (idx != -1) {
      final oldStore = CustomerDemoData.stores[idx];
      CustomerDemoData.stores[idx] = DemoStore(
        id: oldStore.id,
        name: store.name,
        categoryId: oldStore.categoryId,
        categoryName: store.category,
        description: oldStore.description,
        address: store.address,
        rating: store.rating,
        reviewCount: store.reviewCount,
        deliveryTime: oldStore.deliveryTime,
        deliveryFee: oldStore.deliveryFee,
        badges: oldStore.badges,
        isOpen: store.isOpen,
        imageUrl: store.bannerUrl ?? oldStore.imageUrl,
        logoUrl: store.logoUrl ?? oldStore.logoUrl,
        ownerName: store.ownerName ?? oldStore.ownerName,
        phone: store.phone,
        operatingHours: store.operatingHours,
        lat: store.lat ?? oldStore.lat,
        lng: store.lng ?? oldStore.lng,
        deliveryRadiusKm: store.deliveryRadiusKm,
        distanceKm: oldStore.distanceKm,
        products: List<Product>.from(products),
      );
      payload = CustomerDemoData.stores[idx].toJson(sortOrder: idx);
    } else {
      payload = {
        'id': effectiveStoreId,
        'name': store.name,
        'category_name': store.category,
        'owner_name': store.ownerName ?? 'Merchant',
        'phone': store.phone,
        'address': store.address,
        'operating_hours': store.operatingHours,
        'is_open': store.isOpen,
        if (store.logoUrl != null) 'logo_url': store.logoUrl,
        if (store.bannerUrl != null) 'image_url': store.bannerUrl,
        if (store.lat != null) 'lat': store.lat,
        if (store.lng != null) 'lng': store.lng,
        'delivery_radius_km': store.deliveryRadiusKm,
      };
    }
    return HostingerApiClient.instance.saveStore(payload);
  }

  // Super Admin-Approved Rider Fleet (STRICTLY EMPTY until synced from MySQL)
  final List<DemoRiderApplication> riderApplications = [];

  void approveRider(String riderId) {
    final index = riderApplications.indexWhere((r) => r.id == riderId);
    if (index != -1) {
      riderApplications[index].status = RiderApplicationStatus.approved;
      notifyListeners();
    }
  }

  void rejectRider(String riderId) {
    final index = riderApplications.indexWhere((r) => r.id == riderId);
    if (index != -1) {
      riderApplications[index].status = RiderApplicationStatus.rejected;
      notifyListeners();
    }
  }

  // Operational Metrics (Scoped strictly to activeStoreId)
  double get todayRevenue => storeOrders
      .where((o) => o.status != OrderStatus.cancelled)
      .fold(0.0, (sum, o) => sum + o.subtotal);

  int get pendingOrdersCount =>
      storeOrders.where((o) => o.status == OrderStatus.placed).length;

  int get activeOrdersCount => storeOrders
      .where((o) =>
          o.status == OrderStatus.placed ||
          o.status == OrderStatus.accepted ||
          o.status == OrderStatus.preparing ||
          o.status == OrderStatus.readyForPickup ||
          o.status == OrderStatus.outForDelivery)
      .length;
}
