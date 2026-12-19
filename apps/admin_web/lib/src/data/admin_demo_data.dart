import 'dart:async';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';

// ----------------------------------------------------
// MODELS (PLATFORM GOVERNANCE ONLY)
// ----------------------------------------------------

enum ApprovalStatus { pending, approved, suspended, rejected }

class AdminVendorApplication {
  final String id;
  String? userId;
  String? storeId;
  String businessName;
  String ownerName;
  String phone;
  String category;
  String address;
  double? lat;
  double? lng;
  double deliveryRadiusKm;
  double commissionRate;
  ApprovalStatus status;
  final DateTime appliedAt;

  AdminVendorApplication({
    required this.id,
    this.userId,
    this.storeId,
    required this.businessName,
    required this.ownerName,
    required this.phone,
    required this.category,
    required this.address,
    this.lat,
    this.lng,
    this.deliveryRadiusKm = 5.0,
    this.commissionRate = 10.0,
    this.status = ApprovalStatus.pending,
    required this.appliedAt,
  });
}

class AdminRiderApplication {
  final String id;
  final String riderName;
  final String phone;
  final String? username;
  final String cnic;
  final String? licenseNumber;
  final String vehicleType;
  final String plateNumber;
  String assignedStoreId;
  String assignedStoreName;
  String availabilityStatus; // 'free', 'out_for_delivery', 'offline'
  double rating;
  int completedTrips;
  ApprovalStatus status;
  final DateTime appliedAt;

  AdminRiderApplication({
    required this.id,
    required this.riderName,
    required this.phone,
    this.username,
    required this.cnic,
    this.licenseNumber,
    required this.vehicleType,
    required this.plateNumber,
    this.assignedStoreId = 'ALL',
    this.assignedStoreName = 'All Vendors',
    this.availabilityStatus = 'free',
    this.rating = 4.9,
    this.completedTrips = 0,
    this.status = ApprovalStatus.pending,
    required this.appliedAt,
  });
}

class AdminCategory {
  final String id;
  String name;
  String iconName;
  int displayOrder;
  bool isEnabled;
  int productCount;

  AdminCategory({
    required this.id,
    required this.name,
    required this.iconName,
    required this.displayOrder,
    this.isEnabled = true,
    required this.productCount,
  });
}

class AdminHomepageSection {
  final String id;
  String title;
  String sectionType;
  int displayOrder;
  bool isVisible;

  AdminHomepageSection({
    required this.id,
    required this.title,
    required this.sectionType,
    required this.displayOrder,
    this.isVisible = true,
  });
}

class AdminPromotionCampaign {
  final String id;
  String title;
  String storeName;
  String discountBannerText;
  DateTime startDate;
  DateTime endDate;
  bool isActive;

  AdminPromotionCampaign({
    required this.id,
    required this.title,
    required this.storeName,
    required this.discountBannerText,
    required this.startDate,
    required this.endDate,
    this.isActive = true,
  });
}

class AdminCityRegion {
  final String id;
  String cityName;
  String province;
  bool isActive;
  int vendorCount;

  AdminCityRegion({
    required this.id,
    required this.cityName,
    required this.province,
    this.isActive = false,
    required this.vendorCount,
  });
}

class PlatformSettings {
  String marketplaceName;
  String defaultCity;
  String currency;
  double baseDeliveryFee;
  double perKmDeliveryFee;
  double freeDeliveryThreshold;
  double platformFee;
  double platformCommissionPercent;
  String supportPhone;
  bool urduEnabled;
  String jazzcashTitle;
  String jazzcashNumber;
  String easypaisaTitle;
  String easypaisaNumber;

  PlatformSettings({
    this.marketplaceName = 'Parsalpanda',
    this.defaultCity = 'Batkhela',
    this.currency = 'PKR',
    this.baseDeliveryFee = 50.0,
    this.perKmDeliveryFee = 15.0,
    this.freeDeliveryThreshold = 1500.0,
    this.platformFee = 20.0,
    this.platformCommissionPercent = 10.0,
    this.supportPhone = '+92 932 410000',
    this.urduEnabled = true,
    this.jazzcashTitle = 'Parsalpanda',
    this.jazzcashNumber = '0300-0000000',
    this.easypaisaTitle = 'Parsalpanda',
    this.easypaisaNumber = '0345-0000000',
  });
}

// ----------------------------------------------------
// CENTRALIZED SUPER ADMIN GOVERNANCE CONTROLLER
// ----------------------------------------------------

class AdminDemoController extends ChangeNotifier {
  static final AdminDemoController instance = AdminDemoController._();
  AdminDemoController._();

  // Lightweight aggregate KPI counts synced from server (no raw customer/order rows)
  int platformTotalOrders = 0;
  int platformTotalCustomers = 0;

  // 1. Overview Governance KPIs
  int get activeVendorsCount =>
      vendors.where((v) => v.status == ApprovalStatus.approved).length;
  int get pendingVendorsCount =>
      vendors.where((v) => v.status == ApprovalStatus.pending).length;
  int get suspendedVendorsCount =>
      vendors.where((v) => v.status == ApprovalStatus.suspended).length;
  int get activeRidersCount =>
      riders.where((r) => r.status == ApprovalStatus.approved).length;
  int get pendingRidersCount =>
      riders.where((r) => r.status == ApprovalStatus.pending).length;
  int get activeCategoriesCount =>
      categories.where((c) => c.isEnabled).length;
  int get activePromotionsCount =>
      promotions.where((p) => p.isActive).length;
  int get activeCitiesCount =>
      regionalCities.where((c) => c.isActive).length;
  int get pendingApprovalsCount => pendingVendorsCount + pendingRidersCount;

