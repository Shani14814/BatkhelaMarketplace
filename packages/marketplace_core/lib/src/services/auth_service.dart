import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/user_profile.dart';
import 'auth_repository.dart';
import 'demo_auth_repository.dart';
import 'hostinger_api_client.dart';
import 'realtime_subscription_manager.dart';

/// Central Authentication Service & State Controller
class AuthService {
  static final AuthService instance = AuthService._internal();
  AuthService._internal();

  late AuthRepository _repository = DemoAuthRepository();
  bool _isDemoMode = true;

  final ValueNotifier<UserProfile?> currentProfileNotifier =
      ValueNotifier<UserProfile?>(null);
  final ValueNotifier<bool> isLoadingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> errorNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<Map<String, dynamic>?> lastOtpDataNotifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  StreamSubscription<UserProfile?>? _authSubscription;

  /// Current authenticated profile
  UserProfile? get currentProfile => currentProfileNotifier.value;

  /// Current user role (defaults to customer if not authenticated)
  UserRole get currentRole => currentProfile?.role ?? UserRole.customer;

  /// Whether a session is active
  bool get isAuthenticated => currentProfile != null;

  /// Whether current active auth repository is demo mode
  bool get isDemoMode => _isDemoMode;

  /// Stream of user profile changes
  Stream<UserProfile?> get authStateChanges => _repository.authStateChanges;

  /// Initialize Auth Service with specific repository
  void initialize({
    required AuthRepository repository,
    bool isDemoMode = false,
  }) {
    _authSubscription?.cancel();
    RealtimeSubscriptionManager.instance.cancelAll();
    _repository = repository;
    _isDemoMode = isDemoMode;
    currentProfileNotifier.value = _repository.currentUserProfile;

    _authSubscription = _repository.authStateChanges.listen((profile) {
      currentProfileNotifier.value = profile;
      errorNotifier.value = null;
    });
  }

  String _sanitizeErrorMessage(dynamic error) {
    if (error == null) return 'An unexpected error occurred. Please try again.';
    final str = error.toString().toLowerCase();

    // Check for socket/network/lookup/fetch errors or raw backend hostnames
    if (str.contains('socket') ||
        str.contains('host lookup') ||
        str.contains('failed host') ||
        str.contains('clientexception') ||
        str.contains('authretryablefetchexception') ||
        str.contains('network') ||
        str.contains('connection refused') ||
        str.contains('connection timed out') ||
        str.contains('xmlhttprequest') ||
        str.contains('handshake') ||
        str.contains('supabase')) {
      return 'Unable to connect to the authentication service. Please check your internet connection and try again.';
    }

    if (str.contains('invalid token') ||
        str.contains('otp_expired') ||
        str.contains('token has expired') ||
        str.contains('invalid otp') ||
        str.contains('bad_code') ||
        str.contains('wrong code') ||
        str.contains('token is invalid')) {
      return 'Invalid verification code. Please check the code and try again.';
    }

    if (str.contains('invalid phone') || str.contains('phone_invalid') || str.contains('invalid format')) {
      return 'Please enter a valid Pakistani mobile number (+92 3XX XXXXXXX).';
    }

    if (str.contains('rate limit') || str.contains('too many requests') || str.contains('over_email_send_rate_limit')) {
      return 'Too many attempts. Please wait a moment before trying again.';
    }

    if (str.contains('invalid login credentials') ||
        str.contains('invalid_grant') ||
        str.contains('invalid administrator') ||
        str.contains('invalid_credentials')) {
      return 'Invalid administrator email or password. Please verify your details and try again.';
    }

    return 'Unable to process your request. Please check your network and try again.';
  }

