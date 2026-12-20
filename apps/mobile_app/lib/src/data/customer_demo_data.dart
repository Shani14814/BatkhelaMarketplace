import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';

/// Promotional Hero Campaign Banner Model
class MarketplacePromoBanner {
  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String ctaLabel;
  final Color primaryColor;
  final Color accentColor;
  final IconData icon;
  final String imageUrl;
  final String targetCategoryId;

  const MarketplacePromoBanner({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.ctaLabel,
    required this.primaryColor,
    required this.accentColor,
    required this.icon,
    required this.imageUrl,
    this.targetCategoryId = 'all',
  });
}

/// Category Model for Customer Marketplace Navigation
class MarketplaceCategory {
  final String id;
  final String name;
  final String urduName;
  final IconData icon;
  final Color accentColor;
  final String emoji;

  const MarketplaceCategory({
    required this.id,
    required this.name,
    required this.urduName,
    required this.icon,
    required this.accentColor,
    this.emoji = '⭐',
  });
}

/// Store Model with UI metadata for Customer Discovery & Vendor Switching
class DemoStore {
  final String id;
  final String name;
  final String categoryId;
  final String categoryName;
  final String description;
  final String address;
  final double rating;
  final int reviewCount;
  final String deliveryTime;
  final String deliveryFee;
  final List<String> badges;
  final bool isOpen;
  final String? imageUrl;
  final String? logoUrl;
  final String ownerName;
  final String phone;
  final String operatingHours;
  final double lat;
  final double lng;
  final double deliveryRadiusKm;
  final double? distanceKm;
  final List<Product> products;

  const DemoStore({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.address,
    required this.rating,
    required this.reviewCount,
    required this.deliveryTime,
    required this.deliveryFee,
    this.badges = const [],
    this.isOpen = true,
    this.imageUrl,
    this.logoUrl,
    this.ownerName = 'Verified Parsalpanda Merchant',
    this.phone = '',
    this.operatingHours = '09:00 AM – 11:00 PM (Daily)',
    this.lat = 34.6186,
    this.lng = 71.9723,
    this.deliveryRadiusKm = 5.0,
    this.distanceKm,
    this.products = const [],
  });

  Map<String, dynamic> toJson({int sortOrder = 99}) {
    return {
      'id': id,
      'sort_order': sortOrder,
      'name': name,
      'category_id': categoryId,
      'category_name': categoryName,
      'description': description,
      'address': address,
      'rating': rating,
      'review_count': reviewCount,
      'delivery_time': deliveryTime,
      'delivery_fee': deliveryFee,
      'badges': badges,
      'is_open': isOpen,
      'image_url': imageUrl,
      'logo_url': logoUrl,
      'owner_name': ownerName,
      'phone': phone,
      'operating_hours': operatingHours,
      'lat': lat,
      'lng': lng,
      'delivery_radius_km': deliveryRadiusKm,
      if (distanceKm != null) 'distance_km': distanceKm,
    };
  }

  factory DemoStore.fromJson(Map<String, dynamic> json, List<Product> storeProducts) {
    return DemoStore(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Parsalpanda Store',
      categoryId: json['category_id']?.toString() ?? 'food',
      categoryName: json['category_name']?.toString() ?? 'Restaurants & BBQ',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? 'Main Bazaar, Batkhela',
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      deliveryTime: json['delivery_time']?.toString() ?? '25-35 min',
      deliveryFee: json['delivery_fee']?.toString() ?? 'PKR 60',
      badges: (json['badges'] is List)
          ? (json['badges'] as List).map((e) => e.toString()).toList()
          : const ['Verified'],
      isOpen: json['is_open'] is bool ? json['is_open'] as bool : true,
      imageUrl: json['image_url']?.toString(),
      logoUrl: json['logo_url']?.toString(),
      ownerName: json['owner_name']?.toString() ?? 'Verified Parsalpanda Merchant',
      phone: json['phone']?.toString() ?? '',
      operatingHours: json['operating_hours']?.toString() ?? '09:00 AM – 11:00 PM (Daily)',
      lat: (json['lat'] as num?)?.toDouble() ??
          (json['latitude'] as num?)?.toDouble() ??
          34.6186,
      lng: (json['lng'] as num?)?.toDouble() ??
          (json['longitude'] as num?)?.toDouble() ??
          71.9723,
      deliveryRadiusKm: (json['delivery_radius_km'] as num?)?.toDouble() ?? 5.0,
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      products: storeProducts,
    );
  }
}