  // 2. Vendors Directory & Approval Queue
  final List<AdminVendorApplication> vendors = [
    AdminVendorApplication(
      id: 'VEND-001',
      businessName: 'Khyber Shinwari Tikka & Karahi',
      ownerName: 'Haji Gulzar Khan',
      phone: '+92 345 9876543',
      category: 'Restaurants & BBQ',
      address: 'Main Grand Trunk Road, Batkhela',
      commissionRate: 10.0,
      status: ApprovalStatus.approved,
      appliedAt: DateTime.now().subtract(const Duration(days: 45)),
    ),
    AdminVendorApplication(
      id: 'VEND-002',
      businessName: 'Swat Valley Fresh Grocery',
      ownerName: 'Ihsan Ullah',
      phone: '+92 300 1234567',
      category: 'Fresh Grocery & Mart',
      address: 'Sabzi Mandi Road, Batkhela',
      commissionRate: 8.0,
      status: ApprovalStatus.approved,
      appliedAt: DateTime.now().subtract(const Duration(days: 30)),
    ),
    AdminVendorApplication(
      id: 'VEND-003',
      businessName: 'Malakand Bakers & Sweets',
      ownerName: 'Rashid Mahmood',
      phone: '+92 312 3456789',
      category: 'Bakery & Sweets',
      address: 'College Road, Batkhela',
      commissionRate: 10.0,
      status: ApprovalStatus.pending,
      appliedAt: DateTime.now().subtract(const Duration(hours: 4)),
    ),
    AdminVendorApplication(
      id: 'VEND-004',
      businessName: 'Batkhela Central Pharmacy',
      ownerName: 'Dr. Tariq Shah',
      phone: '+92 334 8877665',
      category: 'Pharmacy & Care',
      address: 'Hospital Road, Batkhela',
      commissionRate: 7.5,
      status: ApprovalStatus.pending,
      appliedAt: DateTime.now().subtract(const Duration(hours: 8)),
    ),
  ];

  // 3. Riders Fleet & Verification Queue
  final List<AdminRiderApplication> riders = [
    AdminRiderApplication(
      id: 'RIDER-001',
      riderName: 'Kamran Khan',
      phone: '+92 344 1122334',
      cnic: '15402-1234567-1',
      vehicleType: 'Honda CG 125',
      plateNumber: 'BK-M-2024-88',
      rating: 4.9,
      completedTrips: 280,
      status: ApprovalStatus.approved,
      appliedAt: DateTime.now().subtract(const Duration(days: 60)),
    ),
    AdminRiderApplication(
      id: 'RIDER-002',
      riderName: 'Usman Ali',
      phone: '+92 313 4455667',
      cnic: '15402-7654321-3',
      vehicleType: 'Yamaha YBR 125',
      plateNumber: 'BK-M-2024-102',
      rating: 4.8,
      completedTrips: 194,
      status: ApprovalStatus.approved,
      appliedAt: DateTime.now().subtract(const Duration(days: 40)),
    ),
    AdminRiderApplication(
      id: 'RIDER-003',
      riderName: 'Zubair Shah',
      phone: '+92 301 7788990',
      cnic: '15402-9988776-5',
      vehicleType: 'United 100cc',
      plateNumber: 'BK-M-2025-14',
      rating: 5.0,
      completedTrips: 0,
      status: ApprovalStatus.pending,
      appliedAt: DateTime.now().subtract(const Duration(hours: 3)),
    ),
  ];

  // 4. Marketplace Categories
  final List<AdminCategory> categories = [
    AdminCategory(id: 'CAT-1', name: 'Restaurants & BBQ', iconName: 'restaurant', displayOrder: 1, isEnabled: true, productCount: 68),
    AdminCategory(id: 'CAT-2', name: 'Fresh Grocery', iconName: 'local_grocery_store', displayOrder: 2, isEnabled: true, productCount: 142),
    AdminCategory(id: 'CAT-3', name: 'Pharmacy & Care', iconName: 'local_pharmacy', displayOrder: 3, isEnabled: true, productCount: 85),
    AdminCategory(id: 'CAT-4', name: 'Bakery & Sweets', iconName: 'cake', displayOrder: 4, isEnabled: true, productCount: 34),
    AdminCategory(id: 'CAT-5', name: 'Fresh Fruits & Veg', iconName: 'eco', displayOrder: 5, isEnabled: true, productCount: 52),
    AdminCategory(id: 'CAT-6', name: 'General Stores', iconName: 'store', displayOrder: 6, isEnabled: false, productCount: 19),
  ];

  // 5. Dynamic Homepage Sections
  final List<AdminHomepageSection> homepageSections = [
    AdminHomepageSection(id: 'SEC-1', title: 'Top Promotional Hero Banners', sectionType: 'HeroCarousel', displayOrder: 1, isVisible: true),
    AdminHomepageSection(id: 'SEC-2', title: 'Explore Market Categories', sectionType: 'CategoryChipsGrid', displayOrder: 2, isVisible: true),
    AdminHomepageSection(id: 'SEC-3', title: 'Featured Parsalpanda Merchants', sectionType: 'FeaturedStoresSlider', displayOrder: 3, isVisible: true),
    AdminHomepageSection(id: 'SEC-4', title: 'Trending Lunch & BBQ Deals', sectionType: 'PopularProductsGrid', displayOrder: 4, isVisible: true),
    AdminHomepageSection(id: 'SEC-5', title: 'Special Weekend Discounts', sectionType: 'PromotionsBanner', displayOrder: 5, isVisible: false),
  ];

