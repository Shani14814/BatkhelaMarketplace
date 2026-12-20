import 'dart:async';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart' as core;
import 'package:marketplace_core/marketplace_core.dart' hide RiderProfile;

/// Delivery Stage Progression for Rider
enum DeliveryStage {
  offered,
  accepted,
  arrivedAtPickup,
  pickedUp,
  onTheWay,
  delivered,
  declined;

  String get displayName {
    switch (this) {
      case DeliveryStage.offered:
        return 'Assignment Offered';
      case DeliveryStage.accepted:
        return 'Heading to Store';
      case DeliveryStage.arrivedAtPickup:
        return 'Arrived at Store';
      case DeliveryStage.pickedUp:
        return 'Order Picked Up';
      case DeliveryStage.onTheWay:
        return 'Out for Delivery';
      case DeliveryStage.delivered:
        return 'Delivered';
      case DeliveryStage.declined:
        return 'Declined';
    }
  }

  String get nextActionLabel {
    switch (this) {
      case DeliveryStage.offered:
        return 'Accept Assignment';
      case DeliveryStage.accepted:
        return 'Arrived at Store';
      case DeliveryStage.arrivedAtPickup:
        return 'Confirm Items & Pickup';
      case DeliveryStage.pickedUp:
        return 'Start Delivery to Customer';
      case DeliveryStage.onTheWay:
        return 'Confirm Delivery & Complete Handover';
      case DeliveryStage.delivered:
      case DeliveryStage.declined:
        return 'Completed';
    }
  }
}

/// Delivery Assignment Model for Rider
class RiderDeliveryAssignment {
  final String id;
  final String orderId;
  final int orderNumber;
  final String storeName;
  final String pickupAddress;
  final String customerArea;
  final String customerAddress;
  final double? customerLat;
  final double? customerLng;
  final String? customerNotes;
  final List<String> itemNames;
  final double cashToCollect;
  final double deliveryFeeEarnings;
  final double tipEarnings;
  final double distanceKm;
  final int estimatedMinutes;
  DeliveryStage stage;
  final DateTime createdAt;
  String? proofType;
  String? proofPhotoUrl;
  bool isItemsVerifiedAtPickup;

  RiderDeliveryAssignment({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.storeName,
    required this.pickupAddress,
    required this.customerArea,
    required this.customerAddress,
    this.customerLat,
    this.customerLng,
    this.customerNotes,
    required this.itemNames,
    required this.cashToCollect,
    required this.deliveryFeeEarnings,
    this.tipEarnings = 0.0,
    required this.distanceKm,
    required this.estimatedMinutes,
    this.stage = DeliveryStage.offered,
    required this.createdAt,
    this.proofType,
    this.proofPhotoUrl,
    this.isItemsVerifiedAtPickup = false,
  });

  double get totalEarnings => deliveryFeeEarnings + tipEarnings;
}

/// Rider Profile Model
class RiderProfile {
  String name;
  String phone;
  String vehicleModel;
  String vehicleType;
  String licenseNumber;
  String plateNumber;
  String cnic;
  String preferredZone;
  double rating;
  int completedDeliveriesCount;
  bool isVerified;
  String applicationStatus; // 'pending', 'approved', 'rejected'
  DateTime appliedAt;

  RiderProfile({
    required this.name,
    required this.phone,
    required this.vehicleModel,
    this.vehicleType = 'Motorcycle (125cc)',
    required this.licenseNumber,
    this.plateNumber = '',
    required this.cnic,
    this.preferredZone = 'All Batkhela Zones',
    this.rating = 5.0,
    this.completedDeliveriesCount = 0,
    this.isVerified = false,
    this.applicationStatus = 'pending',
    DateTime? appliedAt,
  }) : appliedAt = appliedAt ?? DateTime.now();
}

/// Centralized Rider State Controller (STRICTLY EMPTY until synced from MySQL)
class RiderDemoController extends ChangeNotifier {
  static final RiderDemoController instance = RiderDemoController._();
  RiderDemoController._();

