import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/user_profile.dart';
import 'auth_repository.dart';
import 'hostinger_api_client.dart';

/// In-Memory Demo Authentication Repository for testing and preview modes
class DemoAuthRepository implements AuthRepository {
  UserProfile? _currentProfile;
  final StreamController<UserProfile?> _authStateController =
      StreamController<UserProfile?>.broadcast();

  DemoAuthRepository({UserProfile? initialProfile})
      : _currentProfile = initialProfile;

  @override
  Stream<UserProfile?> get authStateChanges => _authStateController.stream;

  @override
  UserProfile? get currentUserProfile => _currentProfile;

  @override
  bool get isAuthenticated => _currentProfile != null;

  @override
  Future<void> sendPhoneOtp(
    String phone, {
    String channel = 'whatsapp',
    String? email,
    String? fullName,
  }) async {
    // Handled in AuthService with HostingerApiClient.sendPhoneOtp
  }

  @override
  Future<UserProfile?> verifyPhoneOtp({
    required String phone,
    required String token,
    String? fullName,
    String? password,
  }) async {
    final res = await HostingerApiClient.instance.verifyPhoneOtp(
      phone: phone,
      token: token,
      fullName: fullName,
      password: password,
    );

    if (res == null || res['ok'] != true || res['user'] is! Map) {
      final errMsg = res?['error']?.toString() ?? 'Invalid or expired verification code';
      throw Exception(errMsg);
    }

    final jwtToken = res['token']?.toString();
    if (jwtToken != null && jwtToken.isNotEmpty) {
      HostingerApiClient.instance.setAuthToken(jwtToken);
    }

    final userData = Map<String, dynamic>.from(res['user'] as Map);
    final userId = userData['id']?.toString() ?? 'user-${phone.replaceAll(RegExp(r'\D'), '')}';
    final resolvedFullName = userData['full_name']?.toString() ?? 'Batkhela Customer';
    final roleStr = userData['role']?.toString() ?? 'customer';
    final role = UserRole.fromString(roleStr);
    final storeId = userData['store_id']?.toString();
    final storeName = (userData['store_name'] ?? userData['business_name'])?.toString();
    final email = userData['email']?.toString();
    final username = userData['username']?.toString();
    final statusStr = userData['status']?.toString();
    final isActive = userData['is_active'] as bool? ??
        (statusStr == null ||
            statusStr.toLowerCase() == 'active' ||
            statusStr.toLowerCase() == 'approved');

    final profile = UserProfile(
      id: userId,
      phone: userData['phone']?.toString() ?? phone,
      fullName: resolvedFullName,
      email: (email != null && email.trim().isNotEmpty) ? email.trim() : null,
      username: (username != null && username.trim().isNotEmpty) ? username.trim() : null,
      role: role,
      storeId: storeId,
      storeName: (storeName != null && storeName.trim().isNotEmpty) ? storeName.trim() : null,
      status: statusStr,
      isActive: isActive,
      createdAt: DateTime.tryParse(userData['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    // Persist session BEFORE notifying listeners so AuthGate never races disk writes
    await HostingerApiClient.instance.persistSession(
      token: jwtToken ?? HostingerApiClient.instance.authToken,
      profile: profile,
    );

    _currentProfile = profile;
    _authStateController.add(_currentProfile);
    return _currentProfile;
  }

  /// Syncs repository state when restoring a persisted session at app startup
  void restoreLocalProfile(UserProfile? profile) {
    _currentProfile = profile;
    _authStateController.add(profile);
  }

  @override
  Future<UserProfile?> signInWithPassword({
    required String email,
    required String password,
  }) async {
    // ISSUE-SEC-03: Remove client-side role escalation.
    // Production administrator authentication verifies server-side credentials and obtains token.
    final loginRes = await HostingerApiClient.instance.adminLogin(
      email: email,
      password: password,
    );

    if (loginRes != null && loginRes['ok'] == true && loginRes['user'] is Map) {
      final userMap = Map<String, dynamic>.from(loginRes['user'] as Map);
      final roleStr = userMap['role']?.toString() ?? 'super_admin';
      final role = UserRole.fromString(roleStr);
      final storeId = userMap['store_id']?.toString();
      final statusStr = userMap['status']?.toString();
      final isActive = userMap['is_active'] as bool? ?? true;

      _currentProfile = UserProfile(
        id: userMap['id']?.toString() ?? 'admin-1',
        phone: userMap['phone']?.toString() ?? '+92 345 9999999',
        fullName: userMap['full_name']?.toString() ?? 'Super Administrator',
        role: role,
        storeId: storeId,
        status: statusStr,
        isActive: isActive,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _authStateController.add(_currentProfile);
      return _currentProfile;
    }

    final errMsg = loginRes?['error']?.toString() ?? 'Invalid administrator credentials';
    throw Exception(errMsg);
  }

  @override
  Future<UserProfile?> signInDemo(UserRole role) async {
    // Demo authentication is strictly forbidden in production builds
    if (kReleaseMode) {
      throw StateError('Demo authentication is strictly disabled in production builds');
    }

    String name;
    String phone;

    switch (role) {
      case UserRole.vendor:
        name = 'Khyber Shinwari Store Owner';
        phone = '+92 345 2222222';
        break;
      case UserRole.rider:
        name = 'Salman Khan (Rider)';
        phone = '+92 345 3333333';
        break;
      case UserRole.admin:
      case UserRole.superAdmin:
        name = 'Super Admin';
        phone = '+92 345 9999999';
        break;
      case UserRole.customer:
        name = 'Batkhela Customer';
        phone = '+92 345 1111111';
        break;
    }

    _currentProfile = UserProfile(
      id: 'demo-role-${role.toDbString()}',
      phone: phone,
      fullName: name,
      role: role,
      storeId: role == UserRole.vendor ? 'store-1' : null,
      status: 'active',
      isActive: true,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _authStateController.add(_currentProfile);
    return _currentProfile;
  }

  @override
  Future<void> signOut() async {
    HostingerApiClient.instance.setAuthToken(null);
    HostingerApiClient.instance.setAdminToken(null);
    _currentProfile = null;
    _authStateController.add(null);
  }

  @override
  Future<UserProfile?> getCurrentUserProfile() async {
    return _currentProfile;
  }

  void dispose() {
    _authStateController.close();
  }
}