/// Centralized Customer Marketplace State for Parsalpanda
/// Starts STRICTLY EMPTY for live stores & orders — populated exclusively from MySQL `action=state`.
class CustomerDemoData {
  static String activeDeliveryAddress = 'Main Bazaar, Near Clock Tower, Batkhela';
  static double? activeCustomerLat;
  static double? activeCustomerLng;
  static bool hasResolvedCustomerLocation = false;
  static bool nearbyFilterApplied = false;

  // Generic Category Promotional Hero Banners (No hardcoded fake merchant names)
  static const List<MarketplacePromoBanner> _defaultPromoBanners = [
    MarketplacePromoBanner(
      id: 'banner-1',
      title: 'FAST FOOD.\nBURGERS &\nKARAHI.',
      subtitle: 'Fresh meals delivered across Batkhela.',
      tag: 'HOT & FRESH',
      ctaLabel: 'Order Now',
      primaryColor: Color(0xFFB91C1C),
      accentColor: Color(0xFF7F1D1D),
      icon: Icons.lunch_dining,
      imageUrl: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=600&auto=format&fit=crop&q=80',
      targetCategoryId: 'fastfood',
    ),
    MarketplacePromoBanner(
      id: 'banner-2',
      title: 'DAILY GROCERY.\nFARM FRESH.\nDELIVERED.',
      subtitle: 'Atta, Rice, Milk & Sabzi in 25 mins.',
      tag: 'SUPER MART',
      ctaLabel: 'Shop Grocery',
      primaryColor: Color(0xFF0F766E),
      accentColor: Color(0xFF115E59),
      icon: Icons.shopping_basket,
      imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?w=600&auto=format&fit=crop&q=80',
      targetCategoryId: 'grocery',
    ),
    MarketplacePromoBanner(
      id: 'banner-3',
      title: '24/7 MEDICINE.\nPHARMACY\nEXPRESS.',
      subtitle: 'Genuine medicines & care at your door.',
      tag: 'HEALTH CARE',
      ctaLabel: 'Order Meds',
      primaryColor: Color(0xFF9F1239),
      accentColor: Color(0xFF881337),
      icon: Icons.medical_services_outlined,
      imageUrl: 'https://images.unsplash.com/photo-1584308666744-24d5c474f2ae?w=600&auto=format&fit=crop&q=80',
      targetCategoryId: 'pharmacy',
    ),
    MarketplacePromoBanner(
      id: 'banner-4',
      title: 'CHILLED DRINKS.\nSHAKES &\nBAKERY.',
      subtitle: 'Ice-cold beverages, shakes & sweets.',
      tag: 'COOL & SWEET',
      ctaLabel: 'Order Drinks',
      primaryColor: Color(0xFF1E3A8A),
      accentColor: Color(0xFF172554),
      icon: Icons.local_drink,
      imageUrl: 'https://images.unsplash.com/photo-1572490122747-3968b75cc699?w=600&auto=format&fit=crop&q=80',
      targetCategoryId: 'colddrinks',
    ),
    MarketplacePromoBanner(
      id: 'banner-5',
      title: 'LOCAL BBQ.\nTIKKA & KARAHI\nPERFECTED.',
      subtitle: 'Charcoal grilled specialties near you.',
      tag: 'BBQ FEAST',
      ctaLabel: 'Order BBQ',
      primaryColor: Color(0xFF9A3412),
      accentColor: Color(0xFF7C2D12),
      icon: Icons.local_fire_department,
      imageUrl: 'https://images.unsplash.com/photo-1544025162-d76694265947?w=600&auto=format&fit=crop&q=80',
      targetCategoryId: 'restaurants',
    ),
  ];

  static final List<MarketplacePromoBanner> promoBanners = List<MarketplacePromoBanner>.from(_defaultPromoBanners);