  // 6. Promotions & Campaigns
  final List<AdminPromotionCampaign> promotions = [
    AdminPromotionCampaign(
      id: 'PROM-101',
      title: 'Batkhela Grand BBQ Festival',
      storeName: 'Khyber Shinwari Tikka & Karahi',
      discountBannerText: 'Flat 15% OFF on all Shinwari Karahi & Tikka orders',
      startDate: DateTime.now().subtract(const Duration(days: 2)),
      endDate: DateTime.now().add(const Duration(days: 5)),
      isActive: true,
    ),
    AdminPromotionCampaign(
      id: 'PROM-102',
      title: 'Free Grocery Delivery Hour',
      storeName: 'Swat Valley Fresh Grocery',
      discountBannerText: 'Zero Delivery Fee on orders above Rs. 1,000',
      startDate: DateTime.now().subtract(const Duration(days: 1)),
      endDate: DateTime.now().add(const Duration(days: 7)),
      isActive: true,
    ),
  ];

  // 7. Cities & Zones Governance
  final List<AdminCityRegion> regionalCities = [
    AdminCityRegion(id: 'CITY-1', cityName: 'Batkhela (Central & Bypass)', province: 'Khyber Pakhtunkhwa', isActive: true, vendorCount: 34),
    AdminCityRegion(id: 'CITY-2', cityName: 'Timergara', province: 'Khyber Pakhtunkhwa', isActive: false, vendorCount: 0),
    AdminCityRegion(id: 'CITY-3', cityName: 'Thana', province: 'Khyber Pakhtunkhwa', isActive: false, vendorCount: 0),
    AdminCityRegion(id: 'CITY-4', cityName: 'Mingora / Swat', province: 'Khyber Pakhtunkhwa', isActive: false, vendorCount: 0),
    AdminCityRegion(id: 'CITY-5', cityName: 'Dargai', province: 'Khyber Pakhtunkhwa', isActive: false, vendorCount: 0),
  ];

  final PlatformSettings settings = PlatformSettings();

  // ----------------------------------------------------
  // GOVERNANCE ACTION METHODS
  // ----------------------------------------------------

  final Set<String> _inFlightPartnerMutations = <String>{};

