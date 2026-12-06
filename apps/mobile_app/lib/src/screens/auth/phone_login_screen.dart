import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'otp_verification_screen.dart';
import 'vendor_registration_screen.dart';
import 'rider_registration_screen.dart';
import '../role_selector_screen.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  String _verificationChannel = 'whatsapp';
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
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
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
    if (_verificationChannel == 'email') {
      if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
        setState(() {
          _errorMessage = 'Please enter a valid email address for Email OTP';
        });
        return;
      }
    } else if (email.isNotEmpty && (!email.contains('@') || !email.contains('.'))) {
      setState(() {
        _errorMessage = 'Please enter a valid email address or leave it empty';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final formattedPhone = phone.startsWith('+92')
        ? phone
        : phone.startsWith('0')
            ? '+92${phone.substring(1)}'
            : '+92$phone';

    final success = await AuthService.instance.sendPhoneOtp(
      formattedPhone,
      channel: _verificationChannel,
      email: email.isNotEmpty ? email : null,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (context) => OtpVerificationScreen(
            phoneNumber: formattedPhone,
            verificationChannel: _verificationChannel,
            email: email.isNotEmpty ? email : null,
          ),
        ),
      );
    } else {
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ?? 'Failed to send OTP code';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryDark, Color(0xFF0F172A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),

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
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'Enter your mobile number to sign in or register',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),

              const Spacer(flex: 2),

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

              // Phone Number Input Field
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
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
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
                        onSubmitted: (_) => _handleSendOtp(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Optional / Email OTP Address Input
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: _verificationChannel == 'email'
                      ? LocaleController.instance.tr('email_required_label')
                      : LocaleController.instance.tr('email_optional_label'),
                  hintText: 'you@example.com',
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: const OutlineInputBorder(borderRadius: AppRadius.roundedLg),
                ),
              ),
              const SizedBox(height: 12),

              // Verification Channel Selector
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      selected: _verificationChannel == 'whatsapp',
                      onSelected: _isLoading
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() {
                                  _verificationChannel = 'whatsapp';
                                  _errorMessage = null;
                                });
                              }
                            },
                      avatar: const Icon(Icons.chat_outlined, size: 16),
                      label: Text(LocaleController.instance.tr('channel_whatsapp')),
                      selectedColor: AppColors.primary.withValues(alpha: 0.14),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      selected: _verificationChannel == 'email',
                      onSelected: _isLoading
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() {
                                  _verificationChannel = 'email';
                                  _errorMessage = null;
                                });
                              }
                            },
                      avatar: const Icon(Icons.mark_email_read_outlined, size: 16),
                      label: Text(LocaleController.instance.tr('channel_email')),
                      selectedColor: AppColors.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSendOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
                    elevation: 4,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : Text(
                          _verificationChannel == 'email'
                              ? LocaleController.instance.tr('send_email_code_btn')
                              : LocaleController.instance.tr('send_code_btn'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                ),
              ),

              const Spacer(flex: 3),

              // Partner Registration Row
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => VendorRegistrationScreen(
                            initialPhone: _phoneController.text.isNotEmpty
                                ? '+92 ${_phoneController.text.trim()}'
                                : null,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.storefront_outlined, color: AppColors.primaryLight, size: 16),
                    label: const Text(
                      'Join as Merchant',
                      style: TextStyle(color: AppColors.primaryLight, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Text('•', style: TextStyle(color: Colors.white38)),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => RiderRegistrationScreen(
                            initialPhone: _phoneController.text.isNotEmpty
                                ? '+92 ${_phoneController.text.trim()}'
                                : null,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.two_wheeler_outlined, color: AppColors.primaryLight, size: 16),
                    label: const Text(
                      'Join as Rider',
                      style: TextStyle(color: AppColors.primaryLight, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              if (!kReleaseMode) ...[
                // Demo Testing Mode Option (Debug / Testing Builds Only)
                TextButton.icon(
                  onPressed: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(builder: (context) => const RoleSelectorScreen()),
                    );
                  },
                  icon: const Icon(Icons.developer_mode, color: Colors.white70, size: 16),
                  label: const Text(
                    'Switch to Demo Testing Mode (Role Selector)',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
