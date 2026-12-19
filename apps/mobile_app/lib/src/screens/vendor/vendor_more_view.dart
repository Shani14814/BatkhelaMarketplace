import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import '../../data/vendor_demo_data.dart';
import '../../widgets/language_selector_sheet.dart';

class VendorMoreView extends StatelessWidget {
  const VendorMoreView({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        VendorDemoController.instance,
        LocaleController.instance,
      ]),
      builder: (context, _) {
        final ctrl = VendorDemoController.instance;

        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: const Text(
              'Store Operations & Hub',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Section 1: Rider Network Management
              _buildRiderManagementSection(context, ctrl),
              const SizedBox(height: 16),

              // Section 2: Store Performance Analytics
              _buildAnalyticsSection(context, ctrl),
              const SizedBox(height: 16),

              // Section 3: Vendor Support & Merchant Tools
              _buildMerchantSupportSection(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRiderManagementSection(BuildContext context, VendorDemoController ctrl) {
    final yourRiders = ctrl.yourAssignedRiders;
    final platformRiders = ctrl.allAndNearbyPlatformRiders;
    final totalActive = yourRiders.length + platformRiders.length;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.two_wheeler_outlined, color: AppColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Rider Hub',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$totalActive Approved',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Live Super Admin-verified Parsalpanda riders ready for order dispatch. Rider approvals are governed centrally by Super Admin.',
              style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.3),
            ),
            const Divider(height: 24, color: Color(0xFFF1F5F9)),

            // Section 1: Your Assigned Riders
            Row(
              children: [
                const Icon(Icons.verified_user_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Your Assigned Riders',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF0F172A)),
                  ),
                ),
                Text(
                  '${yourRiders.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (yourRiders.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'No dedicated store riders assigned yet. You can dispatch any Free or Nearby platform rider below.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              )
            else
              ...yourRiders.map((rider) => _buildRiderHubCard(ctrl, rider, isOwnStoreRider: true)),

            const SizedBox(height: 16),

            // Section 2: All & Nearby Riders
            Row(
              children: [
                const Icon(Icons.radar_rounded, size: 16, color: AppColors.indigo),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'All & Nearby Riders',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF0F172A)),
                  ),
                ),
                Text(
                  '${platformRiders.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.indigo),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (platformRiders.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'No other approved platform riders online right now.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              )
            else
              ...platformRiders.map((rider) => _buildRiderHubCard(ctrl, rider, isOwnStoreRider: false)),
          ],
        ),
      ),
    );
  }

  Widget _buildRiderHubCard(
    VendorDemoController ctrl,
    DemoRiderApplication rider, {
    required bool isOwnStoreRider,
  }) {
    final distKm = ctrl.distanceFromStoreKm(rider);
    final isNearby = distKm != null && distKm <= 5.0;

    final Color statusColor;
    final String statusLabel;
    if (rider.isOutForDelivery) {
      statusColor = const Color(0xFFD97706);
      statusLabel = 'Out for Delivery';
    } else if (rider.isOffline) {
      statusColor = const Color(0xFF64748B);
      statusLabel = 'Offline';
    } else {
      statusColor = AppColors.success;
      statusLabel = 'Free';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOwnStoreRider ? AppColors.primary.withAlpha(10) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOwnStoreRider ? AppColors.primary.withAlpha(55) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: statusColor.withAlpha(28),
                child: Icon(Icons.two_wheeler_rounded, color: statusColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          rider.name,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        if (isOwnStoreRider)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(24),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Your Store Rider',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        if (isNearby)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.indigo.withAlpha(22),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Nearby',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.indigo,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rider.phone.isNotEmpty
                          ? '${rider.vehicleType} • ${rider.phone}'
                          : rider.vehicleType,
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withAlpha(90)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (rider.locationName != null || distKm != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    [
                      if (rider.locationName != null && rider.locationName!.isNotEmpty)
                        rider.locationName!,
                      if (distKm != null) '${distKm.toStringAsFixed(1)} km from shop',
                    ].join(' • '),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnalyticsSection(BuildContext context, VendorDemoController ctrl) {
    final validOrders = ctrl.storeOrders
        .where((o) => o.status != OrderStatus.cancelled)
        .toList();
    final totalRevenue = validOrders.fold(0.0, (sum, o) => sum + o.subtotal);
    final avgOrderValue = validOrders.isEmpty ? 0.0 : totalRevenue / validOrders.length;
    final totalItemsSold = validOrders.fold(
      0,
      (sum, o) => sum + o.items.fold(0, (iSum, item) => iSum + item.quantity),
    );
    final commissionPct = CartController.instance.defaultCommissionPercent;
    final estimatedCommission = totalRevenue * (commissionPct / 100.0);

    final itemStats = <String, ({int orders, int qty, double revenue})>{};
    for (final ord in validOrders) {
      for (final item in ord.items) {
        final prev = itemStats[item.productName];
        itemStats[item.productName] = (
          orders: (prev?.orders ?? 0) + 1,
          qty: (prev?.qty ?? 0) + item.quantity,
          revenue: (prev?.revenue ?? 0.0) + item.totalPrice,
        );
      }
    }
    final topEntries = itemStats.entries.toList()
      ..sort((a, b) => b.value.revenue.compareTo(a.value.revenue));
    final topThree = topEntries.take(3).toList();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics_outlined, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  'Sales & Operational Insights',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.softCyan.withAlpha(45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Avg Order Value', style: TextStyle(fontSize: 11, color: Colors.black54)),
                        const SizedBox(height: 4),
                        Text(
                          'PKR ${avgOrderValue.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${validOrders.length} active store orders',
                          style: TextStyle(fontSize: 10, color: Colors.green.shade700, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.indigo.withAlpha(15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Items Sold', style: TextStyle(fontSize: 11, color: Colors.black54)),
                        const SizedBox(height: 4),
                        Text(
                          '$totalItemsSold Items',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.indigo),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Est. fee (${commissionPct.toStringAsFixed(1)}%): PKR ${estimatedCommission.toStringAsFixed(0)}',
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24, color: Color(0xFFF1F5F9)),
            const Text(
              'Top Selling Items Today',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (topThree.isEmpty)
              Text(
                'No synced item sales yet for ${ctrl.store.name}.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              )
            else
              ...topThree.asMap().entries.map((entry) {
                final rank = entry.key + 1;
                final item = entry.value;
                return _buildTopItemRow(
                  '$rank. ${item.key}',
                  '${item.value.qty} sold',
                  'PKR ${item.value.revenue.toStringAsFixed(0)}',
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildTopItemRow(String name, String volume, String revenue) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
          Text(volume, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          const SizedBox(width: 16),
          Text(revenue, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary)),
        ],
      ),
    );
  }

  Widget _buildMerchantSupportSection(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      color: Colors.white,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.support_agent, color: AppColors.primary),
            title: const Text('Parsalpanda Merchant Helpline', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text('Direct phone support for Parsalpanda vendors', style: TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Dialing Parsalpanda Merchant Support (+92 932 410000)...')),
              );
            },
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          ListTile(
            leading: const Icon(Icons.language, color: AppColors.primary),
            title: Text(LocaleController.instance.tr('lang_title'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text(
              LocaleController.instance.isUrdu ? LocaleController.instance.tr('lang_current_ur') : LocaleController.instance.tr('lang_current_en'),
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Text(
              LocaleController.instance.currentLanguageLabel,
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            onTap: () => showAppLanguageSelector(context),
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppColors.error),
            title: const Text(
              'Sign Out',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.error),
            ),
            subtitle: const Text('Log out of merchant portal', style: TextStyle(fontSize: 12)),
            onTap: () async {
              await AuthService.instance.signOut();
              if (!context.mounted) return;
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }
}
