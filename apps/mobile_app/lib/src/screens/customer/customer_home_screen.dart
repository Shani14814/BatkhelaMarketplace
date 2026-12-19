import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/customer_demo_data.dart';
import '../../services/live_sync_controller.dart';
import '../../widgets/route_navigation_preview.dart';
import '../../widgets/notification_inbox_sheet.dart';
import '../../widgets/language_selector_sheet.dart';
import 'store_detail_screen.dart';
import 'product_detail_sheet.dart';
import 'cart_sheet.dart';

/// Customer Marketplace Main Screen featuring Arby's-inspired Warm Modern UI,
/// Auto-Scrolling Hero Carousel, Animated Category Cards, Popular Picks Carousel,
/// Professional Vendor Cards, and Real-Time Rider/Vendor Self-Delivery GPS Tracking.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  static const Color _kBrandRed = Color(0xFFC8102E);
  static const Color _kBrandDarkRed = Color(0xFF8B0018);
  static const Color _kWarmCreamBg = Color(0xFFFAF6F0);

  int _currentNavIndex = 0;
  String _selectedCategory = 'all';
  String _currentAddress = CustomerDemoData.activeDeliveryAddress;
  String _searchQuery = '';
  bool _isResolvingLocation = false;

  late final PageController _bannerPageController;
  int _currentBannerPage = 0;
  Timer? _bannerAutoScrollTimer;

  @override
  void initState() {
    super.initState();
    _bannerPageController = PageController(viewportFraction: 0.94);
    LiveSyncController.instance.addListener(_onLiveSyncChanged);
    LocaleController.instance.addListener(_onLiveSyncChanged);
    _initCustomerGpsAndSync();
    final currentUserId = AuthService.instance.currentProfile?.id ?? 'usr_customer_1';
    MarketplaceDataService.instance.notificationController.initSession(
      userId: currentUserId,
      role: 'customer',
    );
    _startBannerAutoScroll();
  }

  Future<void> _initCustomerGpsAndSync() async {
    if (HostingerApiClient.instance.isTestEnvironment) {
      LiveSyncController.instance.startLiveSync();
      return;
    }

    final saved = await HostingerApiClient.instance.loadSavedCustomerLocation();
    if (saved != null) {
      CustomerDemoData.activeCustomerLat = saved.lat;
      CustomerDemoData.activeCustomerLng = saved.lng;
      CustomerDemoData.activeDeliveryAddress = saved.address;
      CustomerDemoData.hasResolvedCustomerLocation = true;
      if (mounted) {
        setState(() => _currentAddress = saved.address);
      }
      LiveSyncController.instance.startLiveSync();
      unawaited(LiveSyncController.instance.syncNow());
      return;
    }

    // No cached location yet — auto-detect real-time GPS cleanly
    if (mounted) setState(() => _isResolvingLocation = true);
    try {
      final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
      if (gps != null) {
        final addr = await HostingerApiClient.instance.reverseGeocode(
          gps.latitude,
          gps.longitude,
        );
        await _applyCustomerLocation(
          lat: gps.latitude,
          lng: gps.longitude,
          address: addr,
          triggerSync: false,
        );
      }
    } catch (_) {}
    if (mounted) setState(() => _isResolvingLocation = false);
    LiveSyncController.instance.startLiveSync();
    unawaited(LiveSyncController.instance.syncNow());
  }

  Future<void> _applyCustomerLocation({
    required double lat,
    required double lng,
    required String address,
    bool triggerSync = true,
  }) async {
    final cleanAddr = address.trim().isNotEmpty
        ? address.trim()
        : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
    CustomerDemoData.activeCustomerLat = lat;
    CustomerDemoData.activeCustomerLng = lng;
    CustomerDemoData.activeDeliveryAddress = cleanAddr;
    CustomerDemoData.hasResolvedCustomerLocation = true;
    await HostingerApiClient.instance.saveCustomerLocation(
      lat: lat,
      lng: lng,
      address: cleanAddr,
    );
    if (mounted) {
      setState(() => _currentAddress = cleanAddr);
    }
    if (triggerSync) {
      await LiveSyncController.instance.syncNow();
    }
  }

  void _onLiveSyncChanged() {
    if (mounted) setState(() {});
  }

  void _startBannerAutoScroll() {
    // Skip periodic timer in widget tests so pumpAndSettle completes immediately
    if (HostingerApiClient.instance.isTestEnvironment) return;
    _bannerAutoScrollTimer?.cancel();
    _bannerAutoScrollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_bannerPageController.hasClients) return;
      final total = CustomerDemoData.promoBanners.length;
      if (total <= 1) return;
      final next = (_currentBannerPage + 1) % total;
      _bannerPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    LiveSyncController.instance.removeListener(_onLiveSyncChanged);
    LocaleController.instance.removeListener(_onLiveSyncChanged);
    _bannerAutoScrollTimer?.cancel();
    _bannerPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kWarmCreamBg,
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: LiveSyncController.instance,
          builder: (context, _) => _buildCurrentTab(),
        ),
      ),
      bottomNavigationBar: ValueListenableBuilder<List<CartItem>>(
        valueListenable: CartController.instance.itemsNotifier,
        builder: (context, items, _) {
          return _buildModernBottomBar(items);
        },
      ),
    );
  }

  Widget _buildModernBottomBar(List<CartItem> cartItems) {
    final cartCount = CartController.instance.totalItemCount;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(18),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(
                index: 0,
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: LocaleController.instance.tr('nav_home'),
              ),
              _buildBottomNavItem(
                index: 1,
                icon: Icons.grid_view_outlined,
                activeIcon: Icons.grid_view_rounded,
                label: LocaleController.instance.tr('nav_explore'),
              ),
              // Center Elevated Circular Cart Button + Search access
              GestureDetector(
                onTap: () => CartSheet.show(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [_kBrandRed, _kBrandDarkRed],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _kBrandRed.withAlpha(90),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.shopping_cart_outlined, color: Colors.white, size: 22),
                              Text(
                                LocaleController.instance.tr('nav_cart'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (cartCount > 0)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: _kBrandRed, width: 1.5),
                              ),
                              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                              alignment: Alignment.center,
                              child: Text(
                                '$cartCount',
                                style: const TextStyle(
                                  color: _kBrandRed,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              _buildBottomNavItem(
                index: 2,
                icon: Icons.search_outlined,
                activeIcon: Icons.search_rounded,
                label: LocaleController.instance.tr('nav_search'),
              ),
              _buildBottomNavItem(
                index: 3,
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long_rounded,
                label: LocaleController.instance.tr('nav_orders'),
              ),
              _buildBottomNavItem(
                index: 4,
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: LocaleController.instance.tr('nav_profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentNavIndex == index;
    return InkWell(
      onTap: () {
        setState(() {
          _currentNavIndex = index;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 12 : 8,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: isSelected ? _kBrandRed : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? Colors.white : const Color(0xFF475569),
              size: 21,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_currentNavIndex) {
      case 0:
        return _buildHomeView();
      case 1:
        return _buildExploreView();
      case 2:
        return _buildSearchView();
      case 3:
        return _buildOrdersView();
      case 4:
        return _buildProfileView();
      default:
        return _buildHomeView();
    }
  }

  // ==========================================
  // TAB 0: ARBY'S-STYLE CRAFTED HOME VIEW
  // ==========================================
  Widget _buildHomeView() {
    final filteredStores = CustomerDemoData.storesForCategory(_selectedCategory);
    final popularProducts = CustomerDemoData.productsForCategory(_selectedCategory);

    return RefreshIndicator(
      color: _kBrandRed,
      onRefresh: () async {
        await LiveSyncController.instance.syncNow();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          // 1. Top Brand Header (Brand Crest on Left + Circular Bell & Profile on Right)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Brand Logo & Tagline
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_kBrandRed, _kBrandDarkRed],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: _kBrandRed.withAlpha(60),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 10),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Parsalpanda',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: _kBrandRed,
                              letterSpacing: -0.6,
                              height: 1.05,
                            ),
                          ),
                          Text(
                            'Parsalpanda Express',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF334155),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),

                // Circular Notification & Profile Buttons
                Row(
                  children: [
                    StreamBuilder<int>(
                      stream: MarketplaceDataService.instance.notificationController.unreadCountStream,
                      initialData: MarketplaceDataService.instance.notificationController.currentUnreadCount,
                      builder: (context, snapshot) {
                        final unreadCount = snapshot.data ?? 0;
                        final userId = AuthService.instance.currentProfile?.id ?? 'usr_customer_1';
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _buildCircularHeaderIconButton(
                              icon: Icons.notifications_none_rounded,
                              onTap: () => NotificationInboxSheet.show(
                                context,
                                userId: userId,
                                role: 'customer',
                              ),
                            ),
                            if (unreadCount > 0)
                              Positioned(
                                right: 2,
                                top: 2,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: _kBrandRed,
                                    shape: BoxShape.circle,
                                  ),
                                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$unreadCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    _buildCircularHeaderIconButton(
                      icon: Icons.person_outline_rounded,
                      onTap: () {
                        setState(() {
                          _currentNavIndex = 4;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 2. "Deliver to" Location Pill + Search Icon Card (Exact Reference Style)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(12),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _kBrandRed.withAlpha(22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.location_on_rounded, color: _kBrandRed, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _showLocationPicker(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'DELIVERING TO',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: _kBrandRed,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _isResolvingLocation ? 'Detecting your GPS location...' : _currentAddress,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1E293B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: Color(0xFF1E293B),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _currentNavIndex = 2; // Jump to Search Tab
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _kWarmCreamBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.search_rounded, color: Color(0xFF1E293B), size: 22),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // 3. Auto-Scrolling Animated Hero Promo Banner Carousel
          SizedBox(
            height: 196,
            child: PageView.builder(
              controller: _bannerPageController,
              itemCount: CustomerDemoData.promoBanners.length,
              onPageChanged: (idx) {
                setState(() {
                  _currentBannerPage = idx;
                });
              },
              itemBuilder: (context, index) {
                final banner = CustomerDemoData.promoBanners[index];
                final isCurrent = index == _currentBannerPage;
                return AnimatedScale(
                  scale: isCurrent ? 1.0 : 0.95,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [banner.primaryColor, banner.accentColor],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: banner.primaryColor.withAlpha(75),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        // Subtle decorative glow circle on right
                        Positioned(
                          right: -30,
                          top: -20,
                          child: Container(
                            width: 190,
                            height: 190,
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(22),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        // Right Product Image
                        Positioned(
                          right: -8,
                          bottom: -6,
                          top: 10,
                          width: 168,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.network(
                              banner.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                banner.icon,
                                size: 90,
                                color: Colors.white.withAlpha(80),
                              ),
                            ),
                          ),
                        ),
                        // Left Headline, Subtitle & White Pill CTA Button
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 150, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                banner.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  height: 1.06,
                                  letterSpacing: -0.4,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                banner.subtitle,
                                style: TextStyle(
                                  color: Colors.white.withAlpha(235),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Spacer(),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = banner.targetCategoryId;
                                  });
                                },
                                borderRadius: BorderRadius.circular(30),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(30),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withAlpha(35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        banner.ctaLabel,
                                        style: TextStyle(
                                          color: banner.primaryColor,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: banner.primaryColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Pagination Dots at Bottom Center
                        Positioned(
                          bottom: 10,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              CustomerDemoData.promoBanners.length,
                              (dotIdx) {
                                final active = dotIdx == _currentBannerPage;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: active ? 16 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: active ? Colors.white : Colors.white.withAlpha(110),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // 4. Animated Horizontal Category Icon Tiles (Featured, Grocery, Medicine, Fast Food, Cold Drinks, etc.)
          SizedBox(
            height: 94,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: CustomerDemoData.categories.length,
              itemBuilder: (context, index) {
                final cat = CustomerDemoData.categories[index];
                final isSelected = cat.id == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCategory = cat.id;
                      });
                    },
                    child: AnimatedScale(
                      scale: isSelected ? 1.05 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 78,
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSelected ? _kBrandRed : Colors.transparent,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isSelected
                                  ? _kBrandRed.withAlpha(38)
                                  : Colors.black.withAlpha(10),
                              blurRadius: isSelected ? 12 : 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? _kBrandRed.withAlpha(22)
                                    : cat.accentColor.withAlpha(20),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                cat.emoji,
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                                color: isSelected ? _kBrandRed : const Color(0xFF334155),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 18),

          // 5. "Popular Picks" Horizontal Product Carousel (only when nearby products exist)
          if (popularProducts.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    LocaleController.instance.tr('home_popular_picks'),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF1E293B),
                      letterSpacing: -0.4,
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _currentNavIndex = 2; // Open Search / All Products
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        children: [
                          Text(
                            'View All',
                            style: TextStyle(
                              color: _kBrandRed,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 15, color: _kBrandRed),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 228,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: popularProducts.take(10).length,
                itemBuilder: (context, index) {
                  final product = popularProducts[index];
                  final store = CustomerDemoData.stores.firstWhere(
                    (s) => s.id == product.vendorId,
                    orElse: () => CustomerDemoData.stores.first,
                  );
                  final effectivePrice = product.discountPrice ?? product.price;

                  return Container(
                    width: 158,
                    margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(12),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => ProductDetailSheet.show(
                        context,
                        product: product,
                        vendorId: store.id,
                        vendorName: store.name,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Product Image
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                height: 104,
                                width: double.infinity,
                                child: Image.network(
                                  product.imageUrl ?? '',
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: _kWarmCreamBg,
                                    child: const Icon(Icons.fastfood_rounded, color: _kBrandRed, size: 36),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              product.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1E293B),
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              store.distanceKm != null
                                  ? '${store.name} • ${store.distanceKm!.toStringAsFixed(1)} km'
                                  : store.name,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Spacer(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Rs. ${effectivePrice.toStringAsFixed(0)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: _kBrandRed,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: () => _handleQuickAddProduct(product, store),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: const BoxDecoration(
                                      color: _kBrandRed,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 16),

          // 6. Batkhela Rewards & Perks Banner Card (Exact Reference Style)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _kBrandRed.withAlpha(35)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _kBrandRed.withAlpha(18),
                      shape: BoxShape.circle,
                      border: Border.all(color: _kBrandRed, width: 2),
                    ),
                    child: const Icon(Icons.workspace_premium_rounded, color: _kBrandRed, size: 26),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PARSALPANDA REWARDS',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: _kBrandRed,
                            letterSpacing: 0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Earn points with every order and get free delivery perks.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kBrandRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: _kBrandRed,
                          content: Text('Parsalpanda Rewards Activated! Free delivery unlocked on eligible stores.'),
                        ),
                      );
                    },
                    child: const Text(
                      'Join Now',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 7. Popular Stores / Vendors in Batkhela Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  LocaleController.instance.tr('home_popular_stores'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.3,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _currentNavIndex = 1; // Jump to Explore
                    });
                  },
                  child: Text(
                    LocaleController.instance.tr('home_see_all'),
                    style: const TextStyle(
                      color: _kBrandRed,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Professional Vendor Cards List
          if (filteredStores.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _kBrandRed.withAlpha(40)),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _kBrandRed.withAlpha(18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.location_off_rounded, color: _kBrandRed, size: 28),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No Parsalpanda stores delivering to this area yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'We only show stores within delivery range of "$_currentAddress". Try switching to another nearby area.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kBrandRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => _showLocationPicker(context),
                      icon: const Icon(Icons.edit_location_alt_rounded, size: 18),
                      label: const Text('Change Location', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredStores.map((store) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: VendorStoreCard(
                  name: store.name,
                  category: store.categoryName,
                  address: store.address,
                  imageUrl: store.imageUrl,
                  rating: store.rating,
                  reviewCount: store.reviewCount,
                  deliveryTime: store.deliveryTime,
                  deliveryFee: store.deliveryFee,
                  distanceBadge: store.distanceKm != null
                      ? '${store.distanceKm!.toStringAsFixed(1)} km'
                      : null,
                  badges: store.badges,
                  isClosed: !store.isOpen,
                  onTap: () => _navigateToStore(context, store),
                ),
              );
            }),

          const SizedBox(height: 8),

          // 8. Recommended Products Section (only when nearby products exist)
          if (popularProducts.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Recommended Near You on Parsalpanda',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1E293B),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 10),

            ...popularProducts.take(14).map((product) {
              final store = CustomerDemoData.stores.firstWhere(
                (s) => s.id == product.vendorId,
                orElse: () => CustomerDemoData.stores.first,
              );

              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ProductCatalogCard(
                  name: product.name,
                  description: product.description,
                  category: store.distanceKm != null
                      ? '${store.name} • ${store.distanceKm!.toStringAsFixed(1)} km'
                      : (product.category ?? store.name),
                  imageUrl: product.imageUrl,
                  price: product.price,
                  discountPrice: product.discountPrice,
                  isAvailable: product.isAvailable,
                  onTap: () => ProductDetailSheet.show(
                    context,
                    product: product,
                    vendorId: store.id,
                    vendorName: store.name,
                  ),
                  onAdd: () => _handleQuickAddProduct(product, store),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  void _handleQuickAddProduct(Product product, DemoStore store) {
    final added = CartController.instance.addItem(
      product,
      vendorId: store.id,
      vendorName: store.name,
    );
    if (!added) {
      ProductDetailSheet.show(
        context,
        product: product,
        vendorId: store.id,
        vendorName: store.name,
      );
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added ${product.name} to cart'),
          backgroundColor: _kBrandRed,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildCircularHeaderIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black.withAlpha(30),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: const Color(0xFF1E293B), size: 22),
        ),
      ),
    );
  }

  // ==========================================
  // TAB 1: EXPLORE / CATEGORIES VIEW
  // ==========================================
  Widget _buildExploreView() {
    final filteredStores = CustomerDemoData.storesForCategory(_selectedCategory);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.md),
          alignment: Alignment.centerLeft,
          child: Text(
            'Explore Nearby Parsalpanda Stores',
            style: AppTypography.headline(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: CustomerDemoData.categories.length,
              itemBuilder: (context, index) {
                final cat = CustomerDemoData.categories[index];
                final isSelected = cat.id == _selectedCategory;
                return MarketplaceCategoryChip(
                  label: '${cat.emoji} ${cat.name}',
                  icon: cat.icon,
                  isSelected: isSelected,
                  onTap: () {
                    setState(() {
                      _selectedCategory = cat.id;
                    });
                  },
                );
              },
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filteredStores.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.location_off_rounded, size: 48, color: _kBrandRed),
                        const SizedBox(height: 10),
                        const Text(
                          'No Parsalpanda stores delivering to this area yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _kBrandRed,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _showLocationPicker(context),
                          icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                          label: const Text('Change Location'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: filteredStores.length,
                  itemBuilder: (context, index) {
                    final store = filteredStores[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: VendorStoreCard(
                        name: store.name,
                        category: store.categoryName,
                        address: store.address,
                        imageUrl: store.imageUrl,
                        rating: store.rating,
                        reviewCount: store.reviewCount,
                        deliveryTime: store.deliveryTime,
                        deliveryFee: store.deliveryFee,
                        distanceBadge: store.distanceKm != null
                            ? '${store.distanceKm!.toStringAsFixed(1)} km'
                            : null,
                        badges: store.badges,
                        isClosed: !store.isOpen,
                        onTap: () => _navigateToStore(context, store),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 2: SEARCH VIEW
  // ==========================================
  Widget _buildSearchView() {
    final query = _searchQuery.trim().toLowerCase();
    final matchingStores = query.isEmpty
        ? <DemoStore>[]
        : CustomerDemoData.stores
            .where((s) =>
                s.name.toLowerCase().contains(query) ||
                s.categoryName.toLowerCase().contains(query) ||
                s.description.toLowerCase().contains(query))
            .toList();

    final matchingProducts = query.isEmpty
        ? <Product>[]
        : CustomerDemoData.allFeaturedProducts
            .where((p) =>
                p.name.toLowerCase().contains(query) ||
                (p.description?.toLowerCase().contains(query) ?? false))
            .toList();

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TextField(
            autofocus: false,
            onChanged: (val) {
              setState(() {
                _searchQuery = val;
              });
            },
            decoration: InputDecoration(
              hintText: 'Search stores, medicines, grocery, burgers...',
              prefixIcon: const Icon(Icons.search, color: _kBrandRed),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: _kWarmCreamBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
              border: const OutlineInputBorder(
                borderRadius: AppRadius.roundedFull,
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: query.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_rounded, size: 64, color: AppColors.textTertiary.withAlpha(120)),
                      const SizedBox(height: AppSpacing.sm),
                      const Text(
                        'Search anything on Parsalpanda',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Karahi, Zinger Burger, Panadol, Cold Drinks, Grocery & more',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    if (matchingStores.isNotEmpty) ...[
                      Text(
                        'Stores (${matchingStores.length})',
                        style: AppTypography.headline(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ...matchingStores.map((store) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: VendorStoreCard(
                            name: store.name,
                            category: store.categoryName,
                            address: store.address,
                            imageUrl: store.imageUrl,
                            rating: store.rating,
                            reviewCount: store.reviewCount,
                            deliveryTime: store.deliveryTime,
                            deliveryFee: store.deliveryFee,
                            distanceBadge: store.distanceKm != null
                                ? '${store.distanceKm!.toStringAsFixed(1)} km'
                                : null,
                            badges: store.badges,
                            isClosed: !store.isOpen,
                            onTap: () => _navigateToStore(context, store),
                          ),
                        );
                      }),
                    ],
                    if (matchingProducts.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Products (${matchingProducts.length})',
                        style: AppTypography.headline(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ...matchingProducts.map((p) {
                        final store = CustomerDemoData.stores.firstWhere(
                          (s) => s.id == p.vendorId,
                          orElse: () => CustomerDemoData.stores.first,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: ProductCatalogCard(
                            name: p.name,
                            description: p.description,
                            category: p.category,
                            imageUrl: p.imageUrl,
                            price: p.price,
                            discountPrice: p.discountPrice,
                            isAvailable: p.isAvailable,
                            onTap: () => ProductDetailSheet.show(
                              context,
                              product: p,
                              vendorId: store.id,
                              vendorName: store.name,
                            ),
                            onAdd: () => _handleQuickAddProduct(p, store),
                          ),
                        );
                      }),
                    ],
                    if (matchingStores.isEmpty && matchingProducts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: _kBrandRed.withAlpha(20),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.search_off_rounded, size: 32, color: _kBrandRed),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'No matches for "$_searchQuery"',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 3: ORDERS VIEW (WITH SELF-DELIVERY & RIDER TRACKING)
  // ==========================================
  Widget _buildOrdersView() {
    final currentProfile = AuthService.instance.currentProfile;
    final currentUserId = currentProfile?.id ?? '';
    final bool allowDemoSampleOrders = AuthService.instance.isDemoMode &&
        !kReleaseMode &&
        (currentProfile == null
            ? HostingerApiClient.instance.isTestEnvironment
            : currentProfile.id == 'demo-role-customer');

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.md),
          alignment: Alignment.centerLeft,
          child: Text(
            'Your Orders',
            style: AppTypography.headline(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: StreamBuilder<List<MarketplaceOrder>>(
            stream: MarketplaceDataService.instance.customerRepo.streamCustomerOrders(currentUserId),
            builder: (context, snapshot) {
              final rawOrders = (snapshot.hasData && snapshot.data!.isNotEmpty)
                  ? snapshot.data!
                  : CustomerDemoData.demoOrders;
              final orders = rawOrders.where((order) {
                if (currentUserId.isNotEmpty && order.customerId == currentUserId) {
                  return true;
                }
                if (allowDemoSampleOrders && order.customerId == 'CUST-01') {
                  return true;
                }
                return false;
              }).toList();

              if (orders.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: AppSpacing.md),
                      const Text(
                        'No Orders Yet',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  final order = orders[index];
                  final isVendorSelf = order.deliveryAssignmentType == 'vendor_self';
                  final courierName = order.assignedRiderName ??
                      (isVendorSelf ? 'Vendor Self-Delivery' : 'Kamran Khan (Batkhela Rider)');

                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppElevation.softSubtle,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Order #${order.orderNumber ?? order.id}',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                            ),
                            MarketplaceStatusBadge.fromOrderStatus(order.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Delivering to: ${order.deliveryAddress}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        if (order.assignedRiderName != null || order.status == OrderStatus.outForDelivery) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isVendorSelf
                                  ? const Color(0xFFFEF3C7)
                                  : AppColors.primary.withAlpha(15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isVendorSelf ? Icons.storefront_rounded : Icons.two_wheeler_rounded,
                                  size: 16,
                                  color: isVendorSelf ? const Color(0xFFB45309) : AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isVendorSelf
                                        ? 'Vendor Self-Delivery: $courierName'
                                        : 'Delivery Partner: $courierName',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isVendorSelf ? const Color(0xFFB45309) : AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Divider(height: 20),
                        ...order.items.map((item) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${item.quantity}x ${item.productName}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                Text(
                                  'PKR ${item.totalPrice.toStringAsFixed(0)}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                              ],
                            ),
                          );
                        }),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Amount:', style: TextStyle(fontWeight: FontWeight.bold)),
                            Text(
                              'PKR ${order.totalAmount.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: _kBrandRed,
                              ),
                            ),
                          ],
                        ),
                        if (order.status == OrderStatus.outForDelivery ||
                            order.status == OrderStatus.readyForPickup ||
                            order.status == OrderStatus.preparing ||
                            order.status == OrderStatus.accepted ||
                            order.status == OrderStatus.placed) ...[
                          const SizedBox(height: AppSpacing.sm),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kBrandRed,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () => _showLiveTrackingSheet(context, order),
                              icon: const Icon(Icons.location_on_outlined, size: 16),
                              label: const Text('Track Live Rider & Route', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 4: PROFILE VIEW
  // ==========================================
  Widget _buildProfileView() {
    final profile = AuthService.instance.currentProfile;
    final displayName = profile?.fullName ?? 'Parsalpanda Customer';
    final displayPhone = profile?.phone.isNotEmpty == true ? profile!.phone : '+92 345 0000000';

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(AppSpacing.md),
          alignment: Alignment.centerLeft,
          child: Text(
            'Customer Account',
            style: AppTypography.headline(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppElevation.softSubtle,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: _kBrandRed.withAlpha(20),
                      child: const Icon(Icons.person, size: 32, color: _kBrandRed),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayPhone,
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppElevation.softSubtle,
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.location_on_outlined, color: _kBrandRed),
                        title: const Text('Saved Addresses'),
                        subtitle: Text(_currentAddress, style: const TextStyle(fontSize: 12)),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _showLocationPicker(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.language_outlined, color: AppColors.indigo),
                        title: Text(LocaleController.instance.tr('lang_title')),
                        subtitle: Text(
                          LocaleController.instance.isUrdu
                              ? LocaleController.instance.tr('lang_current_ur')
                              : LocaleController.instance.tr('lang_current_en'),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              LocaleController.instance.currentLanguageLabel,
                              style: const TextStyle(
                                color: AppColors.indigo,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward_ios, size: 14),
                          ],
                        ),
                        onTap: () => showAppLanguageSelector(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.headset_mic_outlined, color: AppColors.coral),
                        title: const Text('Parsalpanda Support & Helpline'),
                        subtitle: const Text('Local dispatch assistance: +92 346 2417935'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () {},
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.red),
                        title: const Text('Sign Out', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                        onTap: () async {
                          await AuthService.instance.signOut();
                          if (!mounted) return;
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _navigateToStore(BuildContext context, DemoStore store) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StoreDetailScreen(store: store),
      ),
    );
  }

  void _showLocationPicker(BuildContext context) {
    final presetLocations = <({String label, double lat, double lng})>[
      (label: 'Main Bazaar, Near Clock Tower, Batkhela', lat: 34.6186, lng: 71.9723),
      (label: 'College Road, Batkhela', lat: 34.6158, lng: 71.9698),
      (label: 'Civil Hospital Road, Batkhela', lat: 34.6215, lng: 71.9756),
      (label: 'Thana Bazaar, Malakand', lat: 34.6345, lng: 72.0706),
      (label: 'Zafar Park Road, Batkhela', lat: 34.6230, lng: 71.9710),
    ];
    final searchCtrl = TextEditingController();
    Timer? debounce;
    bool isDetecting = false;
    bool isSearching = false;
    List<LocationSearchResult> searchResults = const [];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.lg,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Select Delivery Location',
                        style: AppTypography.headline(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Parsalpanda shows stores & products delivering within range of your chosen pin.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _kBrandRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: isDetecting
                              ? null
                              : () async {
                                  setSheetState(() => isDetecting = true);
                                  final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
                                  if (gps != null) {
                                    final addr = await HostingerApiClient.instance.reverseGeocode(
                                      gps.latitude,
                                      gps.longitude,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await _applyCustomerLocation(
                                      lat: gps.latitude,
                                      lng: gps.longitude,
                                      address: addr,
                                    );
                                  } else {
                                    if (ctx.mounted) {
                                      setSheetState(() => isDetecting = false);
                                    }
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Could not access GPS. Search your area below.'),
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: isDetecting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.my_location_rounded, size: 18),
                          label: Text(
                            isDetecting ? 'Detecting GPS...' : 'Use Current GPS Location',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchCtrl,
                        onChanged: (q) {
                          debounce?.cancel();
                          final trimmed = q.trim();
                          if (trimmed.length < 2) {
                            setSheetState(() {
                              searchResults = const [];
                              isSearching = false;
                            });
                            return;
                          }
                          setSheetState(() => isSearching = true);
                          debounce = Timer(const Duration(milliseconds: 450), () async {
                            final hits = await HostingerApiClient.instance.searchLocations(trimmed);
                            if (!ctx.mounted) return;
                            setSheetState(() {
                              searchResults = hits;
                              isSearching = false;
                            });
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Search area or city (e.g. Batkhela, Malakand, Mardan)...',
                          prefixIcon: const Icon(Icons.search_rounded, color: _kBrandRed),
                          suffixIcon: isSearching
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                )
                              : (searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        searchCtrl.clear();
                                        setSheetState(() => searchResults = const []);
                                      },
                                    )
                                  : null),
                          filled: true,
                          fillColor: _kWarmCreamBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          isDense: true,
                        ),
                      ),
                      if (searchResults.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'SEARCH RESULTS',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        ...searchResults.map((hit) {
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.place_rounded, color: _kBrandRed, size: 20),
                            title: Text(
                              hit.shortName,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              hit.displayName,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () async {
                              debounce?.cancel();
                              Navigator.pop(ctx);
                              await _applyCustomerLocation(
                                lat: hit.lat,
                                lng: hit.lng,
                                address: hit.shortName,
                              );
                            },
                          );
                        }),
                        const Divider(),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'POPULAR AREAS',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      ...presetLocations.map((loc) {
                        final isCurrent = loc.label == _currentAddress;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.location_on,
                            color: isCurrent ? _kBrandRed : AppColors.textTertiary,
                          ),
                          title: Text(
                            loc.label,
                            style: TextStyle(
                              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                              color: isCurrent ? _kBrandRed : AppColors.textPrimary,
                            ),
                          ),
                          trailing: isCurrent ? const Icon(Icons.check, color: _kBrandRed) : null,
                          onTap: () async {
                            debounce?.cancel();
                            Navigator.pop(ctx);
                            await _applyCustomerLocation(
                              lat: loc.lat,
                              lng: loc.lng,
                              address: loc.label,
                            );
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      debounce?.cancel();
      searchCtrl.dispose();
    });
  }

  void _showLiveTrackingSheet(BuildContext context, MarketplaceOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _LiveOrderTrackingSheet(initialOrder: order),
    );
  }
}

class _LiveOrderTrackingSheet extends StatefulWidget {
  final MarketplaceOrder initialOrder;

  const _LiveOrderTrackingSheet({required this.initialOrder});

  @override
  State<_LiveOrderTrackingSheet> createState() => _LiveOrderTrackingSheetState();
}

class _LiveOrderTrackingSheetState extends State<_LiveOrderTrackingSheet> {
  static const Color _kBrandRed = Color(0xFFC8102E);
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    if (!HostingerApiClient.instance.isTestEnvironment) {
      unawaited(LiveSyncController.instance.syncNow());
      _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted) return;
        unawaited(LiveSyncController.instance.syncNow());
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pollTimer = null;
    super.dispose();
  }

  String _sanitizeWhatsAppPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0') && digits.length >= 10) {
      return '92${digits.substring(1)}';
    }
    return digits;
  }

  Future<void> _callRider(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dial $phone on your phone')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dial $phone on your phone')),
        );
      }
    }
  }

  Future<void> _whatsAppRider(String phone, MarketplaceOrder order) async {
    final waNum = _sanitizeWhatsAppPhone(phone);
    final msg = Uri.encodeComponent(
      'Assalam-o-Alaikum, regarding Parsalpanda Order #${order.orderNumber ?? order.id}.',
    );
    final uri = Uri.parse('https://wa.me/$waNum?text=$msg');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open WhatsApp for $phone')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open WhatsApp for $phone')),
        );
      }
    }
  }

  String _formatFreshness(DateTime? updatedAt) {
    if (updatedAt == null) return 'LIVE GPS';
    final diff = DateTime.now().difference(updatedAt.toLocal());
    if (diff.inSeconds < 5) return 'LIVE • Just now';
    if (diff.inSeconds < 60) return 'LIVE • ${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return 'LIVE • ${diff.inMinutes}m ago';
    return 'LIVE • ${diff.inHours}h ago';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: LiveSyncController.instance,
      builder: (context, _) {
        final liveOrder = CustomerDemoData.demoOrders.firstWhere(
          (o) => o.id == widget.initialOrder.id,
          orElse: () => widget.initialOrder,
        );
        DemoStore? storeObj;
        for (final s in CustomerDemoData.stores) {
          if (s.id == liveOrder.vendorId) {
            storeObj = s;
            break;
          }
        }
        storeObj ??= CustomerDemoData.stores.isNotEmpty ? CustomerDemoData.stores.first : null;

        final storeName = (liveOrder.storeName != null && liveOrder.storeName!.isNotEmpty)
            ? liveOrder.storeName!
            : (storeObj?.name ?? 'Parsalpanda Store');
        final storeAddr = (liveOrder.storeAddress != null && liveOrder.storeAddress!.isNotEmpty)
            ? liveOrder.storeAddress!
            : (storeObj?.address ?? 'Main Bazaar');
        final storeLat = liveOrder.storeLat ?? storeObj?.lat ?? 34.6175;
        final storeLng = liveOrder.storeLng ?? storeObj?.lng ?? 71.9712;

        final rLat = liveOrder.riderLat;
        final rLng = liveOrder.riderLng;
        final hasLiveRiderGps = rLat != null && rLng != null;
        final isOut = liveOrder.status == OrderStatus.outForDelivery;
        final isVendorSelf = liveOrder.deliveryAssignmentType == 'vendor_self';
        final courierName = liveOrder.assignedRiderName ??
            (isVendorSelf
                ? '$storeName (Vendor Self-Delivery)'
                : 'Awaiting Rider Assignment');
        final riderPhone = (liveOrder.riderPhone != null && liveOrder.riderPhone!.trim().isNotEmpty)
            ? liveOrder.riderPhone!.trim()
            : (isVendorSelf ? storeObj?.phone : null);
        final hasPhone = riderPhone != null && riderPhone.isNotEmpty;

        return Container(
          height: MediaQuery.of(context).size.height * 0.84,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Live Order & Delivery GPS Tracking',
                            style: AppTypography.headline(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Order #${liveOrder.orderNumber ?? liveOrder.id} • ${liveOrder.status.displayName}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    RouteNavigationPreview(
                      originTitle: storeName,
                      originAddress: storeAddr,
                      destinationTitle: 'Your Delivery Pin',
                      destinationAddress: liveOrder.deliveryAddress,
                      distanceKm: liveOrder.distanceKm ?? 2.3,
                      estimatedMinutes: 10,
                      originLat: storeLat,
                      originLng: storeLng,
                      destinationLat: liveOrder.deliveryLat ?? 34.6212,
                      destinationLng: liveOrder.deliveryLng ?? 71.9765,
                      riderLat: rLat,
                      riderLng: rLng,
                      isGpsActive: hasLiveRiderGps,
                      isOutForDelivery: isOut,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Rider Info + Live Freshness + Call / WhatsApp Contact Actions Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: _kBrandRed.withAlpha(12),
                        borderRadius: AppRadius.roundedLg,
                        border: Border.all(color: _kBrandRed.withAlpha(45)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: _kBrandRed.withAlpha(22),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isVendorSelf ? Icons.storefront_rounded : Icons.two_wheeler_rounded,
                                  color: _kBrandRed,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isOut
                                          ? 'Out for Delivery • $courierName'
                                          : 'Assigned Partner • $courierName',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (hasPhone) ...[
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          const Icon(Icons.phone_rounded, size: 13, color: AppColors.primary),
                                          const SizedBox(width: 4),
                                          Text(
                                            riderPhone,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      hasLiveRiderGps
                                          ? (liveOrder.riderLocationName != null &&
                                                  liveOrder.riderLocationName!.isNotEmpty
                                              ? '${liveOrder.riderLocationName} (${rLat.toStringAsFixed(5)}, ${rLng.toStringAsFixed(5)})'
                                              : 'Live GPS: ${rLat.toStringAsFixed(5)}° N, ${rLng.toStringAsFixed(5)}° E')
                                          : "Waiting for rider's live GPS signal...",
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: hasLiveRiderGps
                                            ? AppColors.textSecondary
                                            : const Color(0xFFB45309),
                                        fontWeight: hasLiveRiderGps ? FontWeight.w500 : FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: hasLiveRiderGps
                                      ? AppColors.success.withAlpha(28)
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: hasLiveRiderGps
                                        ? AppColors.success.withAlpha(90)
                                        : const Color(0xFFF59E0B),
                                  ),
                                ),
                                child: Text(
                                  hasLiveRiderGps
                                      ? _formatFreshness(liveOrder.riderUpdatedAt)
                                      : 'GPS PENDING',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: hasLiveRiderGps
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (hasPhone) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: () => _callRider(riderPhone),
                                    icon: const Icon(Icons.call_rounded, size: 16),
                                    label: const Text(
                                      'Call Rider',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF16A34A),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: () => _whatsAppRider(riderPhone, liveOrder),
                                    icon: const Icon(Icons.chat_rounded, size: 16),
                                    label: const Text(
                                      'WhatsApp',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
