import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/vendor_demo_data.dart';

class VendorOrderDetailScreen extends StatelessWidget {
  final MarketplaceOrder order;

  const VendorOrderDetailScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: VendorDemoController.instance,
      builder: (context, _) {
        // Fetch current live order from controller if updated
        final liveOrder = VendorDemoController.instance.orders.firstWhere(
          (o) => o.id == order.id,
          orElse: () => order,
        );

        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          appBar: AppBar(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.primary,
            elevation: 0,
            title: Text(
              'Order #${liveOrder.orderNumber ?? liveOrder.id}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Center(
                  child: MarketplaceStatusBadge.fromOrderStatus(liveOrder.status),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // Delivery & Customer Card
              _buildCustomerCard(context, liveOrder),
              const SizedBox(height: 16),

              // Items Ordered
              _buildItemsCard(context, liveOrder),
              const SizedBox(height: 16),

              // Order Summary / Payment
              _buildPaymentSummaryCard(context, liveOrder),
              const SizedBox(height: 16),

              // Delivery Assignment & Self-Delivery Control Card
              _buildDeliveryAssignmentCard(context, liveOrder),
              const SizedBox(height: 16),

              // Status Timeline / Instructions
              _buildTimelineCard(context, liveOrder),
              const SizedBox(height: 24),
            ],
          ),
          bottomNavigationBar: _buildBottomActionBar(context, liveOrder),
        );
      },
    );
  }

  Widget _buildCustomerCard(BuildContext context, MarketplaceOrder liveOrder) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withAlpha(20)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.softCyan.withAlpha(50),
                  child: const Icon(Icons.person, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customer ${liveOrder.customerId}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'Parsalpanda Customer',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.phone, color: AppColors.primary),
                  tooltip: 'Call Customer',
                  onPressed: () async {
                    final rawPhone = liveOrder.customerPhone?.trim() ?? '';
                    if (rawPhone.isEmpty || rawPhone.contains('*')) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Direct customer phone is only available on active orders.'),
                        ),
                      );
                      return;
                    }
                    final clean = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                    final uri = Uri(scheme: 'tel', path: clean);
                    try {
                      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Dial $rawPhone on your phone')),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Dial $rawPhone on your phone')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 20, color: AppColors.coral),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Delivery Address',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        liveOrder.deliveryAddress,
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (liveOrder.customerNotes != null && liveOrder.customerNotes!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.coral.withAlpha(15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.coral.withAlpha(40)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.note_alt_outlined, size: 18, color: AppColors.coral),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Special Note: ${liveOrder.customerNotes}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemsCard(BuildContext context, MarketplaceOrder liveOrder) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withAlpha(20)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ordered Items',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (liveOrder.items.isEmpty)
              const Text('Standard catalog order')
            else
              ...liveOrder.items.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(20),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${item.quantity}x',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.productName,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                      Text(
                        'PKR ${item.totalPrice.toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentSummaryCard(BuildContext context, MarketplaceOrder liveOrder) {
    final methodLabel = liveOrder.paymentMethod.toLowerCase() == 'easypaisa'
        ? 'EasyPaisa'
        : (liveOrder.paymentMethod.toLowerCase() == 'jazzcash'
            ? 'JazzCash'
            : liveOrder.paymentMethod.replaceAll('_', ' ').toUpperCase());
    final payStatusLower = liveOrder.paymentStatus.toLowerCase();
    final Color statusColor = payStatusLower == 'verified' || payStatusLower == 'paid'
        ? const Color(0xFF15803D)
        : (payStatusLower == 'rejected' ? AppColors.error : const Color(0xFFD97706));

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withAlpha(20)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Payment & Bill Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    liveOrder.paymentStatus.replaceAll('_', ' ').toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildPriceRow('Payment Method', methodLabel),
            if (liveOrder.paymentTid != null && liveOrder.paymentTid!.isNotEmpty) ...[
              const SizedBox(height: 6),
              _buildPriceRow('Transaction ID (TID)', liveOrder.paymentTid!),
            ],
            const SizedBox(height: 6),
            _buildPriceRow('Items Subtotal', 'PKR ${liveOrder.subtotal.toStringAsFixed(0)}'),
            const SizedBox(height: 6),
            _buildPriceRow('Delivery Fee', 'PKR ${liveOrder.deliveryFee.toStringAsFixed(0)}'),
            const SizedBox(height: 6),
            _buildPriceRow('Platform Fee', 'PKR ${liveOrder.platformFee.toStringAsFixed(0)}'),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Amount',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'PKR ${liveOrder.totalAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            if (liveOrder.paymentProofUrl != null && liveOrder.paymentProofUrl!.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Customer Payment Screenshot',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dCtx) => Dialog(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.network(
                            liveOrder.paymentProofUrl!,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text('Unable to load payment proof image'),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dCtx),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: Image.network(
                      liveOrder.paymentProofUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.grey.shade100,
                        alignment: Alignment.center,
                        child: Text(
                          'Proof: ${liveOrder.paymentProofUrl}',
                          style: const TextStyle(fontSize: 11, color: Colors.black54),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (payStatusLower == 'pending_verification' ||
                (liveOrder.paymentTid != null && liveOrder.paymentTid!.isNotEmpty)) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: payStatusLower == 'rejected'
                          ? null
                          : () async {
                              final ok = await VendorDemoController.instance.verifyOrderPayment(
                                liveOrder.id,
                                'rejected',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'Payment marked REJECTED'
                                        : 'Failed to update payment status'),
                                    backgroundColor: ok ? AppColors.error : Colors.black87,
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Reject Payment', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: payStatusLower == 'verified'
                          ? null
                          : () async {
                              final ok = await VendorDemoController.instance.verifyOrderPayment(
                                liveOrder.id,
                                'verified',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'Payment VERIFIED successfully!'
                                        : 'Failed to verify payment'),
                                    backgroundColor: ok ? const Color(0xFF15803D) : AppColors.error,
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.verified_rounded, size: 16),
                      label: const Text('Verify Payment', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineCard(BuildContext context, MarketplaceOrder liveOrder) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primary.withAlpha(20)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Order Timeline',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildTimelineStep(
              title: 'Order Placed',
              subtitle: 'Customer sent order via Parsalpanda',
              isCompleted: true,
            ),
            _buildTimelineStep(
              title: 'Order Accepted & Kitchen Assigned',
              subtitle: 'Vendor confirmed kitchen slot',
              isCompleted: liveOrder.status != OrderStatus.placed && liveOrder.status != OrderStatus.cancelled,
            ),
            _buildTimelineStep(
              title: 'Food Preparation',
              subtitle: 'Order is being cooked/packed in store',
              isCompleted: liveOrder.status == OrderStatus.preparing ||
                  liveOrder.status == OrderStatus.readyForPickup ||
                  liveOrder.status == OrderStatus.outForDelivery ||
                  liveOrder.status == OrderStatus.delivered,
            ),
            _buildTimelineStep(
              title: 'Ready for Rider Pickup',
              subtitle: 'Packed with receipt & assigned to Parsalpanda Rider network',
              isCompleted: liveOrder.status == OrderStatus.readyForPickup ||
                  liveOrder.status == OrderStatus.outForDelivery ||
                  liveOrder.status == OrderStatus.delivered,
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineStep({
    required String title,
    required String subtitle,
    required bool isCompleted,
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isCompleted ? AppColors.primary : Colors.grey.shade400,
              size: 20,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 30,
                color: isCompleted ? AppColors.primary : Colors.grey.shade300,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isCompleted ? Colors.black87 : Colors.grey.shade500,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ],
    );
  }

  void _showActionFeedback(BuildContext context, String? error, String successMessage, {Color? successColor}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error != null ? AppColors.error : (successColor ?? AppColors.success),
        content: Text(error ?? successMessage),
      ),
    );
  }

  void _showRiderPickerSheet(BuildContext context, MarketplaceOrder liveOrder) {
    final ctrl = VendorDemoController.instance;
    final yourRiders = ctrl.yourAssignedRiders;
    final platformRiders = ctrl.allAndNearbyPlatformRiders;
    final hasAnyRiders = yourRiders.isNotEmpty || platformRiders.isNotEmpty;

    Widget buildRiderTile(
      BuildContext ctx,
      DemoRiderApplication rider,
      String? assigningRiderId,
      void Function(void Function()) setSheetState, {
      required bool isOwnStoreRider,
    }) {
      final isCurrent = liveOrder.assignedRiderId == rider.id;
      final isBusy = assigningRiderId == rider.id;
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
              Text(rider.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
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
            onPressed: assigningRiderId != null
                ? null
                : () async {
                    setSheetState(() => assigningRiderId = rider.id);
                    final err = await ctrl.assignOrderToRider(
                      liveOrder.id,
                      riderId: rider.id,
                      riderName: rider.name,
                      riderPhone: rider.phone,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!context.mounted) return;
                    _showActionFeedback(
                      context,
                      err,
                      'Order assigned to ${rider.name} successfully!',
                    );
                  },
            child: isBusy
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
        String? assigningRiderId;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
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
                        'Select Rider for Order #${liveOrder.orderNumber ?? liveOrder.id}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Choose Your Assigned Rider or any Free / Nearby Parsalpanda rider below.',
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 14),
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
                              const Text(
                                'No approved riders registered yet',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Broadcast this order to Available Parsalpanda Riders or use Self-Delivery.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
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
                                  onPressed: assigningRiderId != null
                                      ? null
                                      : () async {
                                          setSheetState(() => assigningRiderId = 'broadcast');
                                          final err = await ctrl.assignOrderToRider(
                                            liveOrder.id,
                                            riderId: 'broadcast',
                                            riderName: 'Available Parsalpanda Riders',
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          if (!context.mounted) return;
                                          _showActionFeedback(
                                            context,
                                            err,
                                            'Order broadcast to Available Parsalpanda Riders successfully!',
                                          );
                                        },
                                  icon: assigningRiderId == 'broadcast'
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
                              assigningRiderId,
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
                              assigningRiderId,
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

  Widget _buildDeliveryAssignmentCard(BuildContext context, MarketplaceOrder liveOrder) {
    final ctrl = VendorDemoController.instance;
    final isVendorSelf = liveOrder.deliveryAssignmentType == 'vendor_self';
    final hasAssignedRider = liveOrder.assignedRiderId != null &&
        liveOrder.assignedRiderId!.trim().isNotEmpty;
    final isBusy = ctrl.updatingOrderId == liveOrder.id;
    final canAssignNow = liveOrder.status == OrderStatus.accepted ||
        liveOrder.status == OrderStatus.preparing ||
        liveOrder.status == OrderStatus.readyForPickup;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: const Color(0xFFC8102E).withAlpha(45)),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC8102E).withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.two_wheeler_rounded, color: Color(0xFFC8102E), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delivery Assignment (Self or Rider)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Jab order accept ya ready ho to khud deliver karein ya Rider ko assign karein',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasAssignedRider || liveOrder.assignedRiderName != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isVendorSelf ? const Color(0xFFFEF3C7) : AppColors.success.withAlpha(22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isVendorSelf ? const Color(0xFFF59E0B) : AppColors.success.withAlpha(110),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isVendorSelf ? Icons.storefront_rounded : Icons.check_circle_rounded,
                      color: isVendorSelf ? const Color(0xFFB45309) : AppColors.success,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isVendorSelf
                                ? 'Vendor Self-Delivery Active: ${liveOrder.assignedRiderName ?? ctrl.store.name}'
                                : 'Rider Assigned: ${liveOrder.assignedRiderName ?? liveOrder.assignedRiderId}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: isVendorSelf ? const Color(0xFFB45309) : const Color(0xFF047857),
                            ),
                          ),
                          if (!isVendorSelf && liveOrder.riderPhone != null && liveOrder.riderPhone!.isNotEmpty)
                            Text(
                              'Phone: ${liveOrder.riderPhone}',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF065F46)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (liveOrder.status == OrderStatus.placed) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Accept this order first below before assigning a Rider or starting Self-Delivery.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ),
            ] else if (canAssignNow) ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC8102E),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: isBusy
                          ? null
                          : () async {
                              final err = await ctrl.assignOrderToVendorSelf(liveOrder.id);
                              if (!context.mounted) return;
                              _showActionFeedback(
                                context,
                                err,
                                'Order #${liveOrder.orderNumber ?? liveOrder.id} assigned to ${ctrl.store.name} (Self-Delivery)! Live GPS ON.',
                                successColor: const Color(0xFFC8102E),
                              );
                            },
                      icon: isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.storefront_rounded, size: 17),
                      label: const Text(
                        'Khud Le Jaye (Self)',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: isBusy ? null : () => _showRiderPickerSheet(context, liveOrder),
                      icon: const Icon(Icons.two_wheeler_rounded, size: 17),
                      label: Text(
                        (hasAssignedRider && !isVendorSelf) ? 'Change Rider' : 'Assign Rider',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _buildBottomActionBar(BuildContext context, MarketplaceOrder liveOrder) {
    final ctrl = VendorDemoController.instance;
    final isBusy = ctrl.updatingOrderId == liveOrder.id;

    Widget wrapActionBar(Widget child) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(14),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: child,
          ),
        ),
      );
    }

    if (liveOrder.status == OrderStatus.placed) {
      return wrapActionBar(
        Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          final err = await ctrl.rejectOrder(liveOrder.id);
                          if (!context.mounted) return;
                          _showActionFeedback(context, err, 'Order rejected.');
                          if (err == null) Navigator.of(context).pop();
                        },
                  child: const Text('Reject Order'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC8102E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          final err = await ctrl.acceptOrder(liveOrder.id);
                          if (!context.mounted) return;
                          _showActionFeedback(context, err, 'Order Accepted!');
                        },
                  child: isBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Accept Order', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
        ),
      );
    } else if (liveOrder.status == OrderStatus.accepted) {
      return wrapActionBar(
        SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.indigo,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: isBusy
                  ? null
                  : () async {
                      final err = await ctrl.startPreparing(liveOrder.id);
                      if (!context.mounted) return;
                      _showActionFeedback(context, err, 'Order marked as Preparing!');
                    },
              icon: isBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.soup_kitchen_outlined),
              label: const Text('Start Food Preparation', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ),
      );
    } else if (liveOrder.status == OrderStatus.preparing) {
      return wrapActionBar(
        Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          final err = await ctrl.markReadyForPickup(liveOrder.id);
                          if (!context.mounted) return;
                          _showActionFeedback(context, err, 'Order marked Ready!');
                        },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Mark Ready for Rider Pickup', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC8102E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          final err = await ctrl.assignOrderToVendorSelf(liveOrder.id);
                          if (!context.mounted) return;
                          _showActionFeedback(
                            context,
                            err,
                            'Assigned to Vendor Self-Delivery! Live GPS ON.',
                            successColor: const Color(0xFFC8102E),
                          );
                        },
                  icon: const Icon(Icons.storefront_rounded, size: 18),
                  label: const Text('Khud Deliver (Self)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ),
            ],
        ),
      );
    } else if (liveOrder.status == OrderStatus.readyForPickup) {
      return wrapActionBar(
        SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC8102E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: isBusy
                  ? null
                  : () async {
                      final err = await ctrl.assignOrderToVendorSelf(liveOrder.id);
                      if (!context.mounted) return;
                      _showActionFeedback(
                        context,
                        err,
                        'Started Vendor Self-Delivery! Customer can track your live GPS.',
                        successColor: const Color(0xFFC8102E),
                      );
                    },
              icon: const Icon(Icons.two_wheeler_rounded),
              label: const Text('Khud Le Jayein (Start Vendor Self-Delivery)', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ),
      );
    } else if (liveOrder.status == OrderStatus.outForDelivery) {
      return wrapActionBar(
        Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC8102E),
                    side: const BorderSide(color: Color(0xFFC8102E)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          await ctrl.broadcastVendorSelfDeliveryGps(liveOrder.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Live GPS sent to Customer map!')),
                          );
                        },
                  icon: const Icon(Icons.my_location, size: 18),
                  label: const Text('Update My GPS', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: isBusy
                      ? null
                      : () async {
                          final err = await ctrl.markOrderDeliveredByVendor(liveOrder.id);
                          if (!context.mounted) return;
                          _showActionFeedback(context, err, 'Order Marked as Delivered!');
                        },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Mark Delivered', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
        ),
      );
    }
    return null;
  }
}