  bool isOnline = true;
  double liveRiderLat = 34.6194;
  double liveRiderLng = 71.9735;

  final RiderProfile profile = RiderProfile(
    name: 'Parsalpanda Rider',
    phone: '',
    vehicleModel: '',
    vehicleType: 'Motorcycle (125cc)',
    licenseNumber: '',
    plateNumber: '',
    cnic: '',
    preferredZone: 'All Batkhela Zones',
    rating: 5.0,
    completedDeliveriesCount: 0,
    isVerified: false,
    applicationStatus: 'pending',
  );

  bool get isCurrentRiderVerified => profile.isVerified;

  void syncFromUserProfile(core.UserProfile userProfile, {bool notify = true}) {
    if (userProfile.fullName.trim().isNotEmpty) {
      profile.name = userProfile.fullName;
    }
    if (userProfile.phone.trim().isNotEmpty) {
      profile.phone = userProfile.phone;
    }
    profile.isVerified = userProfile.isActive;
    profile.applicationStatus =
        userProfile.status ?? (userProfile.isActive ? 'approved' : 'pending');
    if (!userProfile.id.startsWith('demo-role-')) {
      assignments.removeWhere((a) => a.id.startsWith('DEL-10'));
    }
    if (notify) {
      notifyListeners();
    }
  }

  void toggleOnlineStatus(bool online) {
    isOnline = online;
    notifyListeners();
    unawaited(HostingerApiClient.instance.setRiderOnlineStatus(online));
  }

  Future<void> updateRiderGpsAndBroadcast({double? lat, double? lng}) async {
    if (lat != null && lng != null) {
      liveRiderLat = lat;
      liveRiderLng = lng;
    } else {
      final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
      if (gps != null) {
        liveRiderLat = gps.latitude;
        liveRiderLng = gps.longitude;
      }
    }
    String? locationName;
    try {
      locationName = await HostingerApiClient.instance.reverseGeocode(
        liveRiderLat,
        liveRiderLng,
      );
    } catch (_) {}
    final active = activeDelivery;
    await HostingerApiClient.instance.updateRiderLocation(
      orderId: active?.orderId,
      riderLat: liveRiderLat,
      riderLng: liveRiderLng,
      locationName: locationName,
    );
    notifyListeners();
  }

  void registerRider({
    required String name,
    required String phone,
    required String vehicleType,
    required String vehicleModel,
    required String plateNumber,
    required String licenseNumber,
    required String cnic,
    required String preferredZone,
  }) {
    profile.name = name;
    profile.phone = phone;
    profile.vehicleType = vehicleType;
    profile.vehicleModel = vehicleModel;
    profile.plateNumber = plateNumber;
    profile.licenseNumber = licenseNumber;
    profile.cnic = cnic;
    profile.preferredZone = preferredZone;
    profile.isVerified = false;
    profile.applicationStatus = 'pending';
    profile.appliedAt = DateTime.now();
    notifyListeners();
  }

  void approveRider() {
    profile.isVerified = true;
    profile.applicationStatus = 'approved';
    notifyListeners();
  }

  void rejectRider() {
    profile.isVerified = false;
    profile.applicationStatus = 'rejected';
    notifyListeners();
  }

  void resetToUnverifiedForTesting() {
    profile.isVerified = false;
    profile.applicationStatus = 'pending';
    notifyListeners();
  }

  // Delivery assignments list (STRICTLY EMPTY until synced from MySQL)
  final List<RiderDeliveryAssignment> assignments = [];

  /// Resets rider state to empty (used on sign-out and tests)
  void resetToEmpty() {
    isOnline = true;
    profile.name = 'Parsalpanda Rider';
    profile.phone = '';
    profile.vehicleModel = '';
    profile.vehicleType = 'Motorcycle (125cc)';
    profile.licenseNumber = '';
    profile.plateNumber = '';
    profile.cnic = '';
    profile.preferredZone = 'All Batkhela Zones';
    profile.rating = 5.0;
    profile.completedDeliveriesCount = 0;
    profile.isVerified = false;
    profile.applicationStatus = 'pending';
    assignments.clear();
    notifyListeners();
  }

