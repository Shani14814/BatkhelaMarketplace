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

/// Secure Role-Based Navigation Router for Mobile Application
class AuthRoleRouter {
  static void navigateForRole(BuildContext context, UserRole role) {
    final profile = AuthService.instance.currentProfile;
    if (role == UserRole.vendor && profile != null && !profile.id.startsWith('demo-role-')) {
      final isApproved = profile.isActive ||
          profile.status?.toLowerCase() == 'approved' ||
          profile.status?.toLowerCase() == 'active';
      VendorDemoController.instance.lockToAuthenticatedStore(
        storeId: profile.storeId,
        isVerified: isApproved,
        applicationStatus: profile.status ?? (isApproved ? 'approved' : 'pending'),
      );
    } else if (role == UserRole.rider && profile != null && !profile.id.startsWith('demo-role-')) {
      RiderDemoController.instance.syncFromUserProfile(profile);
    }

    // Keep AuthGate mounted as Route 0 whenever pushed over it
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    // Fallback for standalone widget tests where AuthGate is not the root route
    Widget destination;
    switch (role) {
      case UserRole.customer:
        destination = const CustomerHomeScreen();
        break;
      case UserRole.vendor:
        destination = (profile != null && !profile.id.startsWith('demo-role-')
                ? profile.isActive
                : VendorDemoController.instance.isCurrentVendorVerified)
            ? const VendorDashboardScreen()
            : const VendorPendingApprovalScreen();
        break;
      case UserRole.rider:
        destination = (profile != null && !profile.id.startsWith('demo-role-')
                ? profile.isActive
                : RiderDemoController.instance.isCurrentRiderVerified)
            ? const RiderHomeScreen()
            : const RiderPendingApprovalScreen();
        break;
      case UserRole.admin:
      case UserRole.superAdmin:
        destination = kReleaseMode ? const PhoneLoginScreen() : const RoleSelectorScreen();
        break;
    }

    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute<void>(builder: (context) => destination),
    );
  }
}
