import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'otp_verification_screen.dart';
import 'partner_auth_screen.dart';
import '../role_selector_screen.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const String _supportWhatsAppUrl = 'https://wa.me/923462417935';

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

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
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    final atIndex = email.indexOf('@');
    if (atIndex <= 0) return false;
    final domain = email.substring(atIndex + 1);
    return domain.contains('.') && !domain.startsWith('.') && !domain.endsWith('.');
  }

  Future<void> _openWhatsAppSupport() async {
    final uri = Uri.parse(_supportWhatsAppUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp Support. Please contact +92 346 2417935.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp Support. Please contact +92 346 2417935.')),
        );
      }
    }
  }

  Future<void> _handleSendOtp() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty || phone.length < 9) {
      setState(() {
        _errorMessage = 'Please enter a valid Pakistani phone number';
      });
      return;
    }

    final email = _emailController.text.trim();
    if (email.isEmpty || !_isValidEmail(email)) {
      setState(() {
        _errorMessage = 'Please enter a valid email address to receive your verification code';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final fullName = _nameController.text.trim();
    final formattedPhone = phone.startsWith('+92')
        ? phone
        : phone.startsWith('0')
            ? '+92${phone.substring(1)}'
            : '+92$phone';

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
          ),
        ),
      );
    } else {
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ?? 'Failed to send verification email';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                      const SizedBox(height: AppSpacing.md),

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
                        child: const Icon(Icons.shopping_bag_outlined, size: 48, color: Colors.white),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      const Text(
                        'BATKHELA MARKETPLACE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Enter your mobile number & email to receive an instant verification code',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
                      ),

                      const SizedBox(height: AppSpacing.xxl),

                      // Error Message Banner
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.15),
                            borderRadius: AppRadius.roundedMd,
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // Phone Number Input Field (Dark Theme)
                      Container(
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
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Customer Full Name Input Field (Matching Dark Theme)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.85),
                          borderRadius: AppRadius.roundedLg,
                          border: Border.all(color: Colors.white38, width: 1.2),
                        ),
                        child: Row(
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
                              child: Icon(Icons.person_outline, color: Colors.white70, size: 20),
                            ),
                            Expanded(
                              child: TextField(
                                key: const Key('login_name_field'),
                                controller: _nameController,
                                keyboardType: TextInputType.name,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                cursorColor: AppColors.primaryLight,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: const InputDecoration(
                                  filled: false,
                                  isDense: true,
                                  hintText: 'Full Name (e.g. Muhammad Ahmad)',
                                  hintStyle: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 14,
                                    fontWeight: FontWeight.normal,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  errorBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 14),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Email Address Input Field (Matching Dark Theme — No White Fill or Border Overlap)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.85),
                          borderRadius: AppRadius.roundedLg,
                          border: Border.all(color: Colors.white38, width: 1.2),
                        ),
                        child: Row(
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
                              child: Icon(Icons.email_outlined, color: Colors.white70, size: 20),
                            ),
                            Expanded(
                              child: TextField(
                                key: const Key('login_email_field'),
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                cursorColor: AppColors.primaryLight,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  filled: false,
                                  isDense: true,
                                  hintText: LocaleController.instance.tr('email_required_label'),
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
                                onSubmitted: (_) => _handleSendOtp(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Submit Button (Instant Email OTP)
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _handleSendOtp,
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

                      const SizedBox(height: AppSpacing.xl),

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
