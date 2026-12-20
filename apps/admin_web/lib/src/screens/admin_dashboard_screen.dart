import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/admin_demo_data.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedTabIndex = 0;
  String _vendorSearchQuery = '';
  String _vendorStatusFilter = 'All';
  String _riderSearchQuery = '';
  String _riderStatusFilter = 'All';
  bool _isManualSyncing = false;

  late final TextEditingController _baseDeliveryFeeCtrl;
  late final TextEditingController _perKmFeeCtrl;
  late final TextEditingController _freeThresholdCtrl;
  late final TextEditingController _platformFeeCtrl;
  late final TextEditingController _commissionCtrl;
  late final TextEditingController _supportPhoneCtrl;
  late final TextEditingController _jazzcashTitleCtrl;
  late final TextEditingController _jazzcashNumberCtrl;
  late final TextEditingController _easypaisaTitleCtrl;
  late final TextEditingController _easypaisaNumberCtrl;
  bool _settingsEdited = false;
  bool _isSavingSettings = false;

  static const Color _sidebarBg = Color(0xFF18181C);
  static const Color _sidebarFooterBg = Color(0xFF141418);
  static const Color _sidebarDivider = Color(0xFF27272E);
  static const Color _cardBorder = AppColors.borderLight;

  @override
  void initState() {
    super.initState();
    final s = AdminDemoController.instance.settings;
    _baseDeliveryFeeCtrl = TextEditingController(text: s.baseDeliveryFee.toStringAsFixed(0));
    _perKmFeeCtrl = TextEditingController(text: s.perKmDeliveryFee.toStringAsFixed(0));
    _freeThresholdCtrl = TextEditingController(text: s.freeDeliveryThreshold.toStringAsFixed(0));
    _platformFeeCtrl = TextEditingController(text: s.platformFee.toStringAsFixed(0));
    _commissionCtrl = TextEditingController(text: s.platformCommissionPercent.toStringAsFixed(1));
    _supportPhoneCtrl = TextEditingController(text: s.supportPhone);
    _jazzcashTitleCtrl = TextEditingController(text: s.jazzcashTitle);
    _jazzcashNumberCtrl = TextEditingController(text: s.jazzcashNumber);
    _easypaisaTitleCtrl = TextEditingController(text: s.easypaisaTitle);
    _easypaisaNumberCtrl = TextEditingController(text: s.easypaisaNumber);

    AdminDemoController.instance.addListener(_syncSettingsControllers);
    AdminDemoController.instance.startLiveSync();
    MarketplaceDataService.instance.notificationController.initSession(
      userId: AuthService.instance.currentProfile?.id ?? 'ADMIN-ROOT-001',
      role: 'admin',
    );
  }

  void _syncSettingsControllers() {
    if (_settingsEdited || !mounted) return;
    final s = AdminDemoController.instance.settings;
    _baseDeliveryFeeCtrl.text = s.baseDeliveryFee.toStringAsFixed(0);
    _perKmFeeCtrl.text = s.perKmDeliveryFee.toStringAsFixed(0);
    _freeThresholdCtrl.text = s.freeDeliveryThreshold.toStringAsFixed(0);
    _platformFeeCtrl.text = s.platformFee.toStringAsFixed(0);
    _commissionCtrl.text = s.platformCommissionPercent.toStringAsFixed(1);
    _supportPhoneCtrl.text = s.supportPhone;
    _jazzcashTitleCtrl.text = s.jazzcashTitle;
    _jazzcashNumberCtrl.text = s.jazzcashNumber;
    _easypaisaTitleCtrl.text = s.easypaisaTitle;
    _easypaisaNumberCtrl.text = s.easypaisaNumber;
  }

  @override
  void dispose() {
    AdminDemoController.instance.removeListener(_syncSettingsControllers);
    AdminDemoController.instance.stopLiveSync();
    _baseDeliveryFeeCtrl.dispose();
    _perKmFeeCtrl.dispose();
    _freeThresholdCtrl.dispose();
    _platformFeeCtrl.dispose();
    _commissionCtrl.dispose();
    _supportPhoneCtrl.dispose();
    _jazzcashTitleCtrl.dispose();
    _jazzcashNumberCtrl.dispose();
    _easypaisaTitleCtrl.dispose();
    _easypaisaNumberCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAdminSignOut() async {
    AdminDemoController.instance.stopLiveSync();
    AdminDemoController.instance.resetToEmpty();
    if (!HostingerApiClient.instance.isTestEnvironment ||
        HostingerApiClient.instance.allowPersistenceInTests) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('batkhela_admin_jwt_token');
      } catch (_) {}
    }
    await AuthService.instance.signOut();
  }

  Future<void> _handleManualSync() async {
    if (_isManualSyncing) return;
    setState(() => _isManualSyncing = true);
    try {
      await AdminDemoController.instance.syncFromMySql();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Parsalpanda live data synced from server.'),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isManualSyncing = false);
      }
    }
  }

  bool _isGovernanceNotification(MarketplaceNotification n) {
    return n.type == NotificationType.newVendorKyc ||
        n.type == NotificationType.newRiderKyc ||
        n.type == NotificationType.systemAlert;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final horizontalPad = isDesktop ? 28.0 : 16.0;

    return AnimatedBuilder(
      animation: AdminDemoController.instance,
      builder: (context, _) {
        final ctrl = AdminDemoController.instance;

        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          body: Row(
            children: [
              if (isDesktop) _buildSidebar(ctrl),
              Expanded(
                child: Column(
                  children: [
                    _buildTopAppBar(isDesktop, screenWidth, ctrl),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPad,
                          vertical: isDesktop ? 24.0 : 18.0,
                        ),
                        child: _buildSelectedTabContent(ctrl),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          drawer: isDesktop ? null : Drawer(child: _buildSidebar(ctrl, isDrawer: true)),
        );
      },
    );
  }

  // ----------------------------------------------------
  // SIDEBAR NAVIGATION (8 GOVERNANCE DOMAINS)
  // ----------------------------------------------------
  Widget _buildSidebar(AdminDemoController ctrl, {bool isDrawer = false}) {
    return Container(
      width: 268,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF16161A), _sidebarBg, Color(0xFF201317)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(right: BorderSide(color: _sidebarDivider)),
      ),
      child: Column(
        children: [
          // Brand Header with Crisp Parsalpanda Panda Mark
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            alignment: Alignment.centerLeft,
            child: const Row(
              children: [
                ParsalpandaBrandLogo.mark(
                  size: 42,
                  borderRadius: 12,
                  showShadow: true,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PARSALPANDA',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          letterSpacing: 1.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Super Admin Control',
                        style: TextStyle(
                          color: AppColors.softRose,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: _sidebarDivider, height: 1),

          // Governance Menu Items (8 Domains — Scrollable with zero bottom clipping)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Text(
                      'PLATFORM GOVERNANCE',
                      style: TextStyle(
                        color: Color(0xFF71717A),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  _navItem(0, Icons.dashboard_outlined, Icons.dashboard_rounded, 'Overview'),
                  _navItem(
                    1,
                    Icons.storefront_outlined,
                    Icons.storefront_rounded,
                    'Vendors',
                    badge: ctrl.pendingVendorsCount,
                  ),
                  _navItem(
                    2,
                    Icons.two_wheeler_outlined,
                    Icons.two_wheeler_rounded,
                    'Riders',
                    badge: ctrl.pendingRidersCount,
                  ),
                  _navItem(3, Icons.category_outlined, Icons.category_rounded, 'Categories'),
                  _navItem(4, Icons.view_quilt_outlined, Icons.view_quilt_rounded, 'Homepage'),
                  _navItem(5, Icons.campaign_outlined, Icons.campaign_rounded, 'Promotions'),
                  _navItem(6, Icons.map_outlined, Icons.map_rounded, 'Cities / Zones'),
                  _navItem(7, Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
                ],
              ),
            ),
          ),

          // Admin User Footer + Build Tag
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: const BoxDecoration(
              color: _sidebarFooterBg,
              border: Border(top: BorderSide(color: _sidebarDivider)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.brandRedDeep],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'SA',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Platform Admin',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Parsalpanda Central Hub',
                            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF231318),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.softRose.withValues(alpha: 0.28),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(radius: 3.5, backgroundColor: AppColors.primary),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          'Parsalpanda Admin • v2.6',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.softRose,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(
    int index,
    IconData icon,
    IconData activeIcon,
    String title, {
    int badge = 0,
  }) {
    final isSelected = _selectedTabIndex == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          splashColor: AppColors.primary.withValues(alpha: 0.25),
          onTap: () {
            setState(() => _selectedTabIndex = index);
            if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
              Navigator.pop(context);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    )
                  : null,
              borderRadius: BorderRadius.circular(10),
              border: isSelected
                  ? Border.all(color: AppColors.softRose.withValues(alpha: 0.32))
                  : null,
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.38),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 3,
                  height: isSelected ? 16 : 0,
                  margin: const EdgeInsets.only(right: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB3C1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Icon(
                  isSelected ? activeIcon : icon,
                  color: isSelected ? Colors.white : const Color(0xFFA1A1AA),
                  size: 18.5,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? Colors.white : const Color(0xFFE4E4E7),
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : AppColors.primary,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Text(
                      '$badge',
                      style: TextStyle(
                        color: isSelected ? AppColors.primaryDark : Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopAppBar(
    bool isDesktop,
    double screenWidth,
    AdminDemoController ctrl,
  ) {
    final showLiveText = screenWidth >= 720;

    return Container(
      height: 74,
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _cardBorder)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          if (!isDesktop) ...[
            Builder(
              builder: (scaffoldCtx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: AppColors.textPrimary),
                onPressed: () => Scaffold.of(scaffoldCtx).openDrawer(),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getTabTitle(),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isDesktop ? 19 : 17,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
                if (isDesktop)
                  Text(
                    _getTabSubtitle(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Governance Notifications Bell (Pending Vendors/Riders + Governance Alerts)
          StreamBuilder<List<MarketplaceNotification>>(
            stream: MarketplaceDataService.instance.notificationRepo.streamNotifications(
              userId: 'ADMIN-ROOT-001',
              role: 'admin',
            ),
            builder: (context, snapshot) {
              final govAlerts = (snapshot.data ?? const <MarketplaceNotification>[])
                  .where(_isGovernanceNotification)
                  .toList();
              final unreadSystemAlerts = govAlerts
                  .where((n) => n.type == NotificationType.systemAlert && !n.isRead)
                  .length;
              final actionableGovernanceCount =
                  ctrl.pendingApprovalsCount + unreadSystemAlerts;

              return Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.notifications_outlined,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                      tooltip: 'Partner & Platform Governance Alerts',
                      onPressed: () => _showAdminNotificationsDialog(context, ctrl),
                    ),
                  ),
                  if (actionableGovernanceCount > 0)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: AppColors.coral,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                        alignment: Alignment.center,
                        child: Text(
                          actionableGovernanceCount > 99
                              ? '99+'
                              : '$actionableGovernanceCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(width: 10),

          // Quick Refresh Button
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _cardBorder),
            ),
            child: IconButton(
              icon: _isManualSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.primary,
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
              tooltip: 'Sync live data from server',
              onPressed: _isManualSyncing ? null : _handleManualSync,
            ),
          ),
          const SizedBox(width: 10),

          // Live Node Status Pill (Semantic Emerald Green strictly for LIVE status)
          if (showLiveText) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.success.withValues(alpha: 0.55),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Parsalpanda Node: LIVE',
                    style: TextStyle(
                      color: Color(0xFF15803D),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
          ],

          // Sign Out Button
          OutlinedButton.icon(
            onPressed: _handleAdminSignOut,
            icon: const Icon(Icons.logout_rounded, size: 15, color: AppColors.error),
            label: const Text(
              'Sign Out',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFFECACA)),
              backgroundColor: const Color(0xFFFEF2F2),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  String _getTabTitle() {
    switch (_selectedTabIndex) {
      case 0:
        return 'Platform Governance Overview';
      case 1:
        return 'Vendor Management & Approvals';
      case 2:
        return 'Rider Fleet & KYC Verification';
      case 3:
        return 'Marketplace Categories';
      case 4:
        return 'Dynamic Homepage Management';
      case 5:
        return 'Promotions & Banner Campaigns';
      case 6:
        return 'Cities & Delivery Zones';
      case 7:
        return 'Platform Governance & Settings';
      default:
        return 'Super Admin Dashboard';
    }
  }

  String _getTabSubtitle() {
    switch (_selectedTabIndex) {
      case 0:
        return 'Executive marketplace governance metrics and pending partner queues';
      case 1:
        return 'Approve new merchant applications, manage store status, and set commissions';
      case 2:
        return 'Verify rider CNIC documents, licenses, and active delivery partners';
      case 3:
        return 'Control category visibility, ordering, and storefront discovery';
      case 4:
        return 'Configure customer app homepage sections and seasonal feeds';
      case 5:
        return 'Manage promotional banners and merchant boost campaigns';
      case 6:
        return 'Enable regional sub-zones and Parsalpanda expansion cities';
      case 7:
        return 'Delivery fees, commission defaults, and platform wallet configuration';
      default:
        return 'Parsalpanda Administration';
    }
  }

  Widget _buildSelectedTabContent(AdminDemoController ctrl) {
    switch (_selectedTabIndex) {
      case 0:
        return _buildOverviewTab(ctrl);
      case 1:
        return _buildVendorsTab(ctrl);
      case 2:
        return _buildRidersTab(ctrl);
      case 3:
        return _buildCategoriesTab(ctrl);
      case 4:
        return _buildHomepageTab(ctrl);
      case 5:
        return _buildPromotionsTab(ctrl);
      case 6:
        return _buildCitiesTab(ctrl);
      case 7:
        return _buildSettingsTab(ctrl);
      default:
        return _buildOverviewTab(ctrl);
    }
  }

  // ----------------------------------------------------
  // SHARED EXECUTIVE UI HELPERS
  // ----------------------------------------------------
  Widget _buildExecutiveCard({
    required Widget child,
    Color? borderColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
    EdgeInsetsGeometry? margin,
  }) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  Widget _buildStatusBadge({
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    String? subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          if (compact && trailing != null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
                const SizedBox(height: 12),
                trailing,
              ],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 16),
                trailing,
              ],
            ],
          );
        },
      ),
    );
  }

  // ----------------------------------------------------
  // 1. OVERVIEW TAB (PURE GOVERNANCE SUMMARY KPIs)
  // ----------------------------------------------------
  Widget _buildOverviewTab(AdminDemoController ctrl) {
    final pendingVendors =
        ctrl.vendors.where((v) => v.status == ApprovalStatus.pending).toList();
    final pendingRiders =
        ctrl.riders.where((r) => r.status == ApprovalStatus.pending).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Executive Parsalpanda Command Strip (Luxury Deep Crimson-to-Brand-Red Gradient)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2B0B12), AppColors.brandRedDeep, AppColors.primary],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryDark.withValues(alpha: 0.22),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 720;
              final titleColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.softRose.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Text(
                          'EXECUTIVE GOVERNANCE',
                          style: TextStyle(
                            color: Color(0xFFFFE4E6),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Parsalpanda Marketplace Command Center',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${ctrl.activeVendorsCount} live stores • ${ctrl.activeRidersCount} verified riders • ${ctrl.activeCitiesCount} active zone(s)',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );

              final quickButtons = Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _selectedTabIndex = 1),
                    icon: const Icon(Icons.storefront_rounded, size: 16),
                    label: const Text('Manage Vendors'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primaryDark,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _selectedTabIndex = 2),
                    icon: const Icon(Icons.two_wheeler_rounded, size: 16),
                    label: const Text('Manage Fleet'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [titleColumn, const SizedBox(height: 14), quickButtons],
                );
              }
              return Row(
                children: [
                  Expanded(child: titleColumn),
                  const SizedBox(width: 16),
                  quickButtons,
                ],
              );
            },
          ),
        ),

        // 6 High-Level Platform Governance KPIs
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = constraints.maxWidth > 1100
                ? (constraints.maxWidth - 32) / 3
                : (constraints.maxWidth > 640
                    ? (constraints.maxWidth - 16) / 2
                    : constraints.maxWidth);
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Active Vendors',
                    value: '${ctrl.activeVendorsCount} Stores',
                    icon: Icons.storefront_outlined,
                    iconColor: AppColors.primary,
                    iconBackgroundColor: AppColors.primaryLight,
                    trend: '${ctrl.suspendedVendorsCount} suspended stores',
                    isPositive: ctrl.suspendedVendorsCount == 0,
                    onTap: () => setState(() => _selectedTabIndex = 1),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Pending Vendor Approvals',
                    value: '${ctrl.pendingVendorsCount} Pending',
                    icon: Icons.pending_actions_outlined,
                    iconColor: AppColors.coral,
                    iconBackgroundColor: AppColors.coralLight,
                    subtitle: ctrl.pendingVendorsCount > 0
                        ? 'Awaiting KYC review'
                        : 'All vendor applications reviewed',
                    onTap: () => setState(() => _selectedTabIndex = 1),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Active Riders',
                    value: '${ctrl.activeRidersCount} Riders',
                    icon: Icons.two_wheeler_outlined,
                    iconColor: AppColors.primary,
                    iconBackgroundColor: AppColors.roseBadge,
                    trend: 'Verified Parsalpanda fleet',
                    isPositive: true,
                    onTap: () => setState(() => _selectedTabIndex = 2),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Pending Rider Approvals',
                    value: '${ctrl.pendingRidersCount} Pending',
                    icon: Icons.badge_outlined,
                    iconColor: AppColors.coral,
                    iconBackgroundColor: AppColors.coralLight,
                    subtitle: ctrl.pendingRidersCount > 0
                        ? 'CNIC & bike docs awaiting review'
                        : 'All rider applications cleared',
                    onTap: () => setState(() => _selectedTabIndex = 2),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Active Categories',
                    value: '${ctrl.activeCategoriesCount} / ${ctrl.categories.length}',
                    icon: Icons.category_outlined,
                    iconColor: AppColors.primary,
                    iconBackgroundColor: AppColors.primaryLight,
                    trend: 'Storefront taxonomy live',
                    isPositive: true,
                    onTap: () => setState(() => _selectedTabIndex = 3),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: KpiCard(
                    title: 'Active Promotions',
                    value: '${ctrl.activePromotionsCount} Campaigns',
                    icon: Icons.campaign_outlined,
                    iconColor: AppColors.primaryDark,
                    iconBackgroundColor: AppColors.primaryLight,
                    subtitle: '${ctrl.activeCitiesCount} active delivery zone(s)',
                    onTap: () => setState(() => _selectedTabIndex = 5),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        // Urgent Partner Governance Action Banner
        if (ctrl.pendingApprovalsCount > 0) ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  AppColors.coralLight,
                  Colors.white,
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.coral.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.coral.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 680;
                final textBlock = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ctrl.pendingApprovalsCount} Partner Applications Awaiting Governance Review',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppColors.coral,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Verify vendor merchant profiles and rider CNIC documents to expand Parsalpanda coverage.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
                    ),
                  ],
                );
                final buttons = Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (ctrl.pendingVendorsCount > 0)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => setState(() => _selectedTabIndex = 1),
                        icon: const Icon(Icons.storefront_outlined, size: 16),
                        label: Text('Review Vendors (${ctrl.pendingVendorsCount})'),
                      ),
                    if (ctrl.pendingRidersCount > 0)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.coral,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => setState(() => _selectedTabIndex = 2),
                        icon: const Icon(Icons.two_wheeler_outlined, size: 16),
                        label: Text('Review Riders (${ctrl.pendingRidersCount})'),
                      ),
                  ],
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_user_outlined, color: AppColors.coral, size: 24),
                          const SizedBox(width: 12),
                          Expanded(child: textBlock),
                        ],
                      ),
                      const SizedBox(height: 12),
                      buttons,
                    ],
                  );
                }
                return Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, color: AppColors.coral, size: 28),
                    const SizedBox(width: 16),
                    Expanded(child: textBlock),
                    const SizedBox(width: 16),
                    buttons,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],

        // Quick Action Cards: Pending Vendors & Pending Riders Review Queues
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 900;
            final vendorQueueCard = _buildPendingVendorsQuickCard(pendingVendors);
            final riderQueueCard = _buildPendingRidersQuickCard(pendingRiders);

            if (!twoCol) {
              return Column(
                children: [
                  vendorQueueCard,
                  const SizedBox(height: 16),
                  riderQueueCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: vendorQueueCard),
                const SizedBox(width: 16),
                Expanded(child: riderQueueCard),
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        // Platform Configuration Shortcuts Card
        _buildExecutiveCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick Governance Controls',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Jump directly to marketplace configuration modules without leaving your console.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _quickControlPill(Icons.category_outlined, 'Categories (${ctrl.categories.length})', 3),
                  _quickControlPill(Icons.view_quilt_outlined, 'Homepage Layout', 4),
                  _quickControlPill(Icons.campaign_outlined, 'Promotions (${ctrl.activePromotionsCount})', 5),
                  _quickControlPill(Icons.map_outlined, 'Cities / Zones (${ctrl.activeCitiesCount})', 6),
                  _quickControlPill(
                    Icons.settings_outlined,
                    'Default Commission: ${ctrl.settings.platformCommissionPercent.toStringAsFixed(1)}%',
                    7,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickControlPill(IconData icon, String label, int tabIndex) {
    return OutlinedButton.icon(
      onPressed: () => setState(() => _selectedTabIndex = tabIndex),
      icon: Icon(icon, size: 16, color: AppColors.primary),
      label: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF1E293B),
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFFF8FAFC),
        side: const BorderSide(color: _cardBorder),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildPendingVendorsQuickCard(List<AdminVendorApplication> pendingVendors) {
    return _buildExecutiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pending Vendor Approvals',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _selectedTabIndex = 1),
                child: const Text('Open Queue →'),
              ),
            ],
          ),
          const Divider(height: 20),
          if (pendingVendors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No pending store applications right now.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            )
          else
            ...pendingVendors.take(3).map(
                  (v) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.businessName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              Text(
                                '${v.ownerName} • ${v.category}',
                                style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            AdminDemoController.instance.approveVendor(v.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Vendor ${v.businessName} Approved!')),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Approve', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildPendingRidersQuickCard(List<AdminRiderApplication> pendingRiders) {
    return _buildExecutiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.two_wheeler_rounded, color: AppColors.indigo, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pending Rider Verifications',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _selectedTabIndex = 2),
                child: const Text('Open Fleet →'),
              ),
            ],
          ),
          const Divider(height: 20),
          if (pendingRiders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No pending rider KYC checks right now.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            )
          else
            ...pendingRiders.take(3).map(
                  (r) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.riderName,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              Text(
                                '${r.vehicleType} • CNIC: ${r.cnic}',
                                style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => _showRiderVendorAssignDialog(r, isApproval: true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.indigo,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text('Approve', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // 2. VENDORS TAB (APPROVALS, STORE STATUS, COMMISSIONS)
  // ----------------------------------------------------
  Widget _buildVendorsTab(AdminDemoController ctrl) {
    bool matchesFilter(AdminVendorApplication v) {
      final matchesQuery = _vendorSearchQuery.isEmpty ||
          v.businessName.toLowerCase().contains(_vendorSearchQuery.toLowerCase()) ||
          v.ownerName.toLowerCase().contains(_vendorSearchQuery.toLowerCase()) ||
          v.category.toLowerCase().contains(_vendorSearchQuery.toLowerCase());
      if (!matchesQuery) return false;
      switch (_vendorStatusFilter) {
        case 'Pending':
          return v.status == ApprovalStatus.pending;
        case 'Approved':
          return v.status == ApprovalStatus.approved;
        case 'Suspended':
          return v.status == ApprovalStatus.suspended;
        default:
          return true;
      }
    }

    final pending = ctrl.vendors
        .where((v) => v.status == ApprovalStatus.pending && matchesFilter(v))
        .toList();
    final approved = ctrl.vendors
        .where((v) => v.status == ApprovalStatus.approved && matchesFilter(v))
        .toList();
    final suspendedOrRejected = ctrl.vendors
        .where(
          (v) =>
              (v.status == ApprovalStatus.suspended || v.status == ApprovalStatus.rejected) &&
              matchesFilter(v),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Vendor Store Directory & Governance',
          subtitle: 'Approve registrations, suspend/reactivate storefronts, and manage commission rates.',
          trailing: _buildStatusBadge(
            label: '${ctrl.activeVendorsCount} Active • ${ctrl.pendingVendorsCount} Pending',
            color: AppColors.primary,
          ),
        ),

        // Filter & Search Bar
        _buildExecutiveCard(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final searchField = TextField(
                decoration: InputDecoration(
                  hintText: 'Search stores by business name, owner, or category...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                onChanged: (val) => setState(() => _vendorSearchQuery = val.trim()),
              );

              final chips = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['All', 'Pending', 'Approved', 'Suspended'].map((label) {
                  final selected = _vendorStatusFilter == label;
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _vendorStatusFilter = label),
                    selectedColor: AppColors.primary.withValues(alpha: 0.14),
                    labelStyle: TextStyle(
                      color: selected ? AppColors.primary : const Color(0xFF475569),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                  );
                }).toList(),
              );

              if (constraints.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [searchField, const SizedBox(height: 12), chips],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 16),
                  chips,
                ],
              );
            },
          ),
        ),

        if (pending.isEmpty && approved.isEmpty && suspendedOrRejected.isEmpty) ...[
          _buildExecutiveCard(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.storefront_outlined, size: 44, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    _vendorStatusFilter == 'Pending'
                        ? 'No pending vendor applications'
                        : (_vendorSearchQuery.isNotEmpty
                            ? 'No vendors match "$_vendorSearchQuery"'
                            : 'No stores registered yet'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Only live merchants registered in MySQL appear here.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          if (pending.isNotEmpty) ...[
            Row(
              children: [
                const Text(
                  'Vendor Applications Pending Approval',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.coral),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 10,
                  backgroundColor: AppColors.coral,
                  child: Text(
                    '${pending.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...pending.map((v) => _buildVendorApplicationCard(v)),
            const SizedBox(height: 24),
          ] else if (_vendorStatusFilter == 'All' && _vendorSearchQuery.isEmpty) ...[
            _buildExecutiveCard(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'No pending vendor applications',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Text(
            'Approved Marketplace Stores',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 12),
          if (approved.isEmpty)
            _buildExecutiveCard(
              child: const Center(
                child: Text(
                  'No approved stores match your current filter.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            ...approved.map((v) => _buildVendorApplicationCard(v)),

          if (suspendedOrRejected.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Suspended & Declined Stores',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            ...suspendedOrRejected.map((v) => _buildVendorApplicationCard(v)),
          ],
        ],
      ],
    );
  }

  Widget _buildVendorApplicationCard(AdminVendorApplication v) {
    final isPending = v.status == ApprovalStatus.pending;
    final isApproved = v.status == ApprovalStatus.approved;
    final isSuspended = v.status == ApprovalStatus.suspended;

    final badge = isPending
        ? _buildStatusBadge(label: 'Pending Review', color: AppColors.coral)
        : isApproved
            ? _buildStatusBadge(label: 'Approved & Live', color: AppColors.success)
            : isSuspended
                ? _buildStatusBadge(label: 'Suspended', color: Colors.orange.shade800)
                : _buildStatusBadge(label: 'Rejected', color: AppColors.error);

    return _buildExecutiveCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderColor: isPending ? AppColors.coral.withValues(alpha: 0.35) : _cardBorder,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 1040;

          final details = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: isPending
                    ? AppColors.coral.withValues(alpha: 0.14)
                    : AppColors.primary.withValues(alpha: 0.12),
                child: Icon(
                  Icons.storefront_rounded,
                  color: isPending ? AppColors.coral : AppColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          v.businessName,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.indigo.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            v.category,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.indigo,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${v.commissionRate.toStringAsFixed(1)}% Commission',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF334155),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (v.lat != null && v.lng != null)
                                ? AppColors.primary.withValues(alpha: 0.12)
                                : Colors.orange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                (v.lat != null && v.lng != null)
                                    ? Icons.location_on_rounded
                                    : Icons.location_off_rounded,
                                size: 12,
                                color: (v.lat != null && v.lng != null)
                                    ? AppColors.primary
                                    : Colors.orange.shade800,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                (v.lat != null && v.lng != null)
                                    ? '${v.lat!.toStringAsFixed(4)}, ${v.lng!.toStringAsFixed(4)} • ${v.deliveryRadiusKm.toStringAsFixed(1)} km'
                                    : 'No GPS Pin',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: (v.lat != null && v.lng != null)
                                      ? AppColors.primary
                                      : Colors.orange.shade800,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Owner: ${v.ownerName} • Phone: ${v.phone}',
                      style: const TextStyle(color: Color(0xFF475569), fontSize: 12.5),
                    ),
                    Text(
                      v.address,
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              badge,
              OutlinedButton.icon(
                onPressed: () => _showVendorLocationDialog(v),
                icon: const Icon(Icons.my_location_rounded, size: 14),
                label: const Text('GPS & Radius', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _showCommissionDialog(v),
                icon: const Icon(Icons.percent_rounded, size: 14),
                label: const Text('Commission', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.indigo,
                  side: BorderSide(color: AppColors.indigo.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              if (isPending) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.rejectVendor(v.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Vendor ${v.businessName} rejected.')),
                    );
                  },
                  child: const Text('Reject'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.approveVendor(v.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Vendor ${v.businessName} Approved! Store is now live.')),
                    );
                  },
                  child: const Text('Approve Store'),
                ),
              ] else if (isApproved) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade800,
                    side: BorderSide(color: Colors.orange.shade300),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.suspendVendor(v.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Vendor ${v.businessName} suspended.')),
                    );
                  },
                  child: const Text('Suspend Store', style: TextStyle(fontSize: 12)),
                ),
              ] else ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.reactivateVendor(v.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Vendor ${v.businessName} reactivated!')),
                    );
                  },
                  child: const Text('Reactivate Store', style: TextStyle(fontSize: 12)),
                ),
              ],
              OutlinedButton.icon(
                onPressed: () => _confirmDeleteVendor(v),
                icon: const Icon(Icons.delete_outline_rounded, size: 14),
                label: const Text('Delete', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                const SizedBox(height: 12),
                actions,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: details),
              const SizedBox(width: 16),
              Flexible(child: actions),
            ],
          );
        },
      ),
    );
  }

  void _showCommissionDialog(AdminVendorApplication vendor) {
    final rateCtrl = TextEditingController(text: vendor.commissionRate.toStringAsFixed(1));
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Set Commission Rate — ${vendor.businessName}'),
          content: TextField(
            controller: rateCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Commission Rate (%)',
              suffixText: '%',
              helperText: 'Allowed range: 0% to 50%',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final parsed = double.tryParse(rateCtrl.text.trim());
                if (parsed != null) {
                  AdminDemoController.instance.updateVendorCommission(vendor.id, parsed);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${vendor.businessName} commission updated to ${parsed.clamp(0.0, 50.0).toStringAsFixed(1)}%',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Update Commission'),
            ),
          ],
        );
      },
    );
  }

  void _showVendorLocationDialog(AdminVendorApplication vendor) {
    final addrCtrl = TextEditingController(text: vendor.address);
    double? selectedLat = vendor.lat;
    double? selectedLng = vendor.lng;
    double selectedRadius = vendor.deliveryRadiusKm;
    bool isSaving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Shop GPS & Delivery Radius — ${vendor.businessName}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: addrCtrl,
                        decoration: InputDecoration(
                          labelText: 'Store Display Address',
                          prefixIcon: const Icon(Icons.store_mall_directory_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GpsLocationPickerCard(
                        initialLat: vendor.lat,
                        initialLng: vendor.lng,
                        initialAddress: vendor.address,
                        initialRadiusKm: vendor.deliveryRadiusKm,
                        showRadiusField: true,
                        showManualCoords: true,
                        darkTheme: false,
                        title: 'Pin Real-Time GPS, Search Area, or Enter Coordinates',
                        onLocationChanged: (loc) {
                          setDialogState(() {
                            selectedLat = loc.lat;
                            selectedLng = loc.lng;
                            selectedRadius = loc.deliveryRadiusKm;
                            if (loc.address.trim().isNotEmpty &&
                                !loc.address.contains(loc.lat.toStringAsFixed(5))) {
                              addrCtrl.text = loc.address;
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: isSaving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_rounded, size: 16),
                  label: Text(isSaving ? 'Saving...' : 'Save GPS & Radius'),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (selectedLat == null || selectedLng == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please detect GPS, search an area, or enter valid coordinates.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          final ok = await AdminDemoController.instance.updateVendorLocation(
                            vendor.id,
                            address: addrCtrl.text.trim(),
                            lat: selectedLat!,
                            lng: selectedLng!,
                            deliveryRadiusKm: selectedRadius,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? '${vendor.businessName} GPS & ${selectedRadius.toStringAsFixed(1)} km radius saved!'
                                    : 'Failed to update store GPS on server.',
                              ),
                              backgroundColor: ok ? AppColors.success : AppColors.error,
                            ),
                          );
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showRiderVendorAssignDialog(
    AdminRiderApplication rider, {
    required bool isApproval,
  }) {
    final ctrl = AdminDemoController.instance;
    final storeChoices = <({String id, String name})>[
      (id: 'ALL', name: 'All Vendors (Platform Pool)'),
      ...ctrl.vendors
          .where((v) => v.status == ApprovalStatus.approved || v.storeId != null)
          .map(
            (v) => (
              id: (v.storeId != null && v.storeId!.isNotEmpty) ? v.storeId! : v.id,
              name: v.businessName,
            ),
          ),
    ];

    String selectedId = storeChoices.any((s) => s.id == rider.assignedStoreId)
        ? rider.assignedStoreId
        : 'ALL';
    bool isSaving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Row(
                children: [
                  const Icon(Icons.two_wheeler_rounded, color: AppColors.indigo),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isApproval
                          ? 'Approve Rider & Choose Vendor'
                          : 'Change Rider Vendor Assignment',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${rider.riderName} (${rider.vehicleType} • ${rider.phone})',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose whether this rider belongs to the shared platform pool or is dedicated to a specific vendor:',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Choose Vendor Assignment',
                        prefixIcon: const Icon(Icons.storefront_rounded),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: storeChoices.map((choice) {
                        return DropdownMenuItem<String>(
                          value: choice.id,
                          child: Text(
                            choice.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: isSaving
                          ? null
                          : (val) {
                              if (val != null) {
                                setDialogState(() => selectedId = val);
                              }
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final matched = storeChoices.firstWhere(
                            (s) => s.id == selectedId,
                            orElse: () => (id: 'ALL', name: 'All Vendors'),
                          );
                          final displayName =
                              matched.id == 'ALL' ? 'All Vendors' : matched.name;
                          setDialogState(() => isSaving = true);

                          if (isApproval) {
                            ctrl.approveRider(
                              rider.id,
                              assignedStoreId: matched.id,
                              assignedStoreName: displayName,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Rider ${rider.riderName} approved & assigned to $displayName!',
                                  ),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          } else {
                            final ok = await ctrl.assignRiderToVendor(
                              rider.id,
                              assignedStoreId: matched.id,
                              assignedStoreName: displayName,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? '${rider.riderName} reassigned to $displayName!'
                                        : 'Failed to update rider assignment on server.',
                                  ),
                                  backgroundColor: ok ? AppColors.success : AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(isApproval ? 'Approve & Assign' : 'Save Assignment'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------
  // 3. RIDERS TAB (APPROVALS & FLEET VERIFICATION)
  // ----------------------------------------------------
  Widget _buildRidersTab(AdminDemoController ctrl) {
    bool matchesFilter(AdminRiderApplication r) {
      final q = _riderSearchQuery.toLowerCase();
      final matchesQuery = q.isEmpty ||
          r.riderName.toLowerCase().contains(q) ||
          r.phone.toLowerCase().contains(q) ||
          r.plateNumber.toLowerCase().contains(q) ||
          r.assignedStoreName.toLowerCase().contains(q) ||
          (r.username?.toLowerCase().contains(q) ?? false);
      if (!matchesQuery) return false;
      switch (_riderStatusFilter) {
        case 'Pending':
          return r.status == ApprovalStatus.pending;
        case 'Active':
          return r.status == ApprovalStatus.approved;
        case 'Suspended':
          return r.status == ApprovalStatus.suspended || r.status == ApprovalStatus.rejected;
        default:
          return true;
      }
    }

    final pending = ctrl.riders
        .where((r) => r.status == ApprovalStatus.pending && matchesFilter(r))
        .toList();
    final approved = ctrl.riders
        .where((r) => r.status == ApprovalStatus.approved && matchesFilter(r))
        .toList();
    final suspendedOrRejected = ctrl.riders
        .where(
          (r) =>
              (r.status == ApprovalStatus.suspended || r.status == ApprovalStatus.rejected) &&
              matchesFilter(r),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Rider Fleet Verification & Onboarding',
          subtitle: 'Verify rider CNIC records, bike plates, and assign riders to All Vendors or a dedicated store.',
          trailing: _buildStatusBadge(
            label: '${ctrl.activeRidersCount} Verified • ${ctrl.pendingRidersCount} Pending',
            color: AppColors.indigo,
          ),
        ),

        // Rider Search & Status Filter Bar
        _buildExecutiveCard(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final searchField = TextField(
                decoration: InputDecoration(
                  hintText: 'Search riders by name, phone, plate, or assigned vendor...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                onChanged: (val) => setState(() => _riderSearchQuery = val.trim()),
              );

              final chips = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['All', 'Pending', 'Active', 'Suspended'].map((label) {
                  final selected = _riderStatusFilter == label;
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _riderStatusFilter = label),
                    selectedColor: AppColors.primary.withValues(alpha: 0.14),
                    labelStyle: TextStyle(
                      color: selected ? AppColors.primary : const Color(0xFF475569),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                  );
                }).toList(),
              );

              if (constraints.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [searchField, const SizedBox(height: 12), chips],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 16),
                  chips,
                ],
              );
            },
          ),
        ),

        if (pending.isEmpty && approved.isEmpty && suspendedOrRejected.isEmpty) ...[
          _buildExecutiveCard(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.two_wheeler_outlined, size: 44, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    _riderStatusFilter == 'Pending'
                        ? 'No pending rider applications'
                        : (_riderSearchQuery.isNotEmpty
                            ? 'No riders match "$_riderSearchQuery"'
                            : 'No riders registered yet'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Only live delivery riders registered in MySQL appear here.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          if (pending.isNotEmpty) ...[
            Row(
              children: [
                const Text(
                  'Rider Applicants Awaiting Verification',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.coral),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 10,
                  backgroundColor: AppColors.coral,
                  child: Text(
                    '${pending.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...pending.map(_buildRiderCard),
            const SizedBox(height: 24),
          ],

          const Text(
            'Active Delivery Fleet Roster',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 12),
          if (approved.isEmpty)
            _buildExecutiveCard(
              child: const Center(
                child: Text(
                  'No active riders match your current filter.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            ...approved.map(_buildRiderCard),

          if (suspendedOrRejected.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Suspended & Declined Riders',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            ...suspendedOrRejected.map(_buildRiderCard),
          ],
        ],
      ],
    );
  }

  Widget _buildRiderCard(AdminRiderApplication r) {
    final isPending = r.status == ApprovalStatus.pending;
    final isApproved = r.status == ApprovalStatus.approved;
    final isSuspended = r.status == ApprovalStatus.suspended;

    final badge = isPending
        ? _buildStatusBadge(label: 'Pending KYC', color: AppColors.coral)
        : isApproved
            ? _buildStatusBadge(label: 'Active Partner', color: AppColors.success)
            : isSuspended
                ? _buildStatusBadge(label: 'Suspended', color: Colors.orange.shade800)
                : _buildStatusBadge(label: 'Rejected', color: AppColors.error);

    final availColor = r.availabilityStatus == 'out_for_delivery'
        ? Colors.orange.shade800
        : (r.availabilityStatus == 'offline' ? Colors.grey.shade600 : AppColors.success);
    final availLabel = r.availabilityStatus == 'out_for_delivery'
        ? 'Out for Delivery'
        : (r.availabilityStatus == 'offline' ? 'Offline' : 'Free');

    return _buildExecutiveCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderColor: isPending ? AppColors.coral.withValues(alpha: 0.35) : _cardBorder,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 1040;

          final details = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: isPending
                    ? AppColors.coral.withValues(alpha: 0.14)
                    : AppColors.indigo.withValues(alpha: 0.14),
                child: Icon(
                  Icons.two_wheeler_rounded,
                  color: isPending ? AppColors.coral : AppColors.indigo,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(r.riderName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        if (r.username != null && r.username!.isNotEmpty)
                          Text(
                            '@${r.username}',
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        Text(
                          '${r.rating} ★',
                          style: const TextStyle(
                            color: AppColors.warning,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                        if (isApproved)
                          _buildStatusBadge(label: availLabel, color: availColor),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${r.vehicleType} • Plate: ${r.plateNumber} • CNIC: ${r.cnic}${r.licenseNumber != null && r.licenseNumber!.isNotEmpty ? ' • Lic: ${r.licenseNumber}' : ''}',
                      style: const TextStyle(color: Color(0xFF475569), fontSize: 12.5),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${r.completedTrips} deliveries • Phone: ${r.phone}',
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: r.assignedStoreId == 'ALL'
                                ? AppColors.indigo.withValues(alpha: 0.12)
                                : AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: r.assignedStoreId == 'ALL'
                                  ? AppColors.indigo.withValues(alpha: 0.30)
                                  : AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                r.assignedStoreId == 'ALL'
                                    ? Icons.public_rounded
                                    : Icons.storefront_rounded,
                                size: 12,
                                color: r.assignedStoreId == 'ALL'
                                    ? AppColors.indigo
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                r.assignedStoreId == 'ALL'
                                    ? 'All Vendors (Platform Pool)'
                                    : r.assignedStoreName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: r.assignedStoreId == 'ALL'
                                      ? AppColors.indigo
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              badge,
              if (isPending) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.rejectRider(r.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Rider ${r.riderName} rejected.')),
                    );
                  },
                  child: const Text('Decline'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showRiderVendorAssignDialog(r, isApproval: true),
                  child: const Text('Approve Rider'),
                ),
              ] else if (isApproved) ...[
                ElevatedButton.icon(
                  onPressed: () => _showRiderVendorAssignDialog(r, isApproval: false),
                  icon: const Icon(Icons.storefront_outlined, size: 14),
                  label: const Text('Change Vendor', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade800,
                    side: BorderSide(color: Colors.orange.shade300),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.suspendRider(r.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Rider ${r.riderName} suspended.')),
                    );
                  },
                  child: const Text('Suspend', style: TextStyle(fontSize: 12)),
                ),
              ] else ...[
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    AdminDemoController.instance.reactivateRider(r.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Rider ${r.riderName} reactivated!')),
                    );
                  },
                  child: const Text('Reactivate', style: TextStyle(fontSize: 12)),
                ),
              ],
              OutlinedButton.icon(
                onPressed: () => _confirmDeleteRider(r),
                icon: const Icon(Icons.delete_outline_rounded, size: 14),
                label: const Text('Delete', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [details, const SizedBox(height: 12), actions],
            );
          }
          return Row(
            children: [
              Expanded(child: details),
              const SizedBox(width: 16),
              Flexible(child: actions),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteVendor(AdminVendorApplication vendor) {
    bool isDeleting = false;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Row(
                children: [
                  Icon(Icons.delete_forever_rounded, color: AppColors.error),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Delete Vendor Store?',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: Text(
                'Permanently delete "${vendor.businessName}" (Owner: ${vendor.ownerName}) along with its vendor account and menu products from MySQL? This action cannot be undone.',
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155)),
              ),
              actions: [
                TextButton(
                  onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() => isDeleting = true);
                          final ok = await AdminDemoController.instance.deleteVendor(vendor.id);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Vendor "${vendor.businessName}" permanently deleted.'
                                    : 'Failed to delete vendor from server.',
                              ),
                              backgroundColor: ok ? AppColors.success : AppColors.error,
                            ),
                          );
                        },
                  child: Text(isDeleting ? 'Deleting...' : 'Delete Permanently'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDeleteRider(AdminRiderApplication rider) {
    bool isDeleting = false;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Row(
                children: [
                  Icon(Icons.delete_forever_rounded, color: AppColors.error),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Delete Rider Account?',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: Text(
                'Permanently delete rider "${rider.riderName}" (${rider.phone}) from MySQL? This action cannot be undone.',
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155)),
              ),
              actions: [
                TextButton(
                  onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setDialogState(() => isDeleting = true);
                          final ok = await AdminDemoController.instance.deleteRider(rider.id);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Rider "${rider.riderName}" permanently deleted.'
                                    : 'Failed to delete rider from server.',
                              ),
                              backgroundColor: ok ? AppColors.success : AppColors.error,
                            ),
                          );
                        },
                  child: Text(isDeleting ? 'Deleting...' : 'Delete Permanently'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------
  // 4. CATEGORIES TAB
  // ----------------------------------------------------
  Widget _buildCategoriesTab(AdminDemoController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Marketplace Category Catalog',
          subtitle: 'Manage customer storefront categories and ordering.',
          trailing: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showAddCategoryDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Category'),
          ),
        ),
        ...ctrl.categories.map((cat) {
          return _buildExecutiveCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            borderColor: cat.isEnabled ? _cardBorder : Colors.grey.shade300,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: cat.isEnabled
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.grey.shade200,
                child: Icon(
                  Icons.category_rounded,
                  color: cat.isEnabled ? AppColors.primary : Colors.grey,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      cat.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: cat.isEnabled ? const Color(0xFF0F172A) : Colors.grey,
                      ),
                    ),
                  ),
                  _buildStatusBadge(
                    label: cat.isEnabled ? 'Enabled' : 'Disabled',
                    color: cat.isEnabled ? AppColors.success : Colors.grey.shade600,
                  ),
                ],
              ),
              subtitle: Text(
                'Display Order: ${cat.displayOrder} • ${cat.productCount} active products on Parsalpanda',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: cat.isEnabled,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) => ctrl.toggleCategory(cat.id, val),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                    tooltip: 'Delete Category',
                    onPressed: () => ctrl.deleteCategory(cat.id),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showAddCategoryDialog(BuildContext context) {
    final nameController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Add Marketplace Category'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: 'Category Name (e.g. Traditional Sweets)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () {
                if (nameController.text.trim().isNotEmpty) {
                  AdminDemoController.instance.addCategory(nameController.text.trim(), 'store');
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Create Category'),
            ),
          ],
        );
      },
    );
  }

  // ----------------------------------------------------
  // 5. HOMEPAGE TAB
  // ----------------------------------------------------
  Widget _buildHomepageTab(AdminDemoController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Dynamic Customer Homepage Section Manager',
          subtitle: 'Configure homepage layout sections, enable seasonal feeds, and adjust marketplace discovery ordering.',
        ),
        ...ctrl.homepageSections.map((sec) {
          return _buildExecutiveCard(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: AppColors.indigo.withValues(alpha: 0.12),
                child: Text(
                  '${sec.displayOrder}',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.indigo),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      sec.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                    ),
                  ),
                  _buildStatusBadge(
                    label: sec.isVisible ? 'Visible' : 'Hidden',
                    color: sec.isVisible ? AppColors.primary : Colors.grey.shade600,
                  ),
                ],
              ),
              subtitle: Text(
                'Component Type: ${sec.sectionType}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              trailing: Switch(
                value: sec.isVisible,
                activeThumbColor: AppColors.primary,
                onChanged: (val) => ctrl.toggleHomepageSection(sec.id, val),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ----------------------------------------------------
  // 6. PROMOTIONS TAB
  // ----------------------------------------------------
  Widget _buildPromotionsTab(AdminDemoController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Banner Campaigns & Store Boosts',
          subtitle: 'Activate promotional hero banners and seasonal marketplace offers.',
          trailing: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showAddPromotionDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Campaign'),
          ),
        ),
        if (ctrl.promotions.isEmpty)
          _buildExecutiveCard(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.campaign_outlined, size: 42, color: Colors.grey.shade400),
                  const SizedBox(height: 10),
                  const Text(
                    'No active promotion campaigns yet',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Click "New Campaign" above to publish a live promotion banner.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          )
        else
          ...ctrl.promotions.map((prom) {
          return _buildExecutiveCard(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.coral.withValues(alpha: 0.14),
                  child: const Icon(Icons.campaign_rounded, color: AppColors.coral),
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
                          Text(prom.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          _buildStatusBadge(
                            label: prom.isActive ? 'Live' : 'Paused',
                            color: prom.isActive ? AppColors.success : Colors.grey.shade600,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Merchant: ${prom.storeName}',
                        style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        prom.discountBannerText,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: prom.isActive,
                  activeThumbColor: AppColors.primary,
                  onChanged: (val) => ctrl.togglePromotion(prom.id, val),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                  tooltip: 'Delete Promotion',
                  onPressed: () => ctrl.deletePromotion(prom.id),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  void _showAddPromotionDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final storeCtrl = TextEditingController(text: 'All Parsalpanda Stores');
    final bannerTextCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Create Promotion Campaign'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Campaign Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: storeCtrl,
                decoration: const InputDecoration(labelText: 'Store / Merchant Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bannerTextCtrl,
                decoration: const InputDecoration(labelText: 'Offer Text (e.g. Flat 15% OFF)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty) {
                  AdminDemoController.instance.addPromotion(
                    title: titleCtrl.text.trim(),
                    storeName: storeCtrl.text.trim(),
                    discountBannerText: bannerTextCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Save Campaign'),
            ),
          ],
        );
      },
    );
  }

  // ----------------------------------------------------
  // 7. CITIES / ZONES TAB
  // ----------------------------------------------------
  Widget _buildCitiesTab(AdminDemoController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Regional Expansion Matrix',
          subtitle: 'Manage operational cities and Parsalpanda delivery coverage zones.',
          trailing: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showAddCityDialog(context),
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: const Text('Add City / Zone'),
          ),
        ),
        ...ctrl.regionalCities.map((city) {
          return _buildExecutiveCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: city.isActive
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.grey.shade200,
                child: Icon(
                  city.isActive ? Icons.location_city_rounded : Icons.location_off_outlined,
                  color: city.isActive ? AppColors.primary : Colors.grey,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      city.cityName,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: city.isActive ? const Color(0xFF0F172A) : Colors.grey.shade700,
                      ),
                    ),
                  ),
                  _buildStatusBadge(
                    label: city.isActive ? 'Active Zone' : 'Planned Expansion',
                    color: city.isActive ? AppColors.success : Colors.grey.shade600,
                  ),
                ],
              ),
              subtitle: Text(
                '${city.province} • ${city.id == 'CITY-1' ? ctrl.activeVendorsCount : city.vendorCount} Active Stores',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              trailing: Switch(
                value: city.isActive,
                activeThumbColor: AppColors.primary,
                onChanged: (val) => ctrl.toggleRegionalCity(city.id, val),
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showAddCityDialog(BuildContext context) {
    final cityCtrl = TextEditingController();
    final provinceCtrl = TextEditingController(text: 'Khyber Pakhtunkhwa');

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('Add Delivery City / Zone'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(labelText: 'City / Zone Name (e.g. Chakdara)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: provinceCtrl,
                decoration: const InputDecoration(labelText: 'Province / Region'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () {
                if (cityCtrl.text.trim().isNotEmpty) {
                  AdminDemoController.instance.addRegionalCity(
                    cityCtrl.text.trim(),
                    provinceCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Add Zone'),
            ),
          ],
        );
      },
    );
  }

  // ----------------------------------------------------
  // 8. SETTINGS TAB
  // ----------------------------------------------------
  Widget _buildSettingsTab(AdminDemoController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Platform Governance & Regional Expansion',
          subtitle: 'Manage marketplace fees, commission defaults, and receiving digital wallets.',
        ),

        _buildExecutiveCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Marketplace Core Configuration',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: Color(0xFF0F172A)),
              ),
              const Divider(height: 24),
              _responsivePair(
                left: _buildSettingsTextField(
                  controller: _baseDeliveryFeeCtrl,
                  label: 'Base Delivery Fee (PKR)',
                  keyboardType: TextInputType.number,
                ),
                right: _buildSettingsTextField(
                  controller: _perKmFeeCtrl,
                  label: 'Per-KM Extra Fee (PKR)',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(height: 12),
              _responsivePair(
                left: _buildSettingsTextField(
                  controller: _freeThresholdCtrl,
                  label: 'Free Delivery Threshold (PKR)',
                  keyboardType: TextInputType.number,
                ),
                right: _buildSettingsTextField(
                  controller: _platformFeeCtrl,
                  label: 'Platform Fee (PKR)',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(height: 12),
              _responsivePair(
                left: _buildSettingsTextField(
                  controller: _commissionCtrl,
                  label: 'Default Commission (%)',
                  keyboardType: TextInputType.number,
                ),
                right: _buildSettingsTextField(
                  controller: _supportPhoneCtrl,
                  label: 'Merchant Support Line',
                ),
              ),
              const Divider(height: 28),
              const Text(
                'Receiving Payment Accounts (JazzCash & EasyPaisa)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 12),
              _responsivePair(
                left: _buildSettingsTextField(
                  controller: _jazzcashTitleCtrl,
                  label: 'JazzCash Account Title',
                ),
                right: _buildSettingsTextField(
                  controller: _jazzcashNumberCtrl,
                  label: 'JazzCash Account Number',
                ),
              ),
              const SizedBox(height: 12),
              _responsivePair(
                left: _buildSettingsTextField(
                  controller: _easypaisaTitleCtrl,
                  label: 'EasyPaisa Account Title',
                ),
                right: _buildSettingsTextField(
                  controller: _easypaisaNumberCtrl,
                  label: 'EasyPaisa Account Number',
                ),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isSavingSettings
                      ? null
                      : () async {
                          setState(() => _isSavingSettings = true);
                          final ok = await ctrl.updateSettings(
                            baseDeliveryFee: double.tryParse(_baseDeliveryFeeCtrl.text.trim()),
                            perKmDeliveryFee: double.tryParse(_perKmFeeCtrl.text.trim()),
                            freeDeliveryThreshold: double.tryParse(_freeThresholdCtrl.text.trim()),
                            platformFee: double.tryParse(_platformFeeCtrl.text.trim()),
                            platformCommissionPercent: double.tryParse(_commissionCtrl.text.trim()),
                            supportPhone: _supportPhoneCtrl.text.trim(),
                            jazzcashTitle: _jazzcashTitleCtrl.text.trim(),
                            jazzcashNumber: _jazzcashNumberCtrl.text.trim(),
                            easypaisaTitle: _easypaisaTitleCtrl.text.trim(),
                            easypaisaNumber: _easypaisaNumberCtrl.text.trim(),
                          );
                          if (mounted) {
                            setState(() {
                              _isSavingSettings = false;
                              if (ok) _settingsEdited = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Platform settings & wallet accounts saved!'
                                      : 'Failed to save platform settings to server.',
                                ),
                                backgroundColor: ok ? AppColors.success : AppColors.error,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: Text(_isSavingSettings ? 'Saving...' : 'Save Platform Settings'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Quick link to Cities / Zones Governance Tab
        _buildExecutiveCard(
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: const Icon(Icons.map_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cities & Regional Coverage',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                    ),
                    Text(
                      '${ctrl.activeCitiesCount} of ${ctrl.regionalCities.length} regional delivery zones currently active.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedTabIndex = 6),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('Manage Cities / Zones'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _responsivePair({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return Row(
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        );
      },
    );
  }

  Widget _buildSettingsTextField({
    required TextEditingController controller,
    required String label,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: (_) => _settingsEdited = true,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  // ----------------------------------------------------
  // GOVERNANCE NOTIFICATIONS MODAL (VENDORS & RIDERS ONLY)
  // ----------------------------------------------------
  void _showAdminNotificationsDialog(BuildContext context, AdminDemoController ctrl) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 580,
            height: 580,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.verified_user_outlined, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Platform Governance Alerts',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Pending vendor/rider onboarding & system notices',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        await MarketplaceDataService.instance.notificationRepo.markAllAsRead(
                          userId: 'ADMIN-ROOT-001',
                        );
                      },
                      icon: const Icon(Icons.done_all, size: 16),
                      label: const Text('Mark all read', style: TextStyle(fontSize: 12)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // Live Pending Partner Summary Action Tiles
                if (ctrl.pendingVendorsCount > 0)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    leading: const Icon(Icons.storefront_rounded, color: AppColors.coral),
                    title: Text(
                      '${ctrl.pendingVendorsCount} Pending Vendor Registration(s)',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    subtitle: const Text('Tap to review and approve merchant storefronts'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () {
                      Navigator.pop(dialogCtx);
                      setState(() => _selectedTabIndex = 1);
                    },
                  ),
                if (ctrl.pendingRidersCount > 0)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    leading: const Icon(Icons.two_wheeler_rounded, color: AppColors.indigo),
                    title: Text(
                      '${ctrl.pendingRidersCount} Pending Rider Verification(s)',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    subtitle: const Text('Tap to inspect CNIC & bike documents'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () {
                      Navigator.pop(dialogCtx);
                      setState(() => _selectedTabIndex = 2);
                    },
                  ),
                if (ctrl.pendingApprovalsCount > 0) const Divider(height: 16),

                Expanded(
                  child: StreamBuilder<List<MarketplaceNotification>>(
                    stream: MarketplaceDataService.instance.notificationRepo.streamNotifications(
                      userId: 'ADMIN-ROOT-001',
                      role: 'admin',
                    ),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final list = (snapshot.data ?? const <MarketplaceNotification>[])
                          .where(_isGovernanceNotification)
                          .toList();
                      if (list.isEmpty) {
                        return const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.notifications_none, size: 48, color: AppColors.textTertiary),
                              SizedBox(height: 12),
                              Text(
                                'No governance alerts',
                                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = list[index];
                          final isUnread = !item.isRead;
                          final priorityColor = item.priority == NotificationPriority.urgent
                              ? AppColors.coral
                              : (item.priority == NotificationPriority.high
                                  ? Colors.orange
                                  : AppColors.primary);

                          return ListTile(
                            tileColor: isUnread
                                ? AppColors.primary.withValues(alpha: 0.05)
                                : Colors.transparent,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: priorityColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                item.type == NotificationType.newRiderKyc
                                    ? Icons.two_wheeler_outlined
                                    : Icons.storefront_outlined,
                                color: priorityColor,
                                size: 20,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                                      fontSize: 14,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${item.createdAt.hour.toString().padLeft(2, '0')}:${item.createdAt.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                item.body,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ),
                            onTap: () async {
                              if (isUnread) {
                                await MarketplaceDataService.instance.notificationRepo.markAsRead(item.id);
                              }
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