  // Standard Marketplace Taxonomy Categories
  static const List<MarketplaceCategory> _defaultCategories = [
    MarketplaceCategory(
      id: 'all',
      name: 'Featured',
      urduName: 'تمام',
      icon: Icons.star_rounded,
      accentColor: Color(0xFFC8102E),
      emoji: '⭐',
    ),
    MarketplaceCategory(
      id: 'grocery',
      name: 'Grocery',
      urduName: 'کریانہ و راشن',
      icon: Icons.shopping_basket_rounded,
      accentColor: Color(0xFF15803D),
      emoji: '🛒',
    ),
    MarketplaceCategory(
      id: 'pharmacy',
      name: 'Medicine',
      urduName: 'فارمیسی و ادویات',
      icon: Icons.medication_rounded,
      accentColor: Color(0xFFDC2626),
      emoji: '💊',
    ),
    MarketplaceCategory(
      id: 'fastfood',
      name: 'Fast Food',
      urduName: 'برگر اور فاسٹ فوڈ',
      icon: Icons.lunch_dining_rounded,
      accentColor: Color(0xFFD97706),
      emoji: '🍔',
    ),
    MarketplaceCategory(
      id: 'colddrinks',
      name: 'Cold Drinks',
      urduName: 'کولڈ ڈرنکس اور شیکس',
      icon: Icons.local_drink_rounded,
      accentColor: Color(0xFF0284C7),
      emoji: '🥤',
    ),
    MarketplaceCategory(
      id: 'restaurants',
      name: 'BBQ & Karahi',
      urduName: 'ریستوران و تکہ',
      icon: Icons.restaurant_rounded,
      accentColor: Color(0xFFB91C1C),
      emoji: '🍖',
    ),
    MarketplaceCategory(
      id: 'bakery',
      name: 'Bakery',
      urduName: 'مٹھائی اور بیکری',
      icon: Icons.cake_rounded,
      accentColor: Color(0xFFEA580C),
      emoji: '🍰',
    ),
    MarketplaceCategory(
      id: 'produce',
      name: 'Fruits & Honey',
      urduName: 'تازہ پھل اور شہد',
      icon: Icons.eco_rounded,
      accentColor: Color(0xFF16A34A),
      emoji: '🍎',
    ),
    MarketplaceCategory(
      id: 'electronics',
      name: 'Electronics',
      urduName: 'موبائل و الیکٹرانکس',
      icon: Icons.devices_other_rounded,
      accentColor: Color(0xFF2563EB),
      emoji: '📱',
    ),
    MarketplaceCategory(
      id: 'fashion',
      name: 'Fashion',
      urduName: 'کپڑے اور چپل',
      icon: Icons.checkroom_rounded,
      accentColor: Color(0xFF7C3AED),
      emoji: '👞',
    ),
  ];

  static final List<MarketplaceCategory> categories = List<MarketplaceCategory>.from(_defaultCategories);

