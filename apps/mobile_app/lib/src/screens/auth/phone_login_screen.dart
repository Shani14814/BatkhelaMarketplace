import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'otp_verification_screen.dart';
import 'partner_auth_screen.dart';
import '../role_selector_screen.dart';
import '../../services/live_sync_controller.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const String _supportWhatsAppUrl = 'https://wa.me/923462417935';

  // Tab & mode state: Sign In (default) | Create Account; Sign In supports Password or Email OTP
  bool _isCreateAccountMode = false;
  bool _useEmailOtpForSignIn = false;
  bool _obscureSignInPass = true;
  bool _obscureSignUpPass = true;
  bool _isLoading = false;
  String? _errorMessage;

  // Sign In (Password) controllers
  final TextEditingController _signInIdentifierController = TextEditingController();
  final TextEditingController _signInPasswordController = TextEditingController();

  // Create Account & Email OTP Sign In controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _signUpPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    LocaleController.instance.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocaleController.instance.removeListener(_onLocaleChanged);
    _signInIdentifierController.dispose();
    _signInPasswordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _signUpPasswordController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    final atIndex = email.indexOf('@');
    if (atIndex <= 0) return false;
    final domain = email.substring(atIndex + 1);
    return domain.contains('.') && !domain.startsWith('.') && !domain.endsWith('.');
  }

  String _formatPakPhone(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.startsWith('+92')) return cleaned;
    if (cleaned.startsWith('0')) return '+92${cleaned.substring(1)}';
    if (cleaned.startsWith('92') && cleaned.length >= 11) return '+$cleaned';
    return '+92$cleaned';
  }

  Future<void> _openWhatsAppSupport() async {
    final uri = Uri.parse(_supportWhatsAppUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open WhatsApp Support. Please contact +92 346 2417935.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open WhatsApp Support. Please contact +92 346 2417935.'),
          ),
        );
      }
    }
  }

  Future<void> _handlePasswordSignIn() async {
    final identifier = _signInIdentifierController.text.trim();
    final password = _signInPasswordController.text;

    if (identifier.isEmpty) {
      setState(() => _errorMessage = 'Please enter your phone number or email address');
      return;
    }
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Please enter your password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final profile = await AuthService.instance.customerLogin(
      identifier: identifier,
      password: password,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (profile != null) {
      LiveSyncController.instance.startLiveSync();
      unawaited(LiveSyncController.instance.syncNow());
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } else {
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ??
            'Invalid phone/email or password';
      });
    }
  }

  Future<void> _handleSendOtp({required bool isSignUp}) async {
    final fullName = _nameController.text.trim();
    if (isSignUp && fullName.length < 2) {
      setState(() => _errorMessage = 'Please enter your full name');
      return;
    }

    final phone = _phoneController.text.trim();
    if (phone.isEmpty || phone.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => _errorMessage = 'Please enter a valid Pakistani phone number');
      return;
    }

    final email = _emailController.text.trim();
    if (email.isEmpty || !_isValidEmail(email)) {
      setState(() {
        _errorMessage = 'Please enter a valid email address to receive your verification code';
      });
      return;
    }

    final password = isSignUp ? _signUpPasswordController.text : '';
    if (isSignUp && password.length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters long');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final formattedPhone = _formatPakPhone(phone);

    final success = await AuthService.instance.sendPhoneOtp(
      formattedPhone,
      channel: 'email',
      email: email,
      fullName: fullName.isNotEmpty ? fullName : null,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (context) => OtpVerificationScreen(
            phoneNumber: formattedPhone,
            verificationChannel: 'email',
            email: email,
            fullName: fullName.isNotEmpty ? fullName : null,
            password: isSignUp ? password : null,
          ),
        ),
      );
    } else {
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ?? 'Failed to send verification email';
      });
    }
  }

  Widget _buildDarkInputField({
    required Key fieldKey,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.85),
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: Colors.white38, width: 1.2),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
            child: Icon(icon, color: Colors.white70, size: 20),
          ),
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              textInputAction: textInputAction,
              obscureText: obscureText,
              cursorColor: AppColors.primaryLight,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                filled: false,
                isDense: true,
                hintText: hintText,
                hintStyle: const TextStyle(
                  color: Colors.white54,
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 14),
              ),
              onSubmitted: onSubmitted,
            ),
          ),
          ?suffixIcon,
        ],
      ),
    );
  }

  Widget _buildPakPhoneField() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.85),
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: Colors.white38, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: Colors.white24)),
            ),
            child: const Row(
              children: [
                Text('🇵🇰', style: TextStyle(fontSize: 20)),
                SizedBox(width: AppSpacing.xs),
                Text(
                  '+92',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TextField(
              key: const Key('login_phone_field'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              cursorColor: AppColors.primaryLight,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
              decoration: const InputDecoration(
                filled: false,
                isDense: true,
                hintText: '345 1234567',
                hintStyle: TextStyle(
                  color: Colors.white54,
                  fontSize: 15,
                  fontWeight: FontWeight.normal,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subtitleText = _isCreateAccountMode
        ? 'Create your customer account with Email OTP & password for instant future logins'
        : (_useEmailOtpForSignIn
            ? 'Enter your mobile number & email to receive an instant verification code'
            : 'Sign in with your phone/email & password to continue shopping');

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryDark, Color(0xFF0F172A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - (AppSpacing.lg * 2)).clamp(0.0, double.infinity),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: AppSpacing.sm),

                      // Marketplace Brand Icon & Logo
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: AppRadius.roundedXl,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x44006D77),
                              blurRadius: 20,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.shopping_bag_outlined, size: 46, color: Colors.white),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      const Text(
                        'BATKHELA MARKETPLACE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitleText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // Segmented Toggle: Sign In | Create Account
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: AppRadius.roundedLg,
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                key: const Key('customer_tab_signin'),
                                onTap: () => setState(() {
                                  _isCreateAccountMode = false;
                                  _errorMessage = null;
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: !_isCreateAccountMode ? AppColors.primary : Colors.transparent,
                                    borderRadius: AppRadius.roundedMd,
                                  ),
                                  child: Text(
                                    'Sign In',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: !_isCreateAccountMode ? Colors.white : Colors.white60,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                key: const Key('customer_tab_signup'),
                                onTap: () => setState(() {
                                  _isCreateAccountMode = true;
                                  _useEmailOtpForSignIn = false;
                                  _errorMessage = null;
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: _isCreateAccountMode ? AppColors.primary : Colors.transparent,
                                    borderRadius: AppRadius.roundedMd,
                                  ),
                                  child: Text(
                                    'Create Account',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _isCreateAccountMode ? Colors.white : Colors.white60,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // Error Message Banner
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.15),
                            borderRadius: AppRadius.roundedMd,
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Color(0xFFFCA5A5), size: 18),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(color: Color(0xFFFECACA), fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      if (!_isCreateAccountMode && !_useEmailOtpForSignIn) ...[
                        // SIGN IN TAB (Phone/Email + Password)
                        _buildDarkInputField(
                          fieldKey: const Key('customer_signin_identifier_field'),
                          controller: _signInIdentifierController,
                          hintText: 'Phone Number or Email Address',
                          icon: Icons.person_outline,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildDarkInputField(
                          fieldKey: const Key('customer_signin_password_field'),
                          controller: _signInPasswordController,
                          hintText: 'Password',
                          icon: Icons.lock_outline,
                          obscureText: _obscureSignInPass,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handlePasswordSignIn(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureSignInPass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: Colors.white70,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscureSignInPass = !_obscureSignInPass),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            key: const Key('customer_signin_submit_btn'),
                            onPressed: _isLoading ? null : _handlePasswordSignIn,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
                              elevation: 4,
                            ),
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                : const Icon(Icons.login_rounded, size: 20),
                            label: Text(
                              _isLoading ? 'Signing In...' : 'Sign In',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        TextButton.icon(
                          key: const Key('customer_signin_otp_toggle_btn'),
                          onPressed: () => setState(() {
                            _useEmailOtpForSignIn = true;
                            _errorMessage = null;
                          }),
                          icon: const Icon(Icons.mark_email_read_outlined, color: AppColors.primaryLight, size: 16),
                          label: const Text(
                            'Sign in with Email OTP instead',
                            style: TextStyle(color: AppColors.primaryLight, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ] else if (!_isCreateAccountMode && _useEmailOtpForSignIn) ...[
                        // EMAIL OTP SIGN-IN FALLBACK (for OTP-only accounts / forgot password)
                        _buildPakPhoneField(),
                        const SizedBox(height: AppSpacing.md),
                        _buildDarkInputField(
                          fieldKey: const Key('login_email_field'),
                          controller: _emailController,
                          hintText: LocaleController.instance.tr('email_required_label'),
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handleSendOtp(isSignUp: false),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: _isLoading ? null : () => _handleSendOtp(isSignUp: false),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
                              elevation: 4,
                            ),
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                : const Icon(Icons.mark_email_read_outlined, size: 20),
                            label: Text(
                              _isLoading
                                  ? 'Sending Code...'
                                  : LocaleController.instance.tr('send_email_code_btn'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        TextButton.icon(
                          onPressed: () => setState(() {
                            _useEmailOtpForSignIn = false;
                            _errorMessage = null;
                          }),
                          icon: const Icon(Icons.lock_outline, color: AppColors.primaryLight, size: 16),
                          label: const Text(
                            'Back to Password Sign In',
                            style: TextStyle(color: AppColors.primaryLight, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ] else ...[
                        // CREATE ACCOUNT TAB (Full Name, Phone +92, Email, Password -> Email OTP)
                        _buildDarkInputField(
                          fieldKey: const Key('login_name_field'),
                          controller: _nameController,
                          hintText: 'Full Name (e.g. Muhammad Ahmad)',
                          icon: Icons.person_outline,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildPakPhoneField(),
                        const SizedBox(height: AppSpacing.md),
                        _buildDarkInputField(
                          fieldKey: const Key('login_email_field'),
                          controller: _emailController,
                          hintText: LocaleController.instance.tr('email_required_label'),
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildDarkInputField(
                          fieldKey: const Key('login_password_field'),
                          controller: _signUpPasswordController,
                          hintText: 'Create Password (min 6 characters)',
                          icon: Icons.lock_outline,
                          obscureText: _obscureSignUpPass,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handleSendOtp(isSignUp: true),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureSignUpPass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: Colors.white70,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscureSignUpPass = !_obscureSignUpPass),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            key: const Key('customer_signup_submit_btn'),
                            onPressed: _isLoading ? null : () => _handleSendOtp(isSignUp: true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
                              elevation: 4,
                            ),
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                : const Icon(Icons.mark_email_read_outlined, size: 20),
                            label: Text(
                              _isLoading
                                  ? 'Sending Verification Code...'
                                  : LocaleController.instance.tr('send_email_code_btn'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.lg),

                      // Partner Portal Row (Login / Join for Merchants & Riders)
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (context) => PartnerAuthScreen(
                                    role: 'vendor',
                                    initialPhone: _phoneController.text.isNotEmpty
                                        ? '+92 ${_phoneController.text.trim()}'
                                        : null,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.storefront_outlined, color: AppColors.primaryLight, size: 16),
                            label: const Text(
                              'Merchant Login / Join',
                              style: TextStyle(color: AppColors.primaryLight, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Text('•', style: TextStyle(color: Colors.white38)),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (context) => PartnerAuthScreen(
                                    role: 'rider',
                                    initialPhone: _phoneController.text.isNotEmpty
                                        ? '+92 ${_phoneController.text.trim()}'
                                        : null,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.two_wheeler_outlined, color: AppColors.primaryLight, size: 16),
                            label: const Text(
                              'Rider Login / Join',
                              style: TextStyle(color: AppColors.primaryLight, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),

                      // Subtle WhatsApp Support Contact Link
                      TextButton.icon(
                        onPressed: _openWhatsAppSupport,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                        ),
                        icon: const Icon(Icons.chat_outlined, color: Color(0xFF25D366), size: 16),
                        label: const Text(
                          'Need help? Contact WhatsApp Support',
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),

                      if (!kReleaseMode) ...[
                        // Demo Testing Mode Option (Debug / Testing Builds Only)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(builder: (context) => const RoleSelectorScreen()),
                            );
                          },
                          icon: const Icon(Icons.developer_mode, color: Colors.white54, size: 16),
                          label: const Text(
                            'Switch to Demo Testing Mode (Role Selector)',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
