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
    Widget destination;

    switch (role) {
      case UserRole.customer:
        destination = const CustomerHomeScreen();
        break;
      case UserRole.vendor:
        final profile = AuthService.instance.currentProfile;
        if (profile != null && !profile.id.startsWith('demo-role-')) {
          VendorDemoController.instance.lockToAuthenticatedStore(
            storeId: profile.storeId,
            isVerified: profile.isActive,
            applicationStatus: profile.status ?? (profile.isActive ? 'approved' : 'pending'),
          );
          destination = profile.isActive
              ? const VendorDashboardScreen()
              : const VendorPendingApprovalScreen();
        } else {
          destination = VendorDemoController.instance.isCurrentVendorVerified
              ? const VendorDashboardScreen()
              : const VendorPendingApprovalScreen();
        }
        break;
      case UserRole.rider:
        final profile = AuthService.instance.currentProfile;
        if (profile != null && !profile.id.startsWith('demo-role-')) {
          RiderDemoController.instance.syncFromUserProfile(profile);
          destination = profile.isActive
              ? const RiderHomeScreen()
              : const RiderPendingApprovalScreen();
        } else {
          destination = RiderDemoController.instance.isCurrentRiderVerified
              ? const RiderHomeScreen()
              : const RiderPendingApprovalScreen();
        }
        break;
      case UserRole.admin:
      case UserRole.superAdmin:
        destination = kReleaseMode ? const PhoneLoginScreen() : const RoleSelectorScreen();
        break;
    }

    Navigator.pushAndRemoveUntil<void>(
      context,
      MaterialPageRoute<void>(builder: (context) => destination),
      (route) => false,
    );
  }
}
