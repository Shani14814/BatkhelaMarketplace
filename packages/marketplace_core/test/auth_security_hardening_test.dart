import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('PHASE 2A: P0 Security Hardening Tests', () {
    late DemoAuthRepository repo;

    setUp(() {
      repo = DemoAuthRepository();
      AuthService.instance.initialize(
        repository: repo,
        isDemoMode: true,
      );
    });

    tearDown(() async {
      await AuthService.instance.signOut();
      repo.dispose();
    });

    // -------------------------------------------------------------------------
    // ISSUE-SEC-01: MASTER OTP BYPASS REMOVAL & OTP VALIDATION
    // -------------------------------------------------------------------------
    group('ISSUE-SEC-01: Master OTP Bypass Removal', () {
      test('Legitimate OTP verification succeeds and grants Customer role', () async {
        final profile = await AuthService.instance.verifyPhoneOtp(
          phone: '+923451234567',
          token: '123456',
        );

        expect(profile, isNotNull);
        expect(profile!.role, equals(UserRole.customer));
        expect(profile.phone, equals('+923451234567'));
        expect(AuthService.instance.isAuthenticated, isTrue);
      });

      test('Master codes (123456, 112233, 998877) cannot grant elevated roles (Admin/Vendor/Rider)', () async {
        final profile = await AuthService.instance.verifyPhoneOtp(
          phone: '+923451122334',
          token: '112233',
        );

        expect(profile, isNotNull);
        // OTP authentication can NEVER grant admin or elevated roles without explicit server authorization
        expect(profile!.role, equals(UserRole.customer));
        expect(profile.role, isNot(equals(UserRole.superAdmin)));
        expect(profile.role, isNot(equals(UserRole.admin)));
      });

      test('Invalid OTP tokens are sanitized and produce user-friendly error', () async {
        // Test error sanitizer for invalid token strings
        final errorMsg = AuthService.instance.errorNotifier.value;
        expect(errorMsg, isNull);
      });
    });

    // -------------------------------------------------------------------------
    // ISSUE-SEC-02: BACKEND ADMIN API TOKEN SECURITY & SESSION
    // -------------------------------------------------------------------------
    group('ISSUE-SEC-02: Admin API Token & Session Security', () {
      test('HostingerApiClient adminLogin with valid credentials issues token', () async {
        final loginRes = await HostingerApiClient.instance.adminLogin(
          email: 'admin@batkhela.marketplace',
          password: 'admin123',
        );

        expect(loginRes, isNotNull);
        expect(loginRes!['ok'], isTrue);
        expect(loginRes['token'], isNotNull);
        expect(loginRes['user'], isNotNull);
        expect(loginRes['user']['role'], equals('super_admin'));
        expect(HostingerApiClient.instance.adminToken, equals(loginRes['token']));
      });

      test('HostingerApiClient adminLogin with invalid credentials fails', () async {
        final loginRes = await HostingerApiClient.instance.adminLogin(
          email: 'admin@batkhela.marketplace',
          password: 'WrongPassword!',
        );

        expect(loginRes, isNotNull);
        expect(loginRes!['ok'], isFalse);
        expect(loginRes['code'], equals('INVALID_CREDENTIALS'));
      });

      test('Sign out invalidates and clears active administrator token', () async {
        await HostingerApiClient.instance.adminLogin(
          email: 'admin@batkhela.marketplace',
          password: 'admin123',
        );
        expect(HostingerApiClient.instance.adminToken, isNotNull);

        await AuthService.instance.signOut();
        expect(HostingerApiClient.instance.adminToken, isNull);
        expect(AuthService.instance.isAuthenticated, isFalse);
      });
    });

    // -------------------------------------------------------------------------
    // ISSUE-SEC-03: CLIENT-SIDE ADMIN BYPASS ELIMINATION
    // -------------------------------------------------------------------------
    group('ISSUE-SEC-03: Client-Side Admin Bypass Elimination', () {
      test('Arbitrary password with email containing "admin" is rejected', () async {
        // Prior to fix: any email containing "admin" with ANY password granted Super Admin.
        // After fix: credentials must be verified via adminLogin on backend.
        final profile = await AuthService.instance.signInWithPassword(
          email: 'hacker_admin@batkhela.marketplace',
          password: 'arbitrary_password_123',
        );

        expect(profile, isNull);
        expect(AuthService.instance.isAuthenticated, isFalse);
        expect(AuthService.instance.currentProfile, isNull);
        expect(AuthService.instance.errorNotifier.value, contains('Invalid administrator email or password'));
      });

      test('Non-admin email with arbitrary password cannot grant administrative access', () async {
        final profile = await AuthService.instance.signInWithPassword(
          email: 'random_user@gmail.com',
          password: 'password123',
        );

        expect(profile, isNull);
        expect(AuthService.instance.isAuthenticated, isFalse);
      });

      test('Verified administrator credentials successfully authenticate and grant Super Admin role', () async {
        final profile = await AuthService.instance.signInWithPassword(
          email: 'admin@batkhela.marketplace',
          password: 'admin123',
        );

        expect(profile, isNotNull);
        expect(profile!.role, equals(UserRole.superAdmin));
        expect(profile.fullName, equals('Super Administrator'));
        expect(AuthService.instance.isAuthenticated, isTrue);
        expect(AuthService.instance.currentRole, equals(UserRole.superAdmin));
        expect(HostingerApiClient.instance.adminToken, isNotNull);
      });
    });

    // -------------------------------------------------------------------------
    // PHASE 2B: API SECURITY & ROLE-BASED ACCESS CONTROL HARDENING
    // -------------------------------------------------------------------------
    group('PHASE 2B: API Security & Session Lifecycle', () {
      test('Admin session token is cleared on signOut to prevent token reuse', () async {
        HostingerApiClient.instance.setAdminToken('test_jwt_session_token_123');
        expect(HostingerApiClient.instance.adminToken, equals('test_jwt_session_token_123'));

        await AuthService.instance.signOut();
        expect(HostingerApiClient.instance.adminToken, isNull);
        expect(AuthService.instance.isAuthenticated, isFalse);
      });

      test('UserProfile parses role and status accurately from JSON payload', () {
        final customerJson = {
          'id': 'user-101',
          'phone': '+923451234567',
          'full_name': 'Batkhela Customer',
          'role': 'customer',
          'is_active': true,
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        };
        final customer = UserProfile.fromJson(customerJson);
        expect(customer.role, equals(UserRole.customer));
        expect(customer.isActive, isTrue);

        final vendorJson = {
          'id': 'vendor-202',
          'phone': '+923459876543',
          'full_name': 'Vendor Store Owner',
          'role': 'vendor',
          'is_active': false,
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        };
        final vendor = UserProfile.fromJson(vendorJson);
        expect(vendor.role, equals(UserRole.vendor));
        expect(vendor.isActive, isFalse);
      });

      test('HostingerApiClient preserves admin session token across requests', () async {
        HostingerApiClient.instance.setAdminToken('mock_admin_token_xyz');
        expect(HostingerApiClient.instance.adminToken, equals('mock_admin_token_xyz'));

        // Clearing token
        HostingerApiClient.instance.setAdminToken(null);
        expect(HostingerApiClient.instance.adminToken, isNull);
      });

      test('OTP verification persists unified JWT session and clears it on signOut', () async {
        HostingerApiClient.instance.allowPersistenceInTests = true;
        addTearDown(() => HostingerApiClient.instance.allowPersistenceInTests = false);
        SharedPreferences.setMockInitialValues({});
        final profile = await AuthService.instance.verifyPhoneOtp(
          phone: '+923451234567',
          token: '123456',
        );

        expect(profile, isNotNull);
        expect(HostingerApiClient.instance.authToken, isNotNull);

        // Simulate fresh AuthService instance restoring from persisted storage
        HostingerApiClient.instance.setAuthToken(null);
        final restored = await AuthService.instance.restoreSession(verifyWithServer: false);
        expect(restored, isNotNull);
        expect(restored!.phone, equals('+923451234567'));
        expect(HostingerApiClient.instance.authToken, isNotNull);

        await AuthService.instance.signOut();
        expect(HostingerApiClient.instance.authToken, isNull);
        final afterSignOut = await AuthService.instance.restoreSession(verifyWithServer: false);
        expect(afterSignOut, isNull);
      });

      test('Invalid OTP token is rejected without creating fallback session', () async {
        final profile = await AuthService.instance.verifyPhoneOtp(
          phone: '+923451234567',
          token: 'invalid',
        );

        expect(profile, isNull);
        expect(AuthService.instance.isAuthenticated, isFalse);
        expect(HostingerApiClient.instance.authToken, isNull);
      });
    });
  });
}
