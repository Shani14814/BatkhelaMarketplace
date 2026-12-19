import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_app/src/screens/auth/auth_gate.dart';
import 'package:mobile_app/src/screens/auth/phone_login_screen.dart';
import 'package:mobile_app/src/screens/auth/partner_auth_screen.dart';
import 'package:mobile_app/src/screens/auth/otp_verification_screen.dart';
import 'package:mobile_app/src/screens/auth/customer_profile_setup_screen.dart';
import 'package:mobile_app/src/screens/customer/customer_home_screen.dart';
import 'package:mobile_app/src/screens/vendor/vendor_dashboard_screen.dart';
import 'package:mobile_app/src/screens/rider/rider_home_screen.dart';
import 'package:mobile_app/src/screens/role_selector_screen.dart';
import 'package:mobile_app/src/data/vendor_demo_data.dart';
import 'package:mobile_app/src/data/rider_demo_data.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HostingerApiClient.instance.allowPersistenceInTests = false;
    LocaleController.instance.resetForTesting();
    AuthService.instance.initialize(
      repository: DemoAuthRepository(),
      isDemoMode: true,
    );
  });

  tearDown(() async {
    HostingerApiClient.instance.allowPersistenceInTests = false;
    LocaleController.instance.resetForTesting();
    await MarketplaceDataService.instance.riderLocationTracker.stopTracking();
  });

  Widget buildTestApp(Widget home) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: home,
    );
  }

  group('Mobile Authentication Flow Widget Tests', () {
    testWidgets('AuthGate shows PhoneLoginScreen with Sign In / Create Account tabs when unauthenticated', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pumpAndSettle();

      expect(find.byType(PhoneLoginScreen), findsOneWidget);
      expect(find.text('BATKHELA MARKETPLACE'), findsOneWidget);
      expect(find.byKey(const Key('customer_tab_signin')), findsOneWidget);
      expect(find.byKey(const Key('customer_tab_signup')), findsOneWidget);
      expect(find.text('Sign in with Email OTP instead'), findsOneWidget);
    });

    testWidgets('Persisted customer session restores directly into CustomerHomeScreen across app restart', (tester) async {
      SharedPreferences.setMockInitialValues({});
      HostingerApiClient.instance.allowPersistenceInTests = true;

      // 1. Customer signs in with phone + password (persists 90-day JWT + profile)
      final loggedIn = await AuthService.instance.customerLogin(
        identifier: '+923451234567',
        password: 'secret123',
      );
      expect(loggedIn, isNotNull);
      expect(loggedIn!.role, UserRole.customer);

      // 2. Simulate full app close & cold restart (fresh DemoAuthRepository, cleared in-memory token)
      HostingerApiClient.instance.setAuthToken(null);
      AuthService.instance.initialize(
        repository: DemoAuthRepository(),
        isDemoMode: true,
      );
      expect(AuthService.instance.isAuthenticated, isFalse);

      // 3. Restore persisted session at app startup
      final restored = await AuthService.instance.restoreSession(verifyWithServer: false);
      expect(restored, isNotNull);
      expect(restored!.role, UserRole.customer);
      expect(HostingerApiClient.instance.authToken, isNotNull);

      // 4. Mount AuthGate and verify it opens CustomerHomeScreen directly (NOT PhoneLoginScreen)
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CustomerHomeScreen), findsOneWidget);
      expect(find.byType(PhoneLoginScreen), findsNothing);
    });

    testWidgets('PhoneLoginScreen Create Account tab validates fields and navigates to OtpVerificationScreen', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(buildTestApp(const PhoneLoginScreen()));

      // Switch to Create Account tab
      await tester.tap(find.byKey(const Key('customer_tab_signup')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('login_name_field')), 'Zeeshan Khan');
      await tester.enterText(find.byKey(const Key('login_phone_field')), '3451234567');
      final submitBtn = find.byKey(const Key('customer_signup_submit_btn'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();
      expect(find.text('Please enter a valid email address to receive your verification code'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('login_email_field')), 'customer@batkhela.pk');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'pass1234');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byType(OtpVerificationScreen), findsOneWidget);
      expect(find.text('Verification Code'), findsOneWidget);
      expect(find.text('Email OTP Sent (customer@batkhela.pk)'), findsOneWidget);
    });

    testWidgets('PhoneLoginScreen opens PartnerAuthScreen with Sign In and Create Account tabs', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(buildTestApp(const PhoneLoginScreen()));

      final merchantBtn = find.text('Merchant Login / Join');
      await tester.ensureVisible(merchantBtn);
      await tester.tap(merchantBtn);
      await tester.pumpAndSettle();

      expect(find.byType(PartnerAuthScreen), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
    });

    testWidgets('LocaleController updates PhoneLoginScreen Email OTP labels to Urdu cleanly', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(
        AnimatedBuilder(
          animation: LocaleController.instance,
          builder: (context, _) => MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (ctx, child) => Directionality(
              textDirection: LocaleController.instance.textDirection,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const PhoneLoginScreen(),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('customer_signin_otp_toggle_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Send Email Verification Code'), findsOneWidget);
      await LocaleController.instance.setLocale(const Locale('ur', 'PK'), persist: false);
      await tester.pump();

      expect(find.text('ای میل تصدیقی کوڈ بھیجیں'), findsOneWidget);
    });

    testWidgets('OtpVerificationScreen logs in and navigates new customer to CustomerProfileSetupScreen', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(buildTestApp(
        const OtpVerificationScreen(phoneNumber: '+923451234567'),
      ));

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CustomerProfileSetupScreen), findsOneWidget);
      expect(AuthService.instance.isAuthenticated, isTrue);

      // Fill in customer profile details and proceed to CustomerHomeScreen
      await tester.enterText(find.byType(TextFormField).first, 'Farhan Khan');
      await tester.tap(find.text('Save & Start Shopping'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CustomerHomeScreen), findsOneWidget);
    });

    testWidgets('AuthGate routes to VendorDashboardScreen when authenticated as verified Vendor', (tester) async {
      VendorDemoController.instance.approveVendorStore();
      await AuthService.instance.signInDemo(UserRole.vendor);
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(VendorDashboardScreen), findsOneWidget);
    });

    testWidgets('AuthGate routes to VendorPendingApprovalScreen when authenticated as unverified Vendor', (tester) async {
      VendorDemoController.instance.resetToUnverifiedForTesting();
      await AuthService.instance.signInDemo(UserRole.vendor);
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Application Under Review'), findsOneWidget);

      // Clean up for subsequent tests
      VendorDemoController.instance.approveVendorStore();
    });

    testWidgets('AuthGate routes to RiderHomeScreen when authenticated as verified Rider', (tester) async {
      RiderDemoController.instance.approveRider();
      await AuthService.instance.signInDemo(UserRole.rider);
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(RiderHomeScreen), findsOneWidget);
    });

    testWidgets('AuthGate routes to RiderPendingApprovalScreen when authenticated as unverified Rider', (tester) async {
      RiderDemoController.instance.resetToUnverifiedForTesting();
      await AuthService.instance.signInDemo(UserRole.rider);
      await tester.pumpWidget(buildTestApp(const AuthGate()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Application Under Review'), findsOneWidget);

      // Clean up
      RiderDemoController.instance.approveRider();
    });

    testWidgets('PhoneLoginScreen allows switching to Demo RoleSelectorScreen', (tester) async {
      await AuthService.instance.signOut();
      await tester.pumpWidget(buildTestApp(const PhoneLoginScreen()));

      final demoBtn = find.text('Switch to Demo Testing Mode (Role Selector)');
      await tester.ensureVisible(demoBtn);
      await tester.pumpAndSettle();
      await tester.tap(demoBtn);
      await tester.pumpAndSettle();

      expect(find.byType(RoleSelectorScreen), findsOneWidget);
    });
  });
}
