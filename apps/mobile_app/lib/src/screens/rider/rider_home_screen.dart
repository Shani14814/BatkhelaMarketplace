import 'dart:async';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import '../../data/rider_demo_data.dart';
import '../../widgets/notification_inbox_sheet.dart';
import 'rider_deliveries_view.dart';
import 'rider_delivery_detail_screen.dart';
import 'rider_earnings_view.dart';
import 'rider_profile_view.dart';

class RiderHomeScreen extends StatefulWidget {
  const RiderHomeScreen({super.key});

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen> {
  int _currentIndex = 0;
  StreamSubscription<LocationCoordinates>? _locationSub;
  Timer? _gpsBroadcastTimer;
  LocationCoordinates? _liveCoords;
  DateTime? _lastGpsBroadcastAt;
  bool _isBroadcastingGps = false;

  @override
  void initState() {
    super.initState();
    final riderProfile = AuthService.instance.currentProfile;
    if (riderProfile != null &&
        riderProfile.role == UserRole.rider &&
        !riderProfile.id.startsWith('demo-role-') &&
        !HostingerApiClient.instance.isTestEnvironment) {
      RiderDemoController.instance.syncFromUserProfile(riderProfile, notify: false);
    }
    MarketplaceDataService.instance.notificationController.initSession(
      userId: riderProfile?.id ?? 'usr_rider_1',
      role: 'rider',
    );
    _initRiderTracking();
  }

  void _initRiderTracking() {
    final riderProfile = AuthService.instance.currentProfile;
    final isRealRider = riderProfile != null && !riderProfile.id.startsWith('demo-role-');
    if (isRealRider &&
        !HostingerApiClient.instance.isTestEnvironment &&
        MarketplaceDataService.instance.locationService is DemoLocationService) {
      MarketplaceDataService.instance.initialize(isDemoMode: false);
    }

    final tracker = MarketplaceDataService.instance.riderLocationTracker;
    final ctrl = RiderDemoController.instance;
    final trackingRiderId = riderProfile?.id ?? 'RIDER-DEMO-001';

    if (ctrl.isOnline || ctrl.activeDelivery != null) {
      tracker.startTracking(trackingRiderId);
      _startPeriodicGpsBroadcast();
    }

    _locationSub = tracker.coordinatesStream.listen((coords) {
      if (mounted) {
        setState(() {
          _liveCoords = coords;
        });
        if (!HostingerApiClient.instance.isTestEnvironment &&
            (ctrl.isOnline || ctrl.activeDelivery != null)) {
          unawaited(
            ctrl.updateRiderGpsAndBroadcast(
              lat: coords.latitude,
              lng: coords.longitude,
            ),
          );
        }
      }
    });
  }

  void _startPeriodicGpsBroadcast() {
    if (HostingerApiClient.instance.isTestEnvironment) return;
    _gpsBroadcastTimer?.cancel();
    unawaited(_pushRealDeviceGpsOnce());
    _gpsBroadcastTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final ctrl = RiderDemoController.instance;
      if (!mounted || !ctrl.isOnline) {
        _stopPeriodicGpsBroadcast();
        return;
      }
      unawaited(_pushRealDeviceGpsOnce());
    });
  }

  void _stopPeriodicGpsBroadcast() {
    _gpsBroadcastTimer?.cancel();
    _gpsBroadcastTimer = null;
    if (mounted) {
      setState(() => _isBroadcastingGps = false);
    }
  }

  Future<void> _pushRealDeviceGpsOnce() async {
    if (HostingerApiClient.instance.isTestEnvironment) return;
    final ctrl = RiderDemoController.instance;
    if (!ctrl.isOnline) return;
    try {
      final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
      if (gps == null || !mounted) return;
      setState(() {
        _liveCoords = gps;
        _isBroadcastingGps = true;
        _lastGpsBroadcastAt = DateTime.now();
      });
      await ctrl.updateRiderGpsAndBroadcast(
        lat: gps.latitude,
        lng: gps.longitude,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _gpsBroadcastTimer?.cancel();
    _gpsBroadcastTimer = null;
    _locationSub?.cancel();
    MarketplaceDataService.instance.riderLocationTracker.stopTracking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        RiderDemoController.instance,
        LocaleController.instance,
      ]),
      builder: (context, _) {
        final ctrl = RiderDemoController.instance;
        final l10n = LocaleController.instance;

        return Scaffold(
          backgroundColor: const Color(0xFFFAF6F0),
          body: IndexedStack(
            index: _currentIndex,
            children: [
              _buildHomeRadarTab(context, ctrl),
              const RiderDeliveriesView(),
              const RiderEarningsView(),
              const RiderProfileView(),
            ],
          ),
          bottomNavigationBar: MarketplaceBottomNav(
            currentIndex: _currentIndex,
            onDestinationSelected: (index) => setState(() => _currentIndex = index),
            destinations: [
              MarketplaceNavDestination(
                icon: Icons.radar_outlined,
                activeIcon: Icons.radar,
                label: l10n.tr('nav_radar'),
              ),
              MarketplaceNavDestination(
                icon: Icons.two_wheeler_outlined,
                activeIcon: Icons.two_wheeler,
                label: l10n.tr('nav_deliveries'),
                badgeCount: ctrl.offeredAssignments.isNotEmpty ? ctrl.offeredAssignments.length : null,
              ),
              MarketplaceNavDestination(
                icon: Icons.payments_outlined,
                activeIcon: Icons.payments,
                label: l10n.tr('nav_earnings'),
              ),
              MarketplaceNavDestination(
                icon: Icons.person_outline,
                activeIcon: Icons.person,
                label: l10n.tr('nav_profile'),
              ),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------
  // TAB 0: RIDER RADAR / HOME
  // ----------------------------------------------------
  Widget _buildHomeRadarTab(BuildContext context, RiderDemoController ctrl) {
    final activeDelivery = ctrl.activeDelivery;
    final offeredCount = ctrl.offeredAssignments.length;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F0),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 70,
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFC8102E), Color(0xFF8B0018)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.two_wheeler, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Rider Delivery Radar',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: ctrl.isOnline ? AppColors.success : AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          ctrl.isOnline ? 'ONLINE • Radar Active' : 'OFFLINE • Paused',
                          style: TextStyle(
                            fontSize: 11,
                            color: ctrl.isOnline ? AppColors.primary : AppColors.error,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          StreamBuilder<int>(
            stream: MarketplaceDataService.instance.notificationController.unreadCountStream,
            initialData: MarketplaceDataService.instance.notificationController.currentUnreadCount,
            builder: (context, snapshot) {
              final unread = snapshot.data ?? 0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
                    tooltip: 'Notifications',
                    onPressed: () {
                      NotificationInboxSheet.show(
                        context,
                        userId: 'usr_rider_1',
                        role: 'rider',
                      );
                    },
                  ),
                  if (unread > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.coral,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          unread > 9 ? '9+' : '$unread',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Switch(
              value: ctrl.isOnline,
              activeThumbColor: AppColors.primary,
              activeTrackColor: AppColors.softCyan,
              onChanged: (val) {
                ctrl.toggleOnlineStatus(val);
                final tracker = MarketplaceDataService.instance.riderLocationTracker;
                final trackingRiderId = AuthService.instance.currentProfile?.id ?? 'RIDER-DEMO-001';
                if (val) {
                  tracker.startTracking(trackingRiderId);
                  _startPeriodicGpsBroadcast();
                } else {
                  tracker.stopTracking();
                  _stopPeriodicGpsBroadcast();
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.primaryDark,
                    content: Text(val ? 'Rider radar is ONLINE and broadcasting GPS' : 'Rider radar is OFFLINE'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Live GPS Telemetry Status Banner
          _buildGpsTelemetryBanner(context, ctrl),
          const SizedBox(height: 16),

          // Operational KPI Metrics (2 Cards)
          Row(
            children: [
              Expanded(
                child: KpiCard(
                  title: "Today's Earnings",
                  value: 'PKR ${ctrl.todayEarnings.toStringAsFixed(0)}',
                  trend: '+24% vs yesterday',
                  isPositive: true,
                  icon: Icons.payments_outlined,
                  iconColor: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KpiCard(
                  title: 'Today Completed',
                  value: '${ctrl.todayCompletedCount} Trips',
                  trend: '${ctrl.profile.rating} ★ Partner Rating',
                  isPositive: true,
                  icon: Icons.check_circle_outline,
                  iconColor: AppColors.indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // New Offers Alert Banner
          if (offeredCount > 0) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.coral.withAlpha(15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.coral.withAlpha(60)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.coral.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.notification_important, color: AppColors.coral, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$offeredCount New Delivery Assignment Offered',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.coral, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Review and accept to start pickup immediately.',
                        style: TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => setState(() => _currentIndex = 1),
                  child: const Text('View Offer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Active Delivery Hero Card
        const Text(
          'Current Assigned Delivery',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 8),
        if (activeDelivery != null)
          _buildActiveDeliveryHeroCard(context, activeDelivery)
        else
          _buildNoActiveDeliveryCard(context),

        const SizedBox(height: 20),

        // Quick Operational Actions Grid
        const Text(
          'Quick Operations',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: VendorQuickActionButton(
                label: LocaleController.instance.tr('rider_deliveries_hub'),
                icon: Icons.two_wheeler,
                badgeCount: offeredCount > 0 ? offeredCount : null,
                onTap: () => setState(() => _currentIndex = 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: VendorQuickActionButton(
                label: LocaleController.instance.tr('rider_my_earnings'),
                icon: Icons.account_balance_wallet_outlined,
                onTap: () => setState(() => _currentIndex = 2),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

  Widget _buildGpsTelemetryBanner(BuildContext context, RiderDemoController ctrl) {
    final lat = _liveCoords?.latitude ?? ctrl.liveRiderLat;
    final lng = _liveCoords?.longitude ?? ctrl.liveRiderLng;
    final isActive = ctrl.isOnline;
    final lastStr = _lastGpsBroadcastAt != null
        ? ' • Synced ${_lastGpsBroadcastAt!.hour.toString().padLeft(2, '0')}:${_lastGpsBroadcastAt!.minute.toString().padLeft(2, '0')}:${_lastGpsBroadcastAt!.second.toString().padLeft(2, '0')}'
        : '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isActive ? AppColors.softCyan.withAlpha(45) : AppColors.error.withAlpha(15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? AppColors.primary.withAlpha(40) : AppColors.error.withAlpha(40),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isActive ? AppColors.primary.withAlpha(20) : AppColors.error.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isActive ? Icons.gps_fixed : Icons.gps_off,
              color: isActive ? AppColors.primary : AppColors.error,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isActive ? 'Live GPS Active' : 'Telemetry Paused',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: isActive ? AppColors.primary : AppColors.error,
                      ),
                    ),
                    if (isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.success.withAlpha(28),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _isBroadcastingGps ? 'BROADCASTING' : 'GPS READY',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  isActive
                      ? 'GPS: ${lat.toStringAsFixed(5)}° N, ${lng.toStringAsFixed(5)}° E$lastStr'
                      : 'Switch online toggle to start broadcasting live GPS to customers & vendors.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDeliveryHeroCard(BuildContext context, RiderDeliveryAssignment delivery) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RiderDeliveryDetailScreen(delivery: delivery),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Trip #${delivery.id}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      delivery.stage.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.storefront, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(delivery.storeName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(delivery.pickupAddress, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on, size: 18, color: AppColors.coral),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(delivery.customerArea, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(delivery.customerAddress, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: Color(0xFFF1F5F9)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Estimated Payout', style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                      Text(
                        'PKR ${delivery.totalEarnings.toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RiderDeliveryDetailScreen(delivery: delivery),
                        ),
                      );
                    },
                    icon: const Icon(Icons.navigation_outlined, size: 16),
                    label: Text(LocaleController.instance.tr('rider_open_route'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoActiveDeliveryCard(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.softCyan.withAlpha(40),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline, color: AppColors.primary, size: 36),
            ),
            const SizedBox(height: 12),
            const Text(
              'No active delivery right now',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Keep online status enabled. New delivery dispatches will appear here automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
