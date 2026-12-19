import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import '../../data/vendor_demo_data.dart';
import '../../widgets/notification_inbox_sheet.dart';
import 'vendor_order_detail_screen.dart';
import 'vendor_products_view.dart';
import 'vendor_business_view.dart';
import 'vendor_more_view.dart';

class VendorDashboardScreen extends StatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    final ctrl = VendorDemoController.instance;
    final profile = AuthService.instance.currentProfile;
    if (profile != null &&
        profile.role == UserRole.vendor &&
        !profile.id.startsWith('demo-role-') &&
        profile.storeId != null &&
        profile.storeId!.isNotEmpty) {
      ctrl.lockToAuthenticatedStore(
        storeId: profile.storeId,
        notify: false,
      );
    }
    MarketplaceDataService.instance.notificationController.initSession(
      userId: profile?.id ?? ctrl.activeStoreId,
      role: 'vendor',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        VendorDemoController.instance,
        LocaleController.instance,
      ]),
      builder: (context, _) {
        final ctrl = VendorDemoController.instance;
        final l10n = LocaleController.instance;

        return Scaffold(
          backgroundColor: const Color(0xFFFAF6F0),
          body: IndexedStack(
            index: _currentIndex,
            children: [
              _buildDashboardTab(context, ctrl),
              _buildOrdersTab(context, ctrl),
              const VendorProductsView(),
              const VendorBusinessView(),
              const VendorMoreView(),
            ],
          ),
          bottomNavigationBar: MarketplaceBottomNav(
            currentIndex: _currentIndex,
            onDestinationSelected: (index) => setState(() => _currentIndex = index),
            destinations: [
              MarketplaceNavDestination(
                icon: Icons.dashboard_outlined,
                activeIcon: Icons.dashboard,
                label: l10n.tr('nav_dashboard'),
              ),
              MarketplaceNavDestination(
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long,
                label: l10n.tr('nav_orders'),
                badgeCount: ctrl.pendingOrdersCount > 0 ? ctrl.pendingOrdersCount : null,
              ),
              MarketplaceNavDestination(
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2,
                label: l10n.tr('nav_products'),
              ),
              MarketplaceNavDestination(
                icon: Icons.storefront_outlined,
                activeIcon: Icons.storefront,
                label: l10n.tr('nav_business'),
              ),
              MarketplaceNavDestination(
                icon: Icons.more_horiz,
                activeIcon: Icons.more_horiz,
                label: l10n.tr('nav_more'),
                badgeCount: ctrl.riderApplications.where((r) => r.status == RiderApplicationStatus.pending).isNotEmpty
                    ? ctrl.riderApplications.where((r) => r.status == RiderApplicationStatus.pending).length
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------
  // TAB 0: DASHBOARD
  // ----------------------------------------------------
  Widget _buildDashboardTab(BuildContext context, VendorDemoController ctrl) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F0),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 16,
        toolbarHeight: 70,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ctrl.store.logoUrl != null && ctrl.store.logoUrl!.isNotEmpty
                  ? Image.network(
                      ctrl.store.logoUrl!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(20),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.storefront, color: AppColors.primary, size: 24),
                      ),
                    )
                  : Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.storefront, color: AppColors.primary, size: 24),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ctrl.store.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: ctrl.store.isOpen ? AppColors.success : AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        ctrl.store.isOpen ? 'ONLINE • Accepting Orders' : 'OFFLINE • Paused',
                        style: TextStyle(
                          fontSize: 11,
                          color: ctrl.store.isOpen ? AppColors.primary : AppColors.error,
                          fontWeight: FontWeight.bold,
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
              final unreadCount = snapshot.data ?? 0;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
                    onPressed: () => NotificationInboxSheet.show(
                      context,
                      userId: AuthService.instance.currentProfile?.id ?? ctrl.activeStoreId,
                      role: 'vendor',
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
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
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Row(
              children: [
                Switch(
                  value: ctrl.store.isOpen,
                  activeThumbColor: AppColors.primary,
                  activeTrackColor: AppColors.softCyan,
                  onChanged: (val) {
                    ctrl.toggleStoreOpenStatus(val);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.primaryDark,
                        content: Text(val
                            ? 'Store is ONLINE & visible to Batkhela customers'
                            : 'Store is OFFLINE. New orders are paused.'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Store Status Banner
          _buildStoreStatusBanner(context, ctrl),
          const SizedBox(height: 16),

          // Operational KPI Metrics (4 Cards Grid in 2x2)
          Row(
            children: [
              Expanded(
                child: KpiCard(
                  title: "Today's Sales",
                  value: 'PKR ${ctrl.todayRevenue.toStringAsFixed(0)}',
                  trend: '+18% vs yesterday',
                  isPositive: true,
                  icon: Icons.payments_outlined,
                  iconColor: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KpiCard(
                  title: 'Active Orders',
                  value: '${ctrl.activeOrdersCount}',
                  trend: ctrl.pendingOrdersCount > 0
                      ? '${ctrl.pendingOrdersCount} urgent pending'
                      : 'All in preparation',
                  isPositive: ctrl.pendingOrdersCount == 0,
                  icon: Icons.receipt_long_outlined,
                  iconColor: AppColors.indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KpiCard(
                  title: 'Store Rating',
                  value: '${ctrl.store.rating} ★',
                  trend: '${ctrl.store.reviewCount} verified reviews',
                  isPositive: true,
                  icon: Icons.star_rounded,
                  iconColor: AppColors.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KpiCard(
                  title: 'Active Menu Items',
                  value: '${ctrl.products.where((p) => p.isAvailable).length} / ${ctrl.products.length}',
                  trend: 'All in stock & live',
                  isPositive: true,
                  icon: Icons.restaurant_menu,
                  iconColor: AppColors.coral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Quick Operations Section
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
                  label: LocaleController.instance.tr('vendor_orders_queue'),
                  icon: Icons.receipt_long,
                  badgeCount: ctrl.pendingOrdersCount > 0 ? ctrl.pendingOrdersCount : null,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: VendorQuickActionButton(
                  label: LocaleController.instance.tr('vendor_add_product'),
                  icon: Icons.add_box_outlined,
                  onTap: () => setState(() => _currentIndex = 2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: VendorQuickActionButton(
                  label: LocaleController.instance.tr('vendor_store_profile'),
                  icon: Icons.storefront_outlined,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: VendorQuickActionButton(
                  label: LocaleController.instance.tr('vendor_riders_hub'),
                  icon: Icons.two_wheeler_outlined,
                  badgeCount: ctrl.riderApplications.where((r) => r.status == RiderApplicationStatus.pending).isNotEmpty
                      ? ctrl.riderApplications.where((r) => r.status == RiderApplicationStatus.pending).length
                      : null,
                  onTap: () => setState(() => _currentIndex = 4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Urgent Action Banner if orders are pending
          if (ctrl.pendingOrdersCount > 0) ...[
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
                    child: const Icon(Icons.notifications_active, color: AppColors.coral, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${ctrl.pendingOrdersCount} New Orders Awaiting Acceptance',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.coral, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Review and accept to notify kitchen and dispatch riders immediately.',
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
                    child: const Text('View All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Recent Live Orders Header & Preview List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Live Orders',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  letterSpacing: -0.2,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _currentIndex = 1),
                icon: const Icon(Icons.arrow_forward, size: 16, color: AppColors.primary),
                label: const Text(
                  'View Queue',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...ctrl.storeOrders.take(3).map((order) => _buildVendorOrderCard(context, order)),
        ],
      ),
    );
  }

  Widget _buildStoreStatusBanner(BuildContext context, VendorDemoController ctrl) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ctrl.store.isOpen ? AppColors.softCyan.withAlpha(45) : AppColors.error.withAlpha(15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ctrl.store.isOpen ? AppColors.primary.withAlpha(40) : AppColors.error.withAlpha(40),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ctrl.store.isOpen ? AppColors.primary.withAlpha(20) : AppColors.error.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: Icon(
              ctrl.store.isOpen ? Icons.check_circle_outline : Icons.pause_circle_outline,
              color: ctrl.store.isOpen ? AppColors.primary : AppColors.error,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ctrl.store.isOpen ? 'Store Active on Parsalpanda' : 'Store is Closed to Customers',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: ctrl.store.isOpen ? AppColors.primary : AppColors.error,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ctrl.store.isOpen
                      ? 'Live at: ${ctrl.store.address} • Instant orders active'
                      : 'Switch toggle to re-open during operational hours.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // TAB 1: ORDERS MANAGEMENT QUEUE
  Widget _buildOrdersTab(BuildContext context, VendorDemoController ctrl) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Order Management',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFC8102E)),
          ),
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Color(0xFFC8102E),
            unselectedLabelColor: Colors.grey,
            indicatorColor: Color(0xFFC8102E),
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            unselectedLabelStyle: TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
            tabs: [
              Tab(text: 'All Orders'),
              Tab(text: 'New (Pending)'),
              Tab(text: 'Preparing'),
              Tab(text: 'Ready for Rider'),
              Tab(text: 'Completed'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildOrdersFilteredList(context, ctrl.storeOrders, stageName: 'All Orders'),
            _buildOrdersFilteredList(context, ctrl.storeOrders.where((o) => o.status == OrderStatus.placed).toList(), stageName: 'New Pending'),
            _buildOrdersFilteredList(
                context, ctrl.storeOrders.where((o) => o.status == OrderStatus.accepted || o.status == OrderStatus.preparing).toList(), stageName: 'Preparing / Cooking'),
            _buildOrdersFilteredList(
                context,
                ctrl.storeOrders.where((o) => o.status == OrderStatus.readyForPickup || o.status == OrderStatus.outForDelivery).toList(),
                stageName: 'Ready / Out for Delivery'),
            _buildOrdersFilteredList(
                context, ctrl.storeOrders.where((o) => o.status == OrderStatus.delivered || o.status == OrderStatus.cancelled).toList(), stageName: 'Completed / Historical'),
          ],
        ),
      ),
    );
  }

  Widget _buildOrdersFilteredList(BuildContext context, List<MarketplaceOrder> list, {String stageName = 'this stage'}) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: const Color(0xFFC8102E).withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.receipt_long_outlined, size: 34, color: Color(0xFFC8102E)),
              ),
              const SizedBox(height: 16),
              Text(
                'No orders in $stageName',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Incoming customer orders will appear here automatically with instant operational alerts.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13, height: 1.3),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _buildVendorOrderCard(context, list[index]),
    );
  }

  Widget _buildVendorOrderCard(BuildContext context, MarketplaceOrder order) {
    final isVendorSelf = order.deliveryAssignmentType == 'vendor_self';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VendorOrderDetailScreen(order: order),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Order Number & Status Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order #${order.orderNumber ?? order.id}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                  ),
                  MarketplaceStatusBadge.fromOrderStatus(order.status),
                ],
              ),
              const SizedBox(height: 8),

              // Customer & Location Area
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 15, color: Color(0xFFC8102E)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Customer: ${order.customerId} • ${order.deliveryAddress}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                    ),
                  ),
                ],
              ),

              // Delivery Assignment Badge (Self-Delivery vs Assigned Rider)
              if (order.assignedRiderName != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isVendorSelf
                        ? const Color(0xFFFEF3C7)
                        : AppColors.primary.withAlpha(18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isVendorSelf
                          ? const Color(0xFFF59E0B)
                          : AppColors.primary.withAlpha(50),
                    ),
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
                              ? 'Khud Deliver (Self): ${order.assignedRiderName}'
                              : 'Assigned to: ${order.assignedRiderName}',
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

              // Items Summary
              if (order.items.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF6F0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.items.map((i) => '${i.quantity}x ${i.productName}').join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade800, fontWeight: FontWeight.w600),
                  ),
                ),
              ],

              // Customer Special Notes
              if (order.customerNotes != null && order.customerNotes!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.coral.withAlpha(15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.coral.withAlpha(40)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.notes, size: 14, color: AppColors.coral),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Note: ${order.customerNotes}',
                          style: const TextStyle(fontSize: 11, color: AppColors.coral, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const Divider(height: 24, color: Color(0xFFF1F5F9)),

              // Price & Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Amount', style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                      Text(
                        'PKR ${order.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFC8102E),
                        ),
                      ),
                    ],
                  ),
                  Flexible(child: _buildInlineActionButtons(context, order)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showOrderActionFeedback(BuildContext context, String? error, String successMessage, {Color? successColor}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error != null ? AppColors.error : (successColor ?? AppColors.success),
        content: Text(error ?? successMessage),
      ),
    );
  }

  Widget _buildInlineActionButtons(BuildContext context, MarketplaceOrder order) {
    final ctrl = VendorDemoController.instance;
    if (ctrl.updatingOrderId == order.id) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary),
        ),
      );
    }

    if (order.status == OrderStatus.placed) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.rejectOrder(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(context, err, 'Order Rejected.');
            },
            child: const Text('Reject', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC8102E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.acceptOrder(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(context, err, 'Order Accepted! Kitchen preparing.');
            },
            child: const Text('Accept', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      );
    } else if (order.status == OrderStatus.accepted) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.end,
        children: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.indigo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.startPreparing(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(context, err, 'Order is now cooking in kitchen!');
            },
            child: const Text('Start Cooking', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showDeliveryAssignmentSheet(context, order),
            icon: const Icon(Icons.two_wheeler_rounded, size: 15),
            label: const Text('Assign Rider', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      );
    } else if (order.status == OrderStatus.preparing) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.end,
        children: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.markReadyForPickup(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(context, err, 'Order marked Ready! Choose Self-Delivery or Rider.');
            },
            child: const Text('Mark Ready', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC8102E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showDeliveryAssignmentSheet(context, order),
            icon: const Icon(Icons.two_wheeler_rounded, size: 15),
            label: const Text('Khud / Assign', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      );
    } else if (order.status == OrderStatus.readyForPickup) {
      final hasAssignedRider = order.assignedRiderId != null &&
          order.assignedRiderId!.trim().isNotEmpty &&
          order.deliveryAssignmentType != 'vendor_self';

      if (hasAssignedRider) {
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.success.withAlpha(24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.success.withAlpha(90)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 15),
                  const SizedBox(width: 5),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: Text(
                      'Rider Assigned: ${order.assignedRiderName ?? 'Rider'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF047857),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _showDeliveryAssignmentSheet(context, order),
              child: const Text('Change', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ],
        );
      }

      return Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.end,
        children: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC8102E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.assignOrderToVendorSelf(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(
                context,
                err,
                'Assigned to Vendor Self-Delivery! Your live GPS is now broadcasting to Customer.',
                successColor: const Color(0xFFC8102E),
              );
            },
            icon: const Icon(Icons.storefront_rounded, size: 15),
            label: const Text('Khud Le Jaye (Self)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => _showDeliveryAssignmentSheet(context, order),
            icon: const Icon(Icons.person_pin_circle_outlined, size: 15),
            label: const Text('Assign Rider', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      );
    } else if (order.status == OrderStatus.outForDelivery) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.end,
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFC8102E),
              side: const BorderSide(color: Color(0xFFC8102E)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              await ctrl.broadcastVendorSelfDeliveryGps(order.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Live GPS location updated on Customer Map!')),
              );
            },
            icon: const Icon(Icons.my_location, size: 14),
            label: const Text('Send GPS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final err = await ctrl.markOrderDeliveredByVendor(order.id);
              if (!context.mounted) return;
              _showOrderActionFeedback(context, err, 'Order Marked as Delivered!');
            },
            icon: const Icon(Icons.check_circle_outline, size: 15),
            label: const Text('Delivered', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      );
    }
    return const Icon(Icons.chevron_right, color: AppColors.textTertiary);
  }

  /// Modal Sheet allowing Vendor to assign the order to HIMSELF ("Khud Le Jayein / Self-Delivery")
  /// OR assign it to Your Assigned Riders or All & Nearby Approved Parsalpanda Riders.
  void _showDeliveryAssignmentSheet(BuildContext context, MarketplaceOrder order) {
    final ctrl = VendorDemoController.instance;
    final yourRiders = ctrl.yourAssignedRiders;
    final platformRiders = ctrl.allAndNearbyPlatformRiders;
    final hasAnyRiders = yourRiders.isNotEmpty || platformRiders.isNotEmpty;

    Widget buildRiderTile(
      BuildContext ctx,
      DemoRiderApplication rider,
      String? assigningTargetId,
      void Function(void Function()) setSheetState, {
      required bool isOwnStoreRider,
    }) {
      final isCurrent = order.assignedRiderId == rider.id;
      final isThisAssigning = assigningTargetId == rider.id;
      final distKm = ctrl.distanceFromStoreKm(rider);
      final isNearby = distKm != null && distKm <= 5.0;
      final Color statusColor = rider.isOutForDelivery
          ? const Color(0xFFD97706)
          : (rider.isOffline ? const Color(0xFF64748B) : AppColors.success);
      final String statusLabel = rider.isOutForDelivery
          ? 'Out for Delivery'
          : (rider.isOffline ? 'Offline' : 'Free');

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: isCurrent ? AppColors.success.withAlpha(18) : const Color(0xFFFAF6F0),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent
                ? AppColors.success
                : (isOwnStoreRider ? AppColors.primary.withAlpha(70) : const Color(0xFFE2E8F0)),
          ),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: CircleAvatar(
            backgroundColor: statusColor.withAlpha(24),
            child: Icon(Icons.two_wheeler_rounded, color: statusColor, size: 20),
          ),
          title: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                rider.name,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: statusColor),
                ),
              ),
              if (isNearby)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.indigo.withAlpha(22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Nearby',
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.indigo),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            [
              rider.vehicleType,
              if (rider.phone.isNotEmpty) rider.phone,
              if (distKm != null) '${distKm.toStringAsFixed(1)} km',
              if (rider.locationName != null && rider.locationName!.isNotEmpty) rider.locationName!,
            ].join(' • '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          trailing: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrent ? AppColors.success : AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: assigningTargetId != null
                ? null
                : () async {
                    setSheetState(() => assigningTargetId = rider.id);
                    final err = await ctrl.assignOrderToRider(
                      order.id,
                      riderId: rider.id,
                      riderName: rider.name,
                      riderPhone: rider.phone,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!context.mounted) return;
                    _showOrderActionFeedback(
                      context,
                      err,
                      'Order assigned to ${rider.name} successfully!',
                    );
                  },
            child: isThisAssigning
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : Text(
                    isCurrent ? 'Assigned' : 'Assign',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
          ),
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String? assigningTargetId;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.all(20),
              child: SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Assign Delivery for Order #${order.orderNumber ?? order.id}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Deliver yourself (Self-Delivery), pick Your Assigned Rider, or assign any Free / Nearby Parsalpanda Rider.',
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 16),

                      // OPTION 1: VENDOR SELF-DELIVERY ("Khud Le Jayein")
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFC8102E), Color(0xFF8B0018)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFC8102E).withAlpha(65),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(35),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 26),
                          ),
                          title: const Text(
                            'Khud Deliver Karein (Assign to Vendor Self)',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14.5),
                          ),
                          subtitle: Text(
                            '${ctrl.store.name} khud ye order customer ko le kar jayega (Live GPS ON)',
                            style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 11.5),
                          ),
                          trailing: assigningTargetId == '_self_'
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                                )
                              : Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'Start Self',
                                    style: TextStyle(
                                      color: Color(0xFFC8102E),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                          onTap: assigningTargetId != null
                              ? null
                              : () async {
                                  setSheetState(() => assigningTargetId = '_self_');
                                  final err = await ctrl.assignOrderToVendorSelf(order.id);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (!context.mounted) return;
                                  _showOrderActionFeedback(
                                    context,
                                    err,
                                    'Order #${order.orderNumber ?? order.id} assigned to ${ctrl.store.name} (Self-Delivery)! Live GPS ON.',
                                    successColor: const Color(0xFFC8102E),
                                  );
                                },
                        ),
                      ),

                      const SizedBox(height: 18),

                      if (!hasAnyRiders) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.radar_rounded, color: AppColors.primary, size: 20),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'No approved riders registered yet',
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'You can broadcast this order to all Parsalpanda riders or use Self-Delivery above.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: assigningTargetId != null
                                      ? null
                                      : () async {
                                          setSheetState(() => assigningTargetId = 'broadcast');
                                          final err = await ctrl.assignOrderToRider(
                                            order.id,
                                            riderId: 'broadcast',
                                            riderName: 'Available Parsalpanda Riders',
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          if (!context.mounted) return;
                                          _showOrderActionFeedback(
                                            context,
                                            err,
                                            'Order broadcast to Available Parsalpanda Riders successfully!',
                                          );
                                        },
                                  icon: assigningTargetId == 'broadcast'
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                        )
                                      : const Icon(Icons.campaign_rounded, size: 18),
                                  label: const Text('Broadcast to Available Riders', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        if (yourRiders.isNotEmpty) ...[
                          const Text(
                            'YOUR ASSIGNED RIDERS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...yourRiders.map(
                            (r) => buildRiderTile(
                              ctx,
                              r,
                              assigningTargetId,
                              setSheetState,
                              isOwnStoreRider: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (platformRiders.isNotEmpty) ...[
                          const Text(
                            'ALL & NEARBY RIDERS (FREE FIRST)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...platformRiders.map(
                            (r) => buildRiderTile(
                              ctx,
                              r,
                              assigningTargetId,
                              setSheetState,
                              isOwnStoreRider: false,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