  /// Isolated test-only fixture seeder — NEVER called in live production runtime.
  @visibleForTesting
  void seedDemoFixturesForTesting() {
    isOnline = true;
    profile.name = 'Test Rider One';
    profile.phone = '+92 300 0000011';
    profile.vehicleModel = 'Honda CG 125';
    profile.vehicleType = 'Motorcycle (125cc)';
    profile.licenseNumber = 'BK-T-101';
    profile.plateNumber = 'BK-T-101';
    profile.cnic = '15402-0000001-1';
    profile.preferredZone = 'Main Bazaar & Hospital Road';
    profile.rating = 4.9;
    profile.completedDeliveriesCount = 12;
    profile.isVerified = true;
    profile.applicationStatus = 'approved';

    assignments
      ..clear()
      ..addAll([
        RiderDeliveryAssignment(
          id: 'DEL-1042',
          orderId: 'ORD-TEST-501',
          orderNumber: 1042,
          storeName: 'Test Shinwari Kitchen',
          pickupAddress: 'Main GT Road, Batkhela',
          customerArea: 'Main Bazaar Road',
          customerAddress: 'Main Bazaar Road, Near GPO, Batkhela',
          customerNotes: 'Test delivery note.',
          itemNames: ['Shinwari Mutton Karahi (Full KG)'],
          cashToCollect: 2280.0,
          deliveryFeeEarnings: 150.0,
          tipEarnings: 50.0,
          distanceKm: 2.4,
          estimatedMinutes: 8,
          stage: DeliveryStage.onTheWay,
          createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        ),
        RiderDeliveryAssignment(
          id: 'DEL-1043',
          orderId: 'ORD-TEST-502',
          orderNumber: 1043,
          storeName: 'Test Fresh Mart',
          pickupAddress: 'Bazaar Main Road, Batkhela',
          customerArea: 'Civil Hospital Colony',
          customerAddress: 'Civil Hospital Colony, House #14, Batkhela',
          itemNames: ['MilkPak 1L'],
          cashToCollect: 1400.0,
          deliveryFeeEarnings: 120.0,
          tipEarnings: 0.0,
          distanceKm: 1.8,
          estimatedMinutes: 6,
          stage: DeliveryStage.offered,
          createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
        ),
        RiderDeliveryAssignment(
          id: 'DEL-1038',
          orderId: 'ORD-TEST-504',
          orderNumber: 1038,
          storeName: 'Test Pharmacy',
          pickupAddress: 'Hospital Road, Batkhela',
          customerArea: 'Zafar Park Road',
          customerAddress: 'Zafar Park Road, Batkhela',
          itemNames: ['First Aid Kit'],
          cashToCollect: 910.0,
          deliveryFeeEarnings: 100.0,
          tipEarnings: 30.0,
          distanceKm: 3.1,
          estimatedMinutes: 10,
          stage: DeliveryStage.delivered,
          createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      ]);
    notifyListeners();
  }

  // Active in-progress delivery
  RiderDeliveryAssignment? get activeDelivery {
    final activeList = assignments.where((a) =>
        a.stage == DeliveryStage.accepted ||
        a.stage == DeliveryStage.arrivedAtPickup ||
        a.stage == DeliveryStage.pickedUp ||
        a.stage == DeliveryStage.onTheWay);
    return activeList.isNotEmpty ? activeList.first : null;
  }

  // Pending assignment offers
  List<RiderDeliveryAssignment> get offeredAssignments =>
      assignments.where((a) => a.stage == DeliveryStage.offered).toList();

  // Completed deliveries
  List<RiderDeliveryAssignment> get completedAssignments =>
      assignments.where((a) => a.stage == DeliveryStage.delivered).toList();

  // Actions & Transitions
  void acceptAssignment(String id) {
    final index = assignments.indexWhere((a) => a.id == id);
    if (index != -1) {
      assignments[index].stage = DeliveryStage.accepted;
      notifyListeners();
    }
  }

  void declineAssignment(String id) {
    final index = assignments.indexWhere((a) => a.id == id);
    if (index != -1) {
      assignments[index].stage = DeliveryStage.declined;
      notifyListeners();
    }
  }

  void progressDeliveryStage(String id) {
    final index = assignments.indexWhere((a) => a.id == id);
    if (index != -1) {
      final current = assignments[index].stage;
      switch (current) {
        case DeliveryStage.offered:
          assignments[index].stage = DeliveryStage.accepted;
          break;
        case DeliveryStage.accepted:
          assignments[index].stage = DeliveryStage.arrivedAtPickup;
          break;
        case DeliveryStage.arrivedAtPickup:
          assignments[index].stage = DeliveryStage.pickedUp;
          break;
        case DeliveryStage.pickedUp:
          assignments[index].stage = DeliveryStage.onTheWay;
          HostingerApiClient.instance.updateOrderStatus(
            assignments[index].orderId,
            OrderStatus.outForDelivery,
            riderLat: liveRiderLat,
            riderLng: liveRiderLng,
          );
          updateRiderGpsAndBroadcast();
          break;
        case DeliveryStage.onTheWay:
          assignments[index].stage = DeliveryStage.delivered;
          profile.completedDeliveriesCount += 1;
          HostingerApiClient.instance.updateOrderStatus(
            assignments[index].orderId,
            OrderStatus.delivered,
          );
          break;
        case DeliveryStage.delivered:
        case DeliveryStage.declined:
          break;
      }
      notifyListeners();
    }
  }

  void confirmPickupItems(String id) {
    final index = assignments.indexWhere((a) => a.id == id);
    if (index != -1) {
      assignments[index].isItemsVerifiedAtPickup = true;
      assignments[index].stage = DeliveryStage.pickedUp;
      notifyListeners();
    }
  }

  void completeDeliveryWithProof({
    required String id,
    required String proofType,
    String? proofPhotoUrl,
  }) {
    final index = assignments.indexWhere((a) => a.id == id);
    if (index != -1) {
      assignments[index].proofType = proofType;
      assignments[index].proofPhotoUrl = proofPhotoUrl;
      assignments[index].stage = DeliveryStage.delivered;
      profile.completedDeliveriesCount += 1;
      HostingerApiClient.instance.updateOrderStatus(
        assignments[index].orderId,
        OrderStatus.delivered,
        proofType: proofType,
        proofPhotoUrl: proofPhotoUrl,
      );
      notifyListeners();
    }
  }

  // Financial & Stats summaries computed dynamically from synced assignments
  double get todayEarnings {
    final now = DateTime.now();
    return completedAssignments
        .where((a) =>
            a.createdAt.year == now.year &&
            a.createdAt.month == now.month &&
            a.createdAt.day == now.day)
        .fold(0.0, (sum, a) => sum + a.totalEarnings);
  }

  int get todayCompletedCount {
    final now = DateTime.now();
    return completedAssignments
        .where((a) =>
            a.createdAt.year == now.year &&
            a.createdAt.month == now.month &&
            a.createdAt.day == now.day)
        .length;
  }

  List<RiderDeliveryAssignment> get weekCompletedAssignments {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return completedAssignments.where((a) => !a.createdAt.isBefore(cutoff)).toList();
  }

  double get weekEarnings =>
      weekCompletedAssignments.fold(0.0, (sum, a) => sum + a.totalEarnings);

  int get weekCompletedCount => weekCompletedAssignments.length;

  double get averagePerTrip =>
      weekCompletedCount > 0 ? weekEarnings / weekCompletedCount : 0.0;

  double get totalDeliveryFeesEarned =>
      completedAssignments.fold(0.0, (sum, a) => sum + a.deliveryFeeEarnings);

  double get totalTipsEarned =>
      completedAssignments.fold(0.0, (sum, a) => sum + a.tipEarnings);
}