  /// Updates categories live from Admin MySQL persistence while keeping Featured ('all') chip first
  static void applySyncedCategories(List<dynamic> rawCategories) {
    if (rawCategories.isEmpty) return;
    final synced = <MarketplaceCategory>[_defaultCategories.first];
    for (final item in rawCategories) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final enabled = map['is_enabled'] as bool? ?? map['isEnabled'] as bool? ?? true;
      if (!enabled) continue;
      final rawName = (map['name'] ?? '').toString().trim();
      if (rawName.isEmpty) continue;
      final lower = rawName.toLowerCase();
      final matched = _defaultCategories.cast<MarketplaceCategory?>().firstWhere(
            (c) =>
                c != null &&
                c.id != 'all' &&
                (c.name.toLowerCase() == lower ||
                    lower.contains(c.id) ||
                    (lower.contains('bbq') && c.id == 'restaurants')),
            orElse: () => null,
          );
      if (matched != null) {
        synced.add(matched);
      } else {
        synced.add(
          MarketplaceCategory(
            id: (map['id'] ?? lower.replaceAll(RegExp(r'[^a-z0-9]+'), '_')).toString(),
            name: rawName,
            urduName: rawName,
            icon: Icons.store_rounded,
            accentColor: const Color(0xFFC8102E),
            emoji: '🏪',
          ),
        );
      }
    }
    if (synced.length > 1) {
      categories
        ..clear()
        ..addAll(synced);
    }
  }

  /// Syncs active admin promotions into the homepage banner carousel
  static void applySyncedPromotions(List<dynamic> rawPromotions) {
    if (rawPromotions.isEmpty) return;
    final activeProms = <MarketplacePromoBanner>[];
    for (var i = 0; i < rawPromotions.length; i++) {
      final item = rawPromotions[i];
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final isActive = map['is_active'] as bool? ?? map['isActive'] as bool? ?? true;
      if (!isActive) continue;
      final title = (map['title'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final fallback = _defaultPromoBanners[i % _defaultPromoBanners.length];
      final bannerText = (map['discount_banner_text'] ?? map['discountBannerText'] ?? '').toString().trim();
      final storeName = (map['store_name'] ?? map['storeName'] ?? 'Parsalpanda Offer').toString().trim();
      activeProms.add(
        MarketplacePromoBanner(
          id: (map['id'] ?? 'prom-$i').toString(),
          title: title.toUpperCase(),
          subtitle: bannerText.isNotEmpty ? bannerText : fallback.subtitle,
          tag: storeName.toUpperCase(),
          ctaLabel: fallback.ctaLabel,
          primaryColor: fallback.primaryColor,
          accentColor: fallback.accentColor,
          icon: fallback.icon,
          imageUrl: fallback.imageUrl,
          targetCategoryId: fallback.targetCategoryId,
        ),
      );
    }
    if (activeProms.isNotEmpty) {
      promoBanners
        ..clear()
        ..addAll(activeProms);
    }
  }

  // Live Stores synced strictly from MySQL (EMPTY by default — zero hardcoded fake stores)
  static final List<DemoStore> stores = [];

  // Live Customer Orders synced strictly from MySQL (EMPTY by default — zero hardcoded fake orders)
  static final List<MarketplaceOrder> initialOrders = [];

  static List<MarketplaceOrder> get demoOrders => initialOrders;

  static void resetToEmpty() {
    stores.clear();
    initialOrders.clear();
    nearbyFilterApplied = false;
  }

  /// Isolated test-only fixture seeder — NEVER called in live production runtime.
  @visibleForTesting
  static void seedDemoFixturesForTesting() {
    stores
      ..clear()
      ..add(
        DemoStore(
          id: 'store-test-1',
          name: 'Test Shinwari Kitchen',
          categoryId: 'restaurants',
          categoryName: 'Restaurants & BBQ',
          description: 'Authentic Mutton Karahi, Chapli Kabab & Hot Naan',
          address: 'Main GT Road, Batkhela',
          rating: 4.9,
          reviewCount: 42,
          deliveryTime: '25-35 min',
          deliveryFee: 'Free Delivery',
          badges: const ['Top Rated', 'Featured'],
          isOpen: true,
          imageUrl: 'https://images.unsplash.com/photo-1544025162-d76694265947?w=600&auto=format&fit=crop&q=80',
          products: [
            Product(
              id: 'p-test-101',
              vendorId: 'store-test-1',
              name: 'Shinwari Mutton Karahi (Full KG)',
              description: 'Prepared with fresh tomatoes and green chillies',
              price: 2400.0,
              discountPrice: 2150.0,
              category: 'Karahi Special',
              imageUrl: 'https://images.unsplash.com/photo-1603894584373-5ac82b2ae398?w=400&auto=format&fit=crop&q=80',
              isAvailable: true,
              createdAt: DateTime(2026, 1, 1),
            ),
            Product(
              id: 'p-test-102',
              vendorId: 'store-test-1',
              name: 'Peshawari Chapli Kabab (Per Piece)',
              description: 'Spiced minced beef patty',
              price: 180.0,
              discountPrice: 160.0,
              category: 'Kababs & BBQ',
              imageUrl: 'https://images.unsplash.com/photo-1599488615731-7e5c2823ff28?w=400&auto=format&fit=crop&q=80',
              isAvailable: true,
              createdAt: DateTime(2026, 1, 1),
            ),
            Product(
              id: 'p-test-103',
              vendorId: 'store-test-1',
              name: 'Kandahari Roghani Naan',
              description: 'Fresh tandoori sesame flatbread',
              price: 40.0,
              category: 'Tandoor',
              imageUrl: 'https://images.unsplash.com/photo-1626074353765-517a681e40be?w=400&auto=format&fit=crop&q=80',
              isAvailable: true,
              createdAt: DateTime(2026, 1, 1),
            ),
          ],
        ),
      );

    initialOrders
      ..clear()
      ..add(
        MarketplaceOrder(
          id: 'ORD-TEST-1042',
          orderNumber: 1042,
          customerId: 'CUST-01',
          vendorId: 'store-test-1',
          subtotal: 2150.0,
          deliveryFee: 0.0,
          platformFee: 30.0,
          totalAmount: 2180.0,
          status: OrderStatus.outForDelivery,
          deliveryAddress: 'Main Bazaar Road, Near GPO, Batkhela',
          customerNotes: 'Test delivery order.',
          createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
          items: const [
            OrderItem(
              id: 'oi-test-1',
              orderId: 'ORD-TEST-1042',
              productName: 'Shinwari Mutton Karahi (Full KG)',
              unitPrice: 2150.0,
              quantity: 1,
              totalPrice: 2150.0,
            ),
          ],
        ),
      );
  }

  /// Safely finds the parent store for a product without throwing on empty lists.
  static DemoStore? findStoreForProduct(Product product) {
    if (stores.isEmpty) return null;
    for (final s in stores) {
      if (s.id == product.vendorId) return s;
    }
    return stores.first;
  }

  // Helper getters
  static List<Product> get allFeaturedProducts {
    final list = <Product>[];
    for (final s in stores) {
      list.addAll(s.products);
    }
    return list;
  }

  /// Smart store filter supporting Featured, Grocery, Medicine, Fast Food, Cold Drinks, BBQ, etc.
  static List<DemoStore> storesForCategory(String categoryId) {
    if (categoryId == 'all') return stores;
    if (categoryId == 'fastfood') {
      return stores.where((s) =>
          s.categoryId == 'fastfood' ||
          s.categoryName.toLowerCase().contains('fast') ||
          s.badges.any((b) => b.toLowerCase().contains('fast')) ||
          s.description.toLowerCase().contains('burger') ||
          s.description.toLowerCase().contains('pizza') ||
          s.categoryId == 'restaurants').toList();
    }
    if (categoryId == 'colddrinks') {
      return stores.where((s) =>
          s.categoryId == 'colddrinks' ||
          s.categoryId == 'bakery' ||
          s.categoryId == 'grocery' ||
          s.products.any((p) =>
              (p.category ?? '').toLowerCase().contains('drink') ||
              p.name.toLowerCase().contains('shake') ||
              p.name.toLowerCase().contains('pepsi') ||
              p.name.toLowerCase().contains('milk'))).toList();
    }
    return stores.where((s) {
      final catLower = s.categoryName.toLowerCase();
      return s.categoryId == categoryId || catLower.contains(categoryId.toLowerCase());
    }).toList();
  }

  /// Smart product filter for Popular Picks & Category Carousels
  static List<Product> productsForCategory(String categoryId) {
    final all = allFeaturedProducts;
    if (all.isEmpty || categoryId == 'all') {
      return all;
    }
    if (categoryId == 'fastfood') {
      final matches = all.where((p) {
        final text = '${p.name} ${p.category ?? ''} ${p.description ?? ''}'.toLowerCase();
        return text.contains('burger') ||
            text.contains('pizza') ||
            text.contains('fries') ||
            text.contains('shawarma') ||
            text.contains('kabab') ||
            text.contains('tikka');
      }).toList();
      return matches.isNotEmpty ? matches : all;
    }
    if (categoryId == 'colddrinks') {
      final matches = all.where((p) {
        final text = '${p.name} ${p.category ?? ''} ${p.description ?? ''}'.toLowerCase();
        return text.contains('drink') ||
            text.contains('shake') ||
            text.contains('pepsi') ||
            text.contains('sting') ||
            text.contains('milk') ||
            text.contains('tea') ||
            text.contains('raita');
      }).toList();
      return matches.isNotEmpty ? matches : all;
    }
    final catStores = storesForCategory(categoryId).map((s) => s.id).toSet();
    final filtered = all.where((p) => catStores.contains(p.vendorId)).toList();
    return filtered.isNotEmpty ? filtered : all;
  }

  static void addPlacedOrder(MarketplaceOrder order) {
    initialOrders.insert(0, order);
  }
}