  /// Send OTP via WhatsApp Click-to-Verify or Email OTP
  Future<bool> sendPhoneOtp(
    String phone, {
    String channel = 'whatsapp',
    String? email,
    String? fullName,
  }) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final res = await HostingerApiClient.instance.sendPhoneOtp(
        phone,
        channel: channel,
        email: email,
        fullName: fullName,
      );
      if (res != null && res['ok'] == true) {
        lastOtpDataNotifier.value = res;
      } else if (res != null && res['ok'] == false) {
        isLoadingNotifier.value = false;
        errorNotifier.value = res['error']?.toString() ?? 'Unable to send verification code.';
        return false;
      } else {
        // Production / release builds NEVER synthesize a fallback OTP code.
        if (kReleaseMode || !_isDemoMode || !HostingerApiClient.instance.isTestEnvironment) {
          isLoadingNotifier.value = false;
          errorNotifier.value = 'Unable to send verification code. Please check your internet connection and try again.';
          return false;
        }
        lastOtpDataNotifier.value = {
          'ok': true,
          'otp_code': '123456',
          'phone': phone,
          'channel': channel,
          if (channel == 'whatsapp')
            'whatsapp_verify_url':
                'https://wa.me/923451234567?text=${Uri.encodeComponent('Verify Batkhela account for $phone')}',
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (fullName != null && fullName.trim().isNotEmpty) 'full_name': fullName.trim(),
        };
      }
      await _repository.sendPhoneOtp(phone, channel: channel, email: email, fullName: fullName);
      isLoadingNotifier.value = false;
      return true;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return false;
    }
  }

  /// Verify Phone OTP (optionally saving fullName and password on account creation)
  Future<UserProfile?> verifyPhoneOtp({
    required String phone,
    required String token,
    String? fullName,
    String? password,
  }) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final profile = await _repository.verifyPhoneOtp(
        phone: phone,
        token: token,
        fullName: fullName,
        password: password,
      );
      if (profile != null) {
        await HostingerApiClient.instance.persistSession(
          token: HostingerApiClient.instance.authToken,
          profile: profile,
        );
        currentProfileNotifier.value = profile;
      }
      isLoadingNotifier.value = false;
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Sign in a Customer with Phone or Email + Password and persist 90-day JWT
  Future<UserProfile?> customerLogin({
    required String identifier,
    required String password,
  }) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final res = await HostingerApiClient.instance.customerLogin(
        identifier: identifier,
        password: password,
      );
      isLoadingNotifier.value = false;
      if (res == null) {
        errorNotifier.value = HostingerApiClient.instance.lastError ??
            'Unable to connect to server. Please check your internet connection.';
        return null;
      }
      if (res['ok'] != true || res['user'] is! Map) {
        errorNotifier.value = res['error']?.toString() ?? 'Invalid phone/email or password';
        return null;
      }
      final userMap = Map<String, dynamic>.from(res['user'] as Map);
      final profile = UserProfile.fromJson(userMap);
      final jwtToken = res['token']?.toString() ?? HostingerApiClient.instance.authToken;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        HostingerApiClient.instance.setAuthToken(jwtToken);
      }
      await HostingerApiClient.instance.persistSession(
        token: jwtToken,
        profile: profile,
      );
      if (_repository is DemoAuthRepository) {
        (_repository as DemoAuthRepository).restoreLocalProfile(profile);
      }
      currentProfileNotifier.value = profile;
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Register a Vendor or Rider partner with username & password and persist 90-day JWT
  Future<UserProfile?> partnerRegister(Map<String, dynamic> payload) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final res = await HostingerApiClient.instance.partnerRegister(payload);
      isLoadingNotifier.value = false;
      if (res == null) {
        errorNotifier.value = HostingerApiClient.instance.lastError ??
            'Unable to connect to server. Please check your internet connection.';
        return null;
      }
      if (res['ok'] != true || res['user'] is! Map) {
        errorNotifier.value = res['error']?.toString() ?? 'Registration failed. Please check your details.';
        return null;
      }
      final userMap = Map<String, dynamic>.from(res['user'] as Map);
      final profile = UserProfile.fromJson(userMap);
      final jwtToken = res['token']?.toString() ?? HostingerApiClient.instance.authToken;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        HostingerApiClient.instance.setAuthToken(jwtToken);
      }
      await HostingerApiClient.instance.persistSession(
        token: jwtToken,
        profile: profile,
      );
      if (_repository is DemoAuthRepository) {
        (_repository as DemoAuthRepository).restoreLocalProfile(profile);
      }
      currentProfileNotifier.value = profile;
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Sign in a Vendor or Rider partner with username/phone/email + password and persist 90-day JWT
  Future<UserProfile?> partnerLogin({
    required String identifier,
    required String password,
    String? role,
  }) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final res = await HostingerApiClient.instance.partnerLogin(
        identifier: identifier,
        password: password,
        role: role,
      );
      isLoadingNotifier.value = false;
      if (res == null) {
        errorNotifier.value = HostingerApiClient.instance.lastError ??
            'Unable to connect to server. Please check your internet connection.';
        return null;
      }
      if (res['ok'] != true || res['user'] is! Map) {
        errorNotifier.value = res['error']?.toString() ?? 'Invalid username/phone or password';
        return null;
      }
      final userMap = Map<String, dynamic>.from(res['user'] as Map);
      final profile = UserProfile.fromJson(userMap);
      final jwtToken = res['token']?.toString() ?? HostingerApiClient.instance.authToken;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        HostingerApiClient.instance.setAuthToken(jwtToken);
      }
      await HostingerApiClient.instance.persistSession(
        token: jwtToken,
        profile: profile,
      );
      if (_repository is DemoAuthRepository) {
        (_repository as DemoAuthRepository).restoreLocalProfile(profile);
      }
      currentProfileNotifier.value = profile;
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Update locally cached & persisted profile info (awaited for disk safety)
  Future<void> updateCurrentProfile(UserProfile profile) async {
    currentProfileNotifier.value = profile;
    if (_repository is DemoAuthRepository) {
      (_repository as DemoAuthRepository).restoreLocalProfile(profile);
    }
    await HostingerApiClient.instance.persistSession(
      token: HostingerApiClient.instance.authToken,
      profile: profile,
    );
  }

  /// Restore persisted JWT and user profile across app restarts / web reloads
  Future<UserProfile?> restoreSession({bool verifyWithServer = true}) async {
    final restored = await HostingerApiClient.instance.restorePersistedSession();
    final token = restored.token;
    final profile = restored.profile;

    if (token == null || token.isEmpty) {
      return null;
    }

    if (profile != null) {
      // Never restore demo personas in release builds
      if (kReleaseMode && profile.id.startsWith('demo-role-')) {
        await signOut();
        return null;
      }

      if (_repository is DemoAuthRepository) {
        (_repository as DemoAuthRepository).restoreLocalProfile(profile);
      }
      currentProfileNotifier.value = profile;

      if (verifyWithServer && !HostingerApiClient.instance.isTestEnvironment) {
        await refreshProfileFromServer();
      }
      return currentProfileNotifier.value;
    }

    // Token exists on disk even if cached profile JSON was missing/corrupt: recover via action=me
    if (!HostingerApiClient.instance.isTestEnvironment) {
      return await refreshProfileFromServer();
    }
    return null;
  }

  /// Fetch authoritative profile, role, store_id, and approval status from backend
  Future<UserProfile?> refreshProfileFromServer() async {
    final res = await HostingerApiClient.instance.fetchMyProfile();
    if (res == null) {
      // Keep cached session intact on temporary network offline / timeout errors
      return currentProfileNotifier.value;
    }
    if (res['unauthorized'] == true) {
      await signOut();
      return null;
    }
    if (res['ok'] == true && res['user'] is Map) {
      final userMap = Map<String, dynamic>.from(res['user'] as Map);
      final updated = UserProfile.fromJson(userMap);
      final refreshedToken = res['token']?.toString() ?? HostingerApiClient.instance.authToken;
      if (refreshedToken != null && refreshedToken.isNotEmpty) {
        HostingerApiClient.instance.setAuthToken(refreshedToken);
      }
      currentProfileNotifier.value = updated;
      if (_repository is DemoAuthRepository) {
        (_repository as DemoAuthRepository).restoreLocalProfile(updated);
      }
      await HostingerApiClient.instance.persistSession(
        token: refreshedToken,
        profile: updated,
      );
      return updated;
    }
    return currentProfileNotifier.value;
  }

  /// Sign In with Email & Password
  Future<UserProfile?> signInWithPassword({
    required String email,
    required String password,
  }) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      final profile = await _repository.signInWithPassword(
        email: email,
        password: password,
      );
      isLoadingNotifier.value = false;
      if (profile != null) {
        currentProfileNotifier.value = profile;
        await HostingerApiClient.instance.persistSession(
          token: HostingerApiClient.instance.authToken,
          profile: profile,
        );
      }
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Sign In in Demo Mode with Specific Role
  Future<UserProfile?> signInDemo(UserRole role) async {
    isLoadingNotifier.value = true;
    errorNotifier.value = null;
    try {
      await RealtimeSubscriptionManager.instance.cancelAll();
      final profile = await _repository.signInDemo(role);
      isLoadingNotifier.value = false;
      if (profile != null) {
        currentProfileNotifier.value = profile;
      }
      return profile;
    } catch (e) {
      isLoadingNotifier.value = false;
      errorNotifier.value = _sanitizeErrorMessage(e);
      return null;
    }
  }

  /// Sign out and purge persisted JWT & local session
  Future<void> signOut() async {
    isLoadingNotifier.value = true;
    try {
      await RealtimeSubscriptionManager.instance.cancelAll();
      await _repository.signOut();
      await HostingerApiClient.instance.clearPersistedSession();
      currentProfileNotifier.value = null;
      lastOtpDataNotifier.value = null;
      errorNotifier.value = null;
    } finally {
      isLoadingNotifier.value = false;
    }
  }
}
