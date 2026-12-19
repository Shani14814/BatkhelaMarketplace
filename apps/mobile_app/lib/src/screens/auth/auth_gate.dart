import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'phone_login_screen.dart';
import '../customer/customer_home_screen.dart';
import '../vendor/vendor_dashboard_screen.dart';
import 'vendor_pending_approval_screen.dart';
import 'rider_pending_approval_screen.dart';
import '../../data/vendor_demo_data.dart';
import '../../data/rider_demo_data.dart';
import '../rider/rider_home_screen.dart';
import '../role_selector_screen.dart';

/// Secure Reactive Authentication Gate for Mobile App (Always Mounted as Route 0)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: AuthService.instance.currentProfileNotifier,
      builder: (context, profile, _) {
        if (profile == null) {
          return const PhoneLoginScreen();
        }

        final isRealAccount = !profile.id.startsWith('demo-role-');

        // Secure Role-based screen rendering
        switch (profile.role) {
          case UserRole.customer:
            return const CustomerHomeScreen();
          case UserRole.vendor:
            if (isRealAccount) {
              final isApproved = profile.isActive ||
                  profile.status?.toLowerCase() == 'approved' ||
                  profile.status?.toLowerCase() == 'active';
              VendorDemoController.instance.lockToAuthenticatedStore(
                storeId: profile.storeId,
                isVerified: isApproved,
                applicationStatus: profile.status ?? (isApproved ? 'approved' : 'pending'),
                notify: false,
              );
              if (profile.storeName != null && profile.storeName!.isNotEmpty) {
                VendorDemoController.instance.store.name = profile.storeName!;
              }
              return isApproved
                  ? const VendorDashboardScreen()
                  : const VendorPendingApprovalScreen();
            }
            return AnimatedBuilder(
              animation: VendorDemoController.instance,
              builder: (context, _) {
                if (VendorDemoController.instance.isCurrentVendorVerified) {
                  return const VendorDashboardScreen();
                } else {
                  return const VendorPendingApprovalScreen();
                }
              },
            );
          case UserRole.rider:
            if (isRealAccount) {
              final isApproved = profile.isActive ||
                  profile.status?.toLowerCase() == 'approved' ||
                  profile.status?.toLowerCase() == 'active';
              RiderDemoController.instance.syncFromUserProfile(profile, notify: false);
              return isApproved
                  ? const RiderHomeScreen()
                  : const RiderPendingApprovalScreen();
            }
            return AnimatedBuilder(
              animation: RiderDemoController.instance,
              builder: (context, _) {
                if (RiderDemoController.instance.isCurrentRiderVerified) {
                  return const RiderHomeScreen();
                } else {
                  return const RiderPendingApprovalScreen();
                }
              },
            );
          case UserRole.admin:
          case UserRole.superAdmin:
            return kReleaseMode ? const PhoneLoginScreen() : const RoleSelectorScreen();
        }
      },
    );
  }
}