  String _normalizePhone(String? raw) {
    if (raw == null) return '';
    var clean = raw.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.startsWith('0')) {
      clean = '+92${clean.substring(1)}';
    } else if (clean.startsWith('92') && !clean.startsWith('+')) {
      clean = '+$clean';
    } else if (!clean.startsWith('+') && clean.length >= 10) {
      clean = '+92$clean';
    }
    return clean;
  }

  Future<void> _pushVendorStatusMutation(AdminVendorApplication vendor, String statusStr) async {
    final mutationKey = vendor.userId ?? vendor.storeId ?? vendor.id;
    _inFlightPartnerMutations.add(mutationKey);
    if (vendor.storeId != null) _inFlightPartnerMutations.add(vendor.storeId!);
    if (vendor.userId != null) _inFlightPartnerMutations.add(vendor.userId!);
    try {
      await HostingerApiClient.instance.updateUserStatus(
        vendor.userId ?? vendor.id,
        statusStr,
        storeId: vendor.storeId,
      );
    } finally {
      _inFlightPartnerMutations.remove(mutationKey);
      if (vendor.storeId != null) _inFlightPartnerMutations.remove(vendor.storeId!);
      if (vendor.userId != null) _inFlightPartnerMutations.remove(vendor.userId!);
    }
  }

  void approveVendor(String id) {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index != -1) {
      vendors[index].status = ApprovalStatus.approved;
      notifyListeners();
      unawaited(_pushVendorStatusMutation(vendors[index], 'approved'));
    }
  }

  void rejectVendor(String id) {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index != -1) {
      vendors[index].status = ApprovalStatus.rejected;
      notifyListeners();
      unawaited(_pushVendorStatusMutation(vendors[index], 'rejected'));
    }
  }

  void suspendVendor(String id) {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index != -1) {
      vendors[index].status = ApprovalStatus.suspended;
      notifyListeners();
      unawaited(_pushVendorStatusMutation(vendors[index], 'suspended'));
    }
  }

  void reactivateVendor(String id) {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index != -1) {
      vendors[index].status = ApprovalStatus.approved;
      notifyListeners();
      unawaited(_pushVendorStatusMutation(vendors[index], 'approved'));
    }
  }

  void updateVendorCommission(String id, double commissionRate) {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index != -1) {
      final v = vendors[index];
      final sanitized = commissionRate.clamp(0.0, 50.0).toDouble();
      v.commissionRate = sanitized;
      notifyListeners();
      final targetStoreId = (v.storeId != null && v.storeId!.isNotEmpty) ? v.storeId! : v.id;
      unawaited(HostingerApiClient.instance.saveStore({
        'id': targetStoreId,
        if (v.userId != null && v.userId!.isNotEmpty) 'owner_user_id': v.userId,
        'name': v.businessName,
        'owner_name': v.ownerName,
        'phone': v.phone,
        'category_name': v.category,
        'address': v.address,
        'commission_rate': sanitized,
        'status': v.status.name,
        'is_active': v.status == ApprovalStatus.approved,
      }));
    }
  }

  Future<bool> updateVendorLocation(
    String id, {
    required String address,
    required double lat,
    required double lng,
    required double deliveryRadiusKm,
  }) async {
    final index = vendors.indexWhere((v) => v.id == id || v.userId == id || v.storeId == id);
    if (index == -1) return false;
    final v = vendors[index];
    final clampedRadius = deliveryRadiusKm.clamp(1.0, 50.0).toDouble();
    v.address = address.trim().isNotEmpty ? address.trim() : v.address;
    v.lat = lat;
    v.lng = lng;
    v.deliveryRadiusKm = clampedRadius;
    notifyListeners();

    final targetStoreId = (v.storeId != null && v.storeId!.isNotEmpty) ? v.storeId! : v.id;
    _inFlightPartnerMutations.add(targetStoreId);
    if (v.userId != null) _inFlightPartnerMutations.add(v.userId!);
    try {
      return await HostingerApiClient.instance.saveStore({
        'id': targetStoreId,
        if (v.userId != null && v.userId!.isNotEmpty) 'owner_user_id': v.userId,
        'name': v.businessName,
        'owner_name': v.ownerName,
        'phone': v.phone,
        'category_name': v.category,
        'address': v.address,
        'lat': lat,
        'lng': lng,
        'delivery_radius_km': clampedRadius,
        'commission_rate': v.commissionRate,
        'status': v.status.name,
        'is_active': v.status == ApprovalStatus.approved,
      });
    } finally {
      _inFlightPartnerMutations.remove(targetStoreId);
      if (v.userId != null) _inFlightPartnerMutations.remove(v.userId!);
    }
  }

  Future<void> _pushRiderStatusMutation(
    AdminRiderApplication rider,
    String statusStr, {
    String? assignedStoreId,
    String? assignedStoreName,
  }) async {
    _inFlightPartnerMutations.add(rider.id);
    try {
      await HostingerApiClient.instance.updateUserStatus(
        rider.id,
        statusStr,
        assignedStoreId: assignedStoreId,
        assignedStoreName: assignedStoreName,
      );
    } finally {
      _inFlightPartnerMutations.remove(rider.id);
    }
  }

  void approveRider(
    String id, {
    String assignedStoreId = 'ALL',
    String assignedStoreName = 'All Vendors',
  }) {
    final index = riders.indexWhere((r) => r.id == id);
    if (index != -1) {
      riders[index].status = ApprovalStatus.approved;
      riders[index].assignedStoreId = assignedStoreId;
      riders[index].assignedStoreName = assignedStoreName;
      notifyListeners();
      unawaited(
        _pushRiderStatusMutation(
          riders[index],
          'approved',
          assignedStoreId: assignedStoreId,
          assignedStoreName: assignedStoreName,
        ),
      );
    }
  }

  Future<bool> assignRiderToVendor(
    String id, {
    required String assignedStoreId,
    required String assignedStoreName,
  }) async {
    final index = riders.indexWhere((r) => r.id == id);
    if (index == -1) return false;
    riders[index].assignedStoreId = assignedStoreId;
    riders[index].assignedStoreName = assignedStoreName;
    notifyListeners();

    _inFlightPartnerMutations.add(id);
    try {
      return await HostingerApiClient.instance.assignRiderToVendor(
        riderId: id,
        assignedStoreId: assignedStoreId,
        assignedStoreName: assignedStoreName,
      );
    } finally {
      _inFlightPartnerMutations.remove(id);
    }
  }

  void rejectRider(String id) {
    final index = riders.indexWhere((r) => r.id == id);
    if (index != -1) {
      riders[index].status = ApprovalStatus.rejected;
      notifyListeners();
      unawaited(_pushRiderStatusMutation(riders[index], 'rejected'));
    }
  }

  void suspendRider(String id) {
    final index = riders.indexWhere((r) => r.id == id);
    if (index != -1) {
      riders[index].status = ApprovalStatus.suspended;
      notifyListeners();
      unawaited(_pushRiderStatusMutation(riders[index], 'suspended'));
    }
  }

  void reactivateRider(String id) {
    final index = riders.indexWhere((r) => r.id == id);
    if (index != -1) {
      riders[index].status = ApprovalStatus.approved;
      notifyListeners();
      unawaited(_pushRiderStatusMutation(riders[index], 'approved'));
    }
  }

  void toggleCategory(String id, bool enabled) {
    final index = categories.indexWhere((c) => c.id == id);
    if (index != -1) {
      categories[index].isEnabled = enabled;
      final c = categories[index];
      notifyListeners();
      unawaited(HostingerApiClient.instance.saveCategory({
        'id': c.id,
        'name': c.name,
        'icon_name': c.iconName,
        'display_order': c.displayOrder,
        'is_enabled': c.isEnabled,
        'product_count': c.productCount,
      }));
    }
  }

  void addCategory(String name, String iconName) {
    final newId = 'CAT-${DateTime.now().millisecondsSinceEpoch}';
    final cat = AdminCategory(
      id: newId,
      name: name,
      iconName: iconName,
      displayOrder: categories.length + 1,
      isEnabled: true,
      productCount: 0,
    );
    categories.add(cat);
    notifyListeners();
    unawaited(HostingerApiClient.instance.saveCategory({
      'id': cat.id,
      'name': cat.name,
      'icon_name': cat.iconName,
      'display_order': cat.displayOrder,
      'is_enabled': cat.isEnabled,
      'product_count': cat.productCount,
    }));
  }

  void deleteCategory(String id) {
    categories.removeWhere((c) => c.id == id);
    notifyListeners();
    unawaited(HostingerApiClient.instance.deleteCategory(id));
  }

  void toggleHomepageSection(String id, bool visible) {
    final index = homepageSections.indexWhere((s) => s.id == id);
    if (index != -1) {
      homepageSections[index].isVisible = visible;
      notifyListeners();
    }
  }

  void togglePromotion(String id, bool active) {
    final index = promotions.indexWhere((p) => p.id == id);
    if (index != -1) {
      promotions[index].isActive = active;
      final p = promotions[index];
      notifyListeners();
      unawaited(HostingerApiClient.instance.savePromotion({
        'id': p.id,
        'title': p.title,
        'store_name': p.storeName,
        'discount_banner_text': p.discountBannerText,
        'start_date': p.startDate.toIso8601String(),
        'end_date': p.endDate.toIso8601String(),
        'is_active': p.isActive,
      }));
    }
  }

  void addPromotion({
    required String title,
    required String storeName,
    required String discountBannerText,
  }) {
    final prom = AdminPromotionCampaign(
      id: 'PROM-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      storeName: storeName.isEmpty ? 'All Parsalpanda Stores' : storeName,
      discountBannerText: discountBannerText,
      startDate: DateTime.now(),
      endDate: DateTime.now().add(const Duration(days: 14)),
      isActive: true,
    );
    promotions.insert(0, prom);
    notifyListeners();
    unawaited(HostingerApiClient.instance.savePromotion({
      'id': prom.id,
      'title': prom.title,
      'store_name': prom.storeName,
      'discount_banner_text': prom.discountBannerText,
      'start_date': prom.startDate.toIso8601String(),
      'end_date': prom.endDate.toIso8601String(),
      'is_active': prom.isActive,
    }));
  }

  void deletePromotion(String id) {
    promotions.removeWhere((p) => p.id == id);
    notifyListeners();
    unawaited(HostingerApiClient.instance.deletePromotion(id));
  }

  void toggleRegionalCity(String id, bool active) {
    final index = regionalCities.indexWhere((c) => c.id == id);
    if (index != -1) {
      regionalCities[index].isActive = active;
      notifyListeners();
    }
  }

  void addRegionalCity(String cityName, String province) {
    final trimmed = cityName.trim();
    if (trimmed.isEmpty) return;
    regionalCities.add(
      AdminCityRegion(
        id: 'CITY-${DateTime.now().millisecondsSinceEpoch}',
        cityName: trimmed,
        province: province.trim().isEmpty ? 'Khyber Pakhtunkhwa' : province.trim(),
        isActive: false,
        vendorCount: 0,
      ),
    );
    notifyListeners();
  }

  Future<bool> updateSettings({
    String? marketplaceName,
    String? defaultCity,
    double? baseDeliveryFee,
    double? perKmDeliveryFee,
    double? freeDeliveryThreshold,
    double? platformFee,
    double? platformCommissionPercent,
    String? supportPhone,
    String? jazzcashTitle,
    String? jazzcashNumber,
    String? easypaisaTitle,
    String? easypaisaNumber,
  }) async {
    if (marketplaceName != null) settings.marketplaceName = marketplaceName;
    if (defaultCity != null) settings.defaultCity = defaultCity;
    if (baseDeliveryFee != null) settings.baseDeliveryFee = baseDeliveryFee;
    if (perKmDeliveryFee != null) settings.perKmDeliveryFee = perKmDeliveryFee;
    if (freeDeliveryThreshold != null) settings.freeDeliveryThreshold = freeDeliveryThreshold;
    if (platformFee != null) settings.platformFee = platformFee;
    if (platformCommissionPercent != null) {
      settings.platformCommissionPercent = platformCommissionPercent;
    }
    if (supportPhone != null) settings.supportPhone = supportPhone;
    if (jazzcashTitle != null) settings.jazzcashTitle = jazzcashTitle;
    if (jazzcashNumber != null) settings.jazzcashNumber = jazzcashNumber;
    if (easypaisaTitle != null) settings.easypaisaTitle = easypaisaTitle;
    if (easypaisaNumber != null) settings.easypaisaNumber = easypaisaNumber;
    notifyListeners();
    return HostingerApiClient.instance.savePlatformSettings({
      'marketplaceName': settings.marketplaceName,
      'defaultCity': settings.defaultCity,
      'currency': settings.currency,
      'baseDeliveryFee': settings.baseDeliveryFee,
      'perKmDeliveryFee': settings.perKmDeliveryFee,
      'freeDeliveryThreshold': settings.freeDeliveryThreshold,
      'platformFee': settings.platformFee,
      'platformCommissionPercent': settings.platformCommissionPercent,
      'supportPhone': settings.supportPhone,
      'urduEnabled': settings.urduEnabled,
      'jazzcashTitle': settings.jazzcashTitle,
      'jazzcashNumber': settings.jazzcashNumber,
      'easypaisaTitle': settings.easypaisaTitle,
      'easypaisaNumber': settings.easypaisaNumber,
    });
  }

  Timer? _syncTimer;
  bool _syncStarted = false;

  void startLiveSync() {
    if (_syncStarted || HostingerApiClient.instance.isTestEnvironment) return;
    _syncStarted = true;
    unawaited(syncFromMySql());
    _syncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(syncFromMySql());
    });
  }

  void stopLiveSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _syncStarted = false;
  }

  ApprovalStatus _parseApprovalStatus(String raw) {
    final s = raw.toLowerCase().trim();
    if (s == 'approved' || s == 'active') return ApprovalStatus.approved;
    if (s == 'suspended') return ApprovalStatus.suspended;
    if (s == 'rejected') return ApprovalStatus.rejected;
    return ApprovalStatus.pending;
  }

  Future<void> syncFromMySql() async {
    if (HostingerApiClient.instance.isTestEnvironment) return;
    final state = await HostingerApiClient.instance.fetchState();
    if (state == null) return;

    // Lightweight aggregate KPIs only (no individual customer/order row downloads)
    final rawStats = state['stats'];
    if (rawStats is Map) {
      final totOrd = rawStats['total_orders'];
      final totCust = rawStats['total_customers'];
      if (totOrd is num) platformTotalOrders = totOrd.toInt();
      if (totCust is num) platformTotalCustomers = totCust.toInt();
    }

    // Build deterministic store lookup from btk_stores
    final rawStores = state['stores'];
    final storeMaps = <Map<String, dynamic>>[];
    final storeById = <String, Map<String, dynamic>>{};
    final storeByOwnerId = <String, Map<String, dynamic>>{};
    final storeByPhone = <String, Map<String, dynamic>>{};
    final consumedStoreIds = <String>{};

    if (rawStores is List) {
      for (final item in rawStores) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final sid = map['id']?.toString().trim() ?? '';
        if (sid.isEmpty) continue;
        storeMaps.add(map);
        storeById[sid] = map;
        final ownerUid = (map['owner_user_id'] ?? map['user_id'])?.toString().trim() ?? '';
        if (ownerUid.isNotEmpty) {
          storeByOwnerId[ownerUid] = map;
        }
        final normPhone = _normalizePhone(map['phone']?.toString());
        if (normPhone.isNotEmpty) {
          storeByPhone[normPhone] = map;
        }
      }
    }

    // 1. Merge partner accounts (vendors & riders) deterministically using userId + storeId + normalized phone
    final rawUsers = state['users'];
    if (rawUsers is List && rawUsers.isNotEmpty) {
      for (final item in rawUsers) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final role = (map['role'] ?? '').toString().toLowerCase();
        final uid = (map['id'] ?? '').toString().trim();
        if (uid.isEmpty) continue;
        final userPhoneRaw = map['phone']?.toString() ?? '';
        final userPhoneNorm = _normalizePhone(userPhoneRaw);
        final userStatus = _parseApprovalStatus((map['status'] ?? 'pending').toString());

        if (role == 'vendor') {
          var linkedStoreId = map['store_id']?.toString().trim() ?? '';
          Map<String, dynamic>? linkedStore;
          if (linkedStoreId.isNotEmpty && storeById.containsKey(linkedStoreId)) {
            linkedStore = storeById[linkedStoreId];
          } else if (storeByOwnerId.containsKey(uid)) {
            linkedStore = storeByOwnerId[uid];
            linkedStoreId = linkedStore!['id']?.toString().trim() ?? '';
          } else if (userPhoneNorm.isNotEmpty && storeByPhone.containsKey(userPhoneNorm)) {
            linkedStore = storeByPhone[userPhoneNorm];
            linkedStoreId = linkedStore!['id']?.toString().trim() ?? '';
          }

          if (linkedStoreId.isNotEmpty) {
            consumedStoreIds.add(linkedStoreId);
          }

          final resolvedName = (linkedStore?['name']?.toString().trim().isNotEmpty == true)
              ? linkedStore!['name'].toString().trim()
              : (map['store_name']?.toString().trim().isNotEmpty == true
                  ? map['store_name'].toString().trim()
                  : (map['full_name']?.toString() ?? 'New Vendor'));
          final resolvedOwner = map['full_name']?.toString().trim().isNotEmpty == true
              ? map['full_name'].toString().trim()
              : (linkedStore?['owner_name']?.toString() ?? 'Store Owner');
          final resolvedCategory = map['category']?.toString().trim().isNotEmpty == true
              ? map['category'].toString().trim()
              : (linkedStore?['category_name']?.toString() ?? 'Restaurants & BBQ');
          final resolvedAddress = (linkedStore?['address']?.toString().trim().isNotEmpty == true)
              ? linkedStore!['address'].toString().trim()
              : (map['address']?.toString().trim().isNotEmpty == true
                  ? map['address'].toString().trim()
                  : 'Main Bazaar, Batkhela');
          final resolvedComm = (linkedStore?['commission_rate'] as num?)?.toDouble();
          final resolvedLat = (linkedStore?['lat'] as num?)?.toDouble() ??
              (linkedStore?['latitude'] as num?)?.toDouble() ??
              (map['lat'] as num?)?.toDouble();
          final resolvedLng = (linkedStore?['lng'] as num?)?.toDouble() ??
              (linkedStore?['longitude'] as num?)?.toDouble() ??
              (map['lng'] as num?)?.toDouble();
          final resolvedRadius = (linkedStore?['delivery_radius_km'] as num?)?.toDouble() ??
              (map['delivery_radius_km'] as num?)?.toDouble() ??
              5.0;

          final isMutating = _inFlightPartnerMutations.contains(uid) ||
              (linkedStoreId.isNotEmpty && _inFlightPartnerMutations.contains(linkedStoreId));

          // Find any matching existing vendor row (by userId, storeId, or normalized phone)
          final matchingIndices = <int>[];
          for (var i = 0; i < vendors.length; i++) {
            final v = vendors[i];
            final sameUser = v.userId == uid || v.id == uid;
            final sameStore = linkedStoreId.isNotEmpty &&
                (v.storeId == linkedStoreId || v.id == linkedStoreId);
            final samePhone = userPhoneNorm.isNotEmpty &&
                _normalizePhone(v.phone) == userPhoneNorm;
            if (sameUser || sameStore || samePhone) {
              matchingIndices.add(i);
            }
          }

          if (matchingIndices.isNotEmpty) {
            final keepIdx = matchingIndices.first;
            // Remove any accidental duplicate cards for the same merchant
            for (var j = matchingIndices.length - 1; j >= 1; j--) {
              vendors.removeAt(matchingIndices[j]);
            }
            final v = vendors[keepIdx];
            v.userId = uid;
            if (linkedStoreId.isNotEmpty) v.storeId = linkedStoreId;
            v.businessName = resolvedName;
            v.ownerName = resolvedOwner;
            if (userPhoneRaw.isNotEmpty) v.phone = userPhoneRaw;
            v.category = resolvedCategory;
            if (!isMutating) {
              v.address = resolvedAddress;
              v.lat = resolvedLat;
              v.lng = resolvedLng;
              v.deliveryRadiusKm = resolvedRadius;
              v.status = userStatus;
            }
            if (resolvedComm != null) v.commissionRate = resolvedComm;
          } else {
            vendors.insert(
              0,
              AdminVendorApplication(
                id: uid,
                userId: uid,
                storeId: linkedStoreId.isNotEmpty ? linkedStoreId : null,
                businessName: resolvedName,
                ownerName: resolvedOwner,
                phone: userPhoneRaw,
                category: resolvedCategory,
                address: resolvedAddress,
                lat: resolvedLat,
                lng: resolvedLng,
                deliveryRadiusKm: resolvedRadius,
                commissionRate: resolvedComm ?? settings.platformCommissionPercent,
                status: userStatus,
                appliedAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
              ),
            );
          }
        } else if (role == 'rider') {
          final isMutating = _inFlightPartnerMutations.contains(uid);
          final assignedStoreId = (map['assigned_store_id']?.toString().trim().isNotEmpty == true)
              ? map['assigned_store_id'].toString().trim()
              : 'ALL';
          final assignedStoreName = (map['assigned_store_name']?.toString().trim().isNotEmpty == true)
              ? map['assigned_store_name'].toString().trim()
              : (assignedStoreId == 'ALL' ? 'All Vendors' : 'Assigned Vendor');
          final availStatus = (map['availability_status']?.toString().trim().isNotEmpty == true)
              ? map['availability_status'].toString().trim()
              : 'free';

          final idx = riders.indexWhere(
            (r) =>
                r.id == uid ||
                (userPhoneNorm.isNotEmpty && _normalizePhone(r.phone) == userPhoneNorm),
          );
          if (idx != -1) {
            if (!isMutating) {
              riders[idx].status = userStatus;
              riders[idx].assignedStoreId = assignedStoreId;
              riders[idx].assignedStoreName = assignedStoreName;
              riders[idx].availabilityStatus = availStatus;
            }
          } else {
            riders.insert(
              0,
              AdminRiderApplication(
                id: uid,
                riderName: map['full_name']?.toString() ?? 'New Rider',
                phone: userPhoneRaw,
                username: map['username']?.toString(),
                cnic: map['cnic']?.toString() ?? '15402-XXXXXXX-X',
                licenseNumber: map['license_number']?.toString(),
                vehicleType: map['vehicle_type']?.toString() ?? 'Motorcycle (125cc)',
                plateNumber: (map['plate_number'] ?? map['vehicle_number'])?.toString() ?? 'BK-1234',
                assignedStoreId: assignedStoreId,
                assignedStoreName: assignedStoreName,
                availabilityStatus: availStatus,
                rating: 5.0,
                completedTrips: 0,
                status: userStatus,
                appliedAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
              ),
            );
          }
        }
      }
    }

    // 2. Sync any standalone stores from btk_stores not already paired with a btk_users vendor row
    for (final map in storeMaps) {
      final storeId = map['id']?.toString().trim() ?? '';
      final storeName = map['name']?.toString().trim() ?? '';
      if (storeId.isEmpty || storeName.isEmpty || consumedStoreIds.contains(storeId)) {
        continue;
      }
      final appStatus = _parseApprovalStatus((map['status'] ?? 'approved').toString());
      final comm = (map['commission_rate'] as num?)?.toDouble();
      final sLat = (map['lat'] as num?)?.toDouble() ?? (map['latitude'] as num?)?.toDouble();
      final sLng = (map['lng'] as num?)?.toDouble() ?? (map['longitude'] as num?)?.toDouble();
      final sRadius = (map['delivery_radius_km'] as num?)?.toDouble() ?? 5.0;
      final ownerUid = (map['owner_user_id'] ?? map['user_id'])?.toString().trim();
      final isMutating = _inFlightPartnerMutations.contains(storeId) ||
          (ownerUid != null && _inFlightPartnerMutations.contains(ownerUid));

      final index = vendors.indexWhere(
        (v) =>
            v.storeId == storeId ||
            v.id == storeId ||
            v.businessName.toLowerCase() == storeName.toLowerCase(),
      );
      if (index != -1) {
        vendors[index].storeId = storeId;
        if (ownerUid != null && ownerUid.isNotEmpty) {
          vendors[index].userId = ownerUid;
        }
        if (!isMutating) {
          vendors[index].status = appStatus;
          vendors[index].lat = sLat;
          vendors[index].lng = sLng;
          vendors[index].deliveryRadiusKm = sRadius;
          if (map['address'] != null && map['address'].toString().trim().isNotEmpty) {
            vendors[index].address = map['address'].toString().trim();
          }
        }
        if (comm != null) vendors[index].commissionRate = comm;
      } else {
        vendors.add(
          AdminVendorApplication(
            id: storeId,
            userId: (ownerUid != null && ownerUid.isNotEmpty) ? ownerUid : null,
            storeId: storeId,
            businessName: storeName,
            ownerName: map['owner_name']?.toString() ?? 'Verified Merchant',
            phone: map['phone']?.toString() ?? '+92 345 9876543',
            category: map['category_name']?.toString() ?? 'Retail Store',
            address: map['address']?.toString() ?? 'Main Bazaar, Batkhela',
            lat: sLat,
            lng: sLng,
            deliveryRadiusKm: sRadius,
            commissionRate: comm ?? settings.platformCommissionPercent,
            status: appStatus,
            appliedAt: DateTime.now().subtract(const Duration(days: 15)),
          ),
        );
      }
    }

    final rawCategories = state['categories'];
    if (rawCategories is List && rawCategories.isNotEmpty) {
      categories
        ..clear()
        ..addAll(
          rawCategories.whereType<Map<dynamic, dynamic>>().map((raw) {
            final map = Map<String, dynamic>.from(raw);
            return AdminCategory(
              id: map['id']?.toString() ?? 'CAT',
              name: map['name']?.toString() ?? 'Category',
              iconName: map['icon_name']?.toString() ?? map['iconName']?.toString() ?? 'store',
              displayOrder: (map['display_order'] as num?)?.toInt() ?? 0,
              isEnabled: map['is_enabled'] as bool? ?? map['isEnabled'] as bool? ?? true,
              productCount: (map['product_count'] as num?)?.toInt() ?? 0,
            );
          }),
        );
    }

    final rawPromotions = state['promotions'];
    if (rawPromotions is List && rawPromotions.isNotEmpty) {
      promotions
        ..clear()
        ..addAll(
          rawPromotions.whereType<Map<dynamic, dynamic>>().map((raw) {
            final map = Map<String, dynamic>.from(raw);
            return AdminPromotionCampaign(
              id: map['id']?.toString() ?? 'PROM',
              title: map['title']?.toString() ?? 'Promotion',
              storeName: map['store_name']?.toString() ?? map['storeName']?.toString() ?? 'Parsalpanda Store',
              discountBannerText: map['discount_banner_text']?.toString() ?? map['discountBannerText']?.toString() ?? '',
              startDate: DateTime.tryParse(map['start_date']?.toString() ?? '') ?? DateTime.now(),
              endDate: DateTime.tryParse(map['end_date']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 7)),
              isActive: map['is_active'] as bool? ?? map['isActive'] as bool? ?? true,
            );
          }),
        );
    }

    final rawSettings = state['settings'];
    if (rawSettings is Map) {
      if (rawSettings['marketplaceName'] != null) settings.marketplaceName = rawSettings['marketplaceName'].toString();
      if (rawSettings['defaultCity'] != null) settings.defaultCity = rawSettings['defaultCity'].toString();
      final baseFee = rawSettings['baseDeliveryFee'] ?? rawSettings['base_delivery_fee'];
      final perKm = rawSettings['perKmDeliveryFee'] ?? rawSettings['per_km_delivery_fee'];
      final freeThr = rawSettings['freeDeliveryThreshold'] ?? rawSettings['free_delivery_threshold'];
      final platFee = rawSettings['platformFee'] ?? rawSettings['platform_fee'];
      final commPct = rawSettings['platformCommissionPercent'] ?? rawSettings['default_commission_rate'];
      if (baseFee is num) settings.baseDeliveryFee = baseFee.toDouble();
      if (perKm is num) settings.perKmDeliveryFee = perKm.toDouble();
      if (freeThr is num) settings.freeDeliveryThreshold = freeThr.toDouble();
      if (platFee is num) settings.platformFee = platFee.toDouble();
      if (commPct is num) settings.platformCommissionPercent = commPct.toDouble();
      if (rawSettings['supportPhone'] != null) settings.supportPhone = rawSettings['supportPhone'].toString();
      final jcTitle = rawSettings['jazzcashTitle'] ?? rawSettings['jazzcash_title'];
      final jcNumber = rawSettings['jazzcashNumber'] ?? rawSettings['jazzcash_number'];
      final epTitle = rawSettings['easypaisaTitle'] ?? rawSettings['easypaisa_title'];
      final epNumber = rawSettings['easypaisaNumber'] ?? rawSettings['easypaisa_number'];
      if (jcTitle != null) settings.jazzcashTitle = jcTitle.toString();
      if (jcNumber != null) settings.jazzcashNumber = jcNumber.toString();
      if (epTitle != null) settings.easypaisaTitle = epTitle.toString();
      if (epNumber != null) settings.easypaisaNumber = epNumber.toString();
    }

    notifyListeners();
  }
}
