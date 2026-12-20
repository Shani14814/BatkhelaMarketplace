import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_dashboard_screen.dart';

/// Secure Authorization Gate for Super Admin Web Control Center
class AdminAuthGate extends StatefulWidget {
  const AdminAuthGate({super.key});

  @override
  State<AdminAuthGate> createState() => _AdminAuthGateState();
}

class _AdminAuthGateState extends State<AdminAuthGate> {
  static const String _adminJwtStorageKey = 'batkhela_admin_jwt_token';

  final TextEditingController _emailController = TextEditingController(text: kReleaseMode ? '' : 'admin@batkhela.marketplace');
  final TextEditingController _passwordController = TextEditingController(text: kReleaseMode ? '' : 'admin123');
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreAdminTokenFromLocalStorage());
  }

  Future<void> _restoreAdminTokenFromLocalStorage() async {
    if (HostingerApiClient.instance.isTestEnvironment) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_adminJwtStorageKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        HostingerApiClient.instance.setAdminToken(savedToken);
        if (!AuthService.instance.isAuthenticated) {
          await AuthService.instance.restoreSession(verifyWithServer: true);
        } else {
          await AuthService.instance.refreshProfileFromServer();
        }
      } else if (!AuthService.instance.isAuthenticated) {
        await AuthService.instance.restoreSession(verifyWithServer: true);
      }
    } catch (e) {
      debugPrint('AdminAuthGate._restoreAdminTokenFromLocalStorage skipped: $e');
    }
  }

  Future<void> _persistAdminTokenToLocalStorage(String? token) async {
    if (HostingerApiClient.instance.isTestEnvironment &&
        !HostingerApiClient.instance.allowPersistenceInTests) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (token != null && token.isNotEmpty) {
        await prefs.setString(_adminJwtStorageKey, token);
      } else {
        await prefs.remove(_adminJwtStorageKey);
      }
    } catch (e) {
      debugPrint('AdminAuthGate._persistAdminTokenToLocalStorage skipped: $e');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleAdminLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter admin email and password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final profile = await AuthService.instance.signInWithPassword(
      email: email,
      password: password,
    );

    if (profile != null &&
        (profile.role == UserRole.admin || profile.role == UserRole.superAdmin)) {
      await _persistAdminTokenToLocalStorage(HostingerApiClient.instance.adminToken);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (profile == null) {
      await _persistAdminTokenToLocalStorage(null);
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ?? 'Authentication failed';
      });
    } else if (profile.role != UserRole.admin && profile.role != UserRole.superAdmin) {
      await _persistAdminTokenToLocalStorage(null);
      setState(() {
        _errorMessage = 'Access Denied: Account is not authorized for Admin Console';
      });
    }
  }

  Future<void> _handleDemoAdminLogin() async {
    if (kReleaseMode) {
      setState(() {
        _errorMessage = 'Demo access is disabled in production builds. Please sign in with administrator credentials.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await AuthService.instance.signInDemo(UserRole.superAdmin);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: AuthService.instance.currentProfileNotifier,
      builder: (context, profile, _) {
        // Authorized Super Admin or Admin access
        if (profile != null && (profile.role == UserRole.admin || profile.role == UserRole.superAdmin)) {
          return const AdminDashboardScreen();
        }

        // Unauthorized or unauthenticated: Render Soft Warm Executive Parsalpanda Admin Login
        return Scaffold(
          backgroundColor: AppColors.backgroundLight,
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFAF6F0), Color(0xFFF5ECE0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Container(
                  width: 440,
                  padding: const EdgeInsets.all(36.0),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFFFFF), Color(0xFFFDFBF7)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.borderLight, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Full Parsalpanda Brand Logo
                      const Center(
                        child: ParsalpandaBrandLogo.full(
                          size: 112,
                          borderRadius: 22,
                        ),
                      ),
                      const SizedBox(height: 18),

                      const Text(
                        'PARSALPANDA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Super Admin Web Control Center',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 26),

                      // Access Denied / Error Banner
                      if (_errorMessage != null || (profile != null && profile.role != UserRole.admin && profile.role != UserRole.superAdmin)) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.errorLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, color: AppColors.error, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage ?? 'Access Denied: Insufficient administrator privileges.',
                                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      // Email Input
                      const Text('Admin Email', style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _emailController,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'admin@parsalpanda.com',
                          hintStyle: const TextStyle(color: AppColors.textTertiary),
                          prefixIcon: const Icon(Icons.email_outlined, color: AppColors.textSecondary, size: 18),
                          filled: true,
                          fillColor: AppColors.surfaceContainerLight,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Password Input
                      const Text('Password', style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          hintStyle: const TextStyle(color: AppColors.textTertiary),
                          prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textSecondary, size: 18),
                          filled: true,
                          fillColor: AppColors.surfaceContainerLight,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                        onSubmitted: (_) => _handleAdminLogin(),
                      ),
                      const SizedBox(height: 24),

                      // Sign In Button
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleAdminLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                )
                              : const Text('Sign In to Control Center', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.22),
                            ),
                          ),
                          child: const Text(
                            'Parsalpanda Admin • v2.6',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                      if (!kReleaseMode) ...[
                        const SizedBox(height: 14),
                        // Demo Super Admin 1-Click Access (Development / Testing Only)
                        OutlinedButton.icon(
                          onPressed: _isLoading ? null : _handleDemoAdminLogin,
                          icon: const Icon(Icons.key, color: AppColors.primary, size: 16),
                          label: const Text('Demo Super Admin (1-Click Access)', style: TextStyle(color: AppColors.primaryDark, fontSize: 13, fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
                            backgroundColor: AppColors.primaryLight,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
