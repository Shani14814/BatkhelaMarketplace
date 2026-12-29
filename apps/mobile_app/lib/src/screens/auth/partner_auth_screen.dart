import 'package:flutter/material.dart';
import 'package:marketplace_core/marketplace_core.dart';
import '../../data/vendor_demo_data.dart';
import '../../data/rider_demo_data.dart';
import '../../services/live_sync_controller.dart';

/// Unified Dark-Themed Merchant & Rider Authentication Screen (Sign In | Create Account)
class PartnerAuthScreen extends StatefulWidget {
  final String role; // 'vendor' or 'rider'
  final String? initialPhone;
  final bool startOnSignUp;

  const PartnerAuthScreen({
    super.key,
    required this.role,
    this.initialPhone,
    this.startOnSignUp = false,
  });

  @override
  State<PartnerAuthScreen> createState() => _PartnerAuthScreenState();
}

class _PartnerAuthScreenState extends State<PartnerAuthScreen> {
  final _signInFormKey = GlobalKey<FormState>();
  final _signUpFormKey = GlobalKey<FormState>();

  late bool _isSignUpMode;
  bool _isLoading = false;
  bool _obscureSignInPass = true;
  bool _obscureSignUpPass = true;
  bool _obscureConfirmPass = true;
  String? _errorMessage;

  // Sign In controllers
  final _identifierCtrl = TextEditingController();
  final _signInPasswordCtrl = TextEditingController();

  // Sign Up shared controllers
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _signUpPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  late final TextEditingController _phoneCtrl;
  final _emailCtrl = TextEditingController();
  final _cnicCtrl = TextEditingController();

  // Vendor-specific controllers
  final _storeNameCtrl = TextEditingController();
  final _storeAddressCtrl = TextEditingController();
  final _prepTimeCtrl = TextEditingController(text: '20-30 min');
  String _selectedCategory = 'Restaurants & BBQ';
  double? _shopLat;
  double? _shopLng;
  double _deliveryRadiusKm = 5.0;

  // Rider-specific controllers
  final _vehicleModelCtrl = TextEditingController(text: 'Honda CG 125');
  final _plateNumberCtrl = TextEditingController();
  final _licenseNumberCtrl = TextEditingController();
  String _selectedVehicleType = 'Motorcycle (125cc)';
  String _selectedZone = 'Main Bazaar & Hospital Road';

  static const List<String> _vendorCategories = [
    'Restaurants & BBQ',
    'Fresh Grocery',
    'Pharmacy & Health',
    'Fruits & Vegetables',
    'Bakery & Sweets',
    'General Stores',
  ];

  static const List<String> _batkhelaLandmarks = [
    'Main GT Road',
    'Bypass Chowk',
    'Hospital Road',
    'Thana Road',
    'Sabzi Mandi',
    'College Road',
  ];

  static const List<String> _vehicleTypes = [
    'Motorcycle (125cc)',
    'Motorcycle (70cc)',
    'Scooter (100cc/125cc)',
    'Bicycle / Cargo E-Bike',
  ];

  static const List<String> _batkhelaZones = [
    'Main Bazaar & Hospital Road',
    'Thana Road & Malakand Bypass',
    'Degree College & Civil Hospital Colony',
    'Old Bus Stand & Sabzi Mandi',
    'All Batkhela Zones',
  ];

  bool get _isVendor => widget.role.toLowerCase() == 'vendor';

  @override
  void initState() {
    super.initState();
    _isSignUpMode = widget.startOnSignUp;
    final cleanPhone = (widget.initialPhone ?? '').replaceFirst(RegExp(r'^\+92\s*'), '').trim();
    _phoneCtrl = TextEditingController(text: cleanPhone);
    if (cleanPhone.isNotEmpty) {
      _identifierCtrl.text = widget.initialPhone!.trim();
    }
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _signInPasswordCtrl.dispose();
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _signUpPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _cnicCtrl.dispose();
    _storeNameCtrl.dispose();
    _storeAddressCtrl.dispose();
    _prepTimeCtrl.dispose();
    _vehicleModelCtrl.dispose();
    _plateNumberCtrl.dispose();
    _licenseNumberCtrl.dispose();
    super.dispose();
  }

  String _formatPhone(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.startsWith('+92')) return cleaned;
    if (cleaned.startsWith('0')) return '+92${cleaned.substring(1)}';
    if (cleaned.startsWith('92')) return '+$cleaned';
    return '+92$cleaned';
  }

  void _syncRoleControllersAfterAuth(UserProfile profile) {
    if (profile.role == UserRole.vendor) {
      VendorDemoController.instance.lockToAuthenticatedStore(
        storeId: profile.storeId,
        isVerified: profile.isActive,
        applicationStatus: profile.status ?? (profile.isActive ? 'approved' : 'pending'),
      );
      if (profile.storeName != null && profile.storeName!.isNotEmpty) {
        VendorDemoController.instance.store.name = profile.storeName!;
      }
      VendorDemoController.instance.store.ownerName = profile.fullName;
      VendorDemoController.instance.store.phone = profile.phone;
    } else if (profile.role == UserRole.rider) {
      RiderDemoController.instance.syncFromUserProfile(profile);
    }
    LiveSyncController.instance.startLiveSync();
    LiveSyncController.instance.syncNow();
  }

  Future<void> _handleSignIn() async {
    if (!_signInFormKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final profile = await AuthService.instance.partnerLogin(
      identifier: _identifierCtrl.text.trim(),
      password: _signInPasswordCtrl.text,
      role: _isVendor ? 'vendor' : 'rider',
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (profile != null) {
      _syncRoleControllersAfterAuth(profile);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _errorMessage = AuthService.instance.errorNotifier.value ??
            'Invalid username/phone or password';
      });
    }
  }

  Future<void> _handleSignUp() async {
    if (!_signUpFormKey.currentState!.validate()) return;

    final pass = _signUpPasswordCtrl.text;
    if (pass != _confirmPasswordCtrl.text) {
      setState(() => _errorMessage = 'Passwords do not match');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final formattedPhone = _formatPhone(_phoneCtrl.text);
    final payload = <String, dynamic>{
      'role': _isVendor ? 'vendor' : 'rider',
      'full_name': _fullNameCtrl.text.trim(),
      'username': _usernameCtrl.text.trim().toLowerCase(),
      'password': pass,
      'phone': formattedPhone,
      if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
      'cnic': _cnicCtrl.text.trim(),
      if (_isVendor) ...{
        'store_name': _storeNameCtrl.text.trim(),
        'store_category': _selectedCategory,
        'store_address': _storeAddressCtrl.text.trim(),
        'prep_time': _prepTimeCtrl.text.trim(),
        if (_shopLat != null) 'lat': _shopLat,
        if (_shopLng != null) 'lng': _shopLng,
        'delivery_radius_km': _deliveryRadiusKm,
      } else ...{
        'vehicle_type': _selectedVehicleType,
        'vehicle_model': _vehicleModelCtrl.text.trim(),
        'vehicle_number': _plateNumberCtrl.text.trim(),
        'plate_number': _plateNumberCtrl.text.trim(),
        if (_licenseNumberCtrl.text.trim().isNotEmpty)
          'license_number': _licenseNumberCtrl.text.trim(),
        'preferred_zone': _selectedZone,
      },
    };

    final profile = await AuthService.instance.partnerRegister(payload);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (profile != null) {
      if (_isVendor) {
        VendorDemoController.instance.registerVendorStore(
          name: _storeNameCtrl.text.trim(),
          category: _selectedCategory,
          ownerName: _fullNameCtrl.text.trim(),
          phone: formattedPhone,
          address: _storeAddressCtrl.text.trim(),
          cnic: _cnicCtrl.text.trim(),
          lat: _shopLat,
          lng: _shopLng,
          deliveryRadiusKm: _deliveryRadiusKm,
          operatingHours: '10:00 AM – 11:00 PM (Daily)',
        );
      } else {
        RiderDemoController.instance.registerRider(
          name: _fullNameCtrl.text.trim(),
          phone: formattedPhone,
          vehicleType: _selectedVehicleType,
          vehicleModel: _vehicleModelCtrl.text.trim(),
          plateNumber: _plateNumberCtrl.text.trim(),
          licenseNumber: _licenseNumberCtrl.text.trim().isNotEmpty
              ? _licenseNumberCtrl.text.trim()
              : 'PENDING-VERIFY',
          cnic: _cnicCtrl.text.trim(),
          preferredZone: _selectedZone,
        );
      }
      _syncRoleControllersAfterAuth(profile);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      final errText = AuthService.instance.errorNotifier.value ??
          'Registration failed. Please verify your details and try again.';
      setState(() {
        _errorMessage = errText;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(errText),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
    }
  }

  InputDecoration _darkInputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
      prefixIcon: Icon(icon, color: Colors.white70, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFF1E293B).withValues(alpha: 0.88),
      border: const OutlineInputBorder(
        borderRadius: AppRadius.roundedLg,
        borderSide: BorderSide(color: Colors.white24),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: AppRadius.roundedLg,
        borderSide: BorderSide(color: Colors.white24, width: 1.1),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: AppRadius.roundedLg,
        borderSide: BorderSide(color: AppColors.primaryLight, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppRadius.roundedLg,
        borderSide: BorderSide(color: AppColors.error, width: 1.2),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: AppRadius.roundedLg,
        borderSide: BorderSide(color: AppColors.error, width: 1.5),
      ),
      errorStyle: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 11.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleTitle = _isVendor ? 'Merchant Portal' : 'Rider Partner Portal';
    final roleSubtitle = _isVendor
        ? 'Sign in to your store dashboard or create a new merchant account'
        : 'Sign in to your delivery radar or apply to join our Parsalpanda fleet';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          roleTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      extendBodyBehindAppBar: true,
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
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Parsalpanda Brand Logo
                const Center(
                  child: ParsalpandaBrandLogo.full(
                    size: 96,
                    borderRadius: 20,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  roleTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  roleSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                ),
                const SizedBox(height: 20),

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
                          onTap: () => setState(() {
                            _isSignUpMode = false;
                            _errorMessage = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: !_isSignUpMode ? AppColors.primary : Colors.transparent,
                              borderRadius: AppRadius.roundedMd,
                            ),
                            child: Text(
                              'Sign In',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: !_isSignUpMode ? Colors.white : Colors.white60,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _isSignUpMode = true;
                            _errorMessage = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: _isSignUpMode ? AppColors.primary : Colors.transparent,
                              borderRadius: AppRadius.roundedMd,
                            ),
                            child: Text(
                              'Create Account',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _isSignUpMode ? Colors.white : Colors.white60,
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
                const SizedBox(height: 18),

                // Server Error Banner
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.16),
                      borderRadius: AppRadius.roundedMd,
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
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
                  const SizedBox(height: 16),
                ],

                if (!_isSignUpMode) _buildSignInForm() else _buildSignUpForm(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInForm() {
    return Form(
      key: _signInFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _identifierCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Username or Phone Number',
              hint: 'e.g. khyber_bbq or 03451234567',
              icon: Icons.person_outline,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Please enter your username or phone number' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _signInPasswordCtrl,
            obscureText: _obscureSignInPass,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleSignIn(),
            decoration: _darkInputDecoration(
              label: 'Password',
              hint: 'Enter your password',
              icon: Icons.lock_outline,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureSignInPass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: Colors.white70,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureSignInPass = !_obscureSignInPass),
              ),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Please enter your password' : null,
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _handleSignIn,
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
                _isLoading
                    ? 'Signing In...'
                    : (_isVendor ? 'Sign In to Merchant Portal' : 'Sign In to Rider Portal'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => setState(() {
              _isSignUpMode = true;
              _errorMessage = null;
            }),
            child: Text(
              _isVendor
                  ? 'New Merchant? Create your store account'
                  : 'New Rider? Create your rider account',
              style: const TextStyle(color: AppColors.primaryLight, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignUpForm() {
    return Form(
      key: _signUpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Account Credentials',
            style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 10),

          TextFormField(
            controller: _fullNameCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: _isVendor ? 'Owner Full Name *' : 'Rider Full Legal Name *',
              hint: 'e.g. Zeeshan Khan',
              icon: Icons.person_outline,
            ),
            validator: (v) => (v == null || v.trim().length < 2) ? 'Full name is required' : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _usernameCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Username *',
              hint: 'e.g. zeeshan_shop (3-32 chars)',
              icon: Icons.alternate_email,
            ),
            validator: (v) {
              final clean = (v ?? '').trim().toLowerCase();
              if (!RegExp(r'^[a-z0-9._-]{3,32}$').hasMatch(clean)) {
                return 'Use 3-32 lowercase letters, numbers, ., _, or -';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _signUpPasswordCtrl,
            obscureText: _obscureSignUpPass,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Password *',
              hint: 'Minimum 6 characters',
              icon: Icons.lock_outline,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureSignUpPass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: Colors.white70,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureSignUpPass = !_obscureSignUpPass),
              ),
            ),
            validator: (v) =>
                (v == null || v.length < 6) ? 'Password must be at least 6 characters' : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirmPass,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Confirm Password *',
              hint: 'Re-enter your password',
              icon: Icons.lock_reset_outlined,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: Colors.white70,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureConfirmPass = !_obscureConfirmPass),
              ),
            ),
            validator: (v) =>
                (v != _signUpPasswordCtrl.text) ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Mobile Phone Number *',
              hint: 'e.g. 03451234567',
              icon: Icons.phone_outlined,
            ),
            validator: (v) =>
                (v == null || v.trim().replaceAll(RegExp(r'\D'), '').length < 9)
                    ? 'Valid Pakistani phone number is required'
                    : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'Email Address (Optional)',
              hint: 'name@example.com',
              icon: Icons.email_outlined,
            ),
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _cnicCtrl,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppColors.primaryLight,
            textInputAction: TextInputAction.next,
            decoration: _darkInputDecoration(
              label: 'CNIC Number *',
              hint: 'e.g. 15402-1234567-1',
              icon: Icons.badge_outlined,
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'CNIC number is required' : null,
          ),
          const SizedBox(height: 18),

          if (_isVendor) ..._buildVendorFields() else ..._buildRiderFields(),

          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.16),
                borderRadius: AppRadius.roundedMd,
                border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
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
          ],

          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _handleSignUp,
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
                  : const Icon(Icons.how_to_reg_rounded, size: 20),
              label: Text(
                _isLoading
                    ? 'Creating Account...'
                    : (_isVendor ? 'Create Merchant Account' : 'Create Rider Account'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildVendorFields() {
    return [
      const Text(
        'Store Details',
        style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 13),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: _storeNameCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: AppColors.primaryLight,
        textInputAction: TextInputAction.next,
        decoration: _darkInputDecoration(
          label: 'Store / Business Name *',
          hint: 'e.g. Khyber Shinwari BBQ',
          icon: Icons.storefront_outlined,
        ),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Store name is required' : null,
      ),
      const SizedBox(height: 12),
      const Text(
        'Store Category',
        style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _vendorCategories.map((cat) {
          final selected = cat == _selectedCategory;
          return ChoiceChip(
            label: Text(cat),
            selected: selected,
            selectedColor: AppColors.primary,
            backgroundColor: const Color(0xFF1E293B),
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            side: BorderSide(color: selected ? AppColors.primaryLight : Colors.white24),
            onSelected: (_) => setState(() => _selectedCategory = cat),
          );
        }).toList(),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: _batkhelaLandmarks.map((lm) {
          return ActionChip(
            label: Text(lm, style: const TextStyle(fontSize: 11, color: Colors.white70)),
            backgroundColor: const Color(0xFF1E293B),
            side: const BorderSide(color: Colors.white24),
            onPressed: () => setState(() => _storeAddressCtrl.text = '$lm, Batkhela'),
          );
        }).toList(),
      ),
      const SizedBox(height: 8),
      TextFormField(
        controller: _storeAddressCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: AppColors.primaryLight,
        maxLines: 2,
        decoration: _darkInputDecoration(
          label: 'Store Physical Address *',
          hint: 'e.g. Shop #4, Main GT Road, Batkhela',
          icon: Icons.location_on_outlined,
        ),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Store address is required' : null,
      ),
      const SizedBox(height: 14),
      GpsLocationPickerCard(
        initialLat: _shopLat,
        initialLng: _shopLng,
        initialAddress: _storeAddressCtrl.text,
        initialRadiusKm: _deliveryRadiusKm,
        showRadiusField: true,
        darkTheme: true,
        title: 'Pin Shop GPS Location & Delivery Radius',
        onLocationChanged: (loc) {
          setState(() {
            _shopLat = loc.lat;
            _shopLng = loc.lng;
            _deliveryRadiusKm = loc.deliveryRadiusKm;
            if (loc.address.trim().isNotEmpty &&
                !loc.address.contains(loc.lat.toStringAsFixed(5))) {
              _storeAddressCtrl.text = loc.address;
            }
          });
        },
      ),
    ];
  }

  List<Widget> _buildRiderFields() {
    return [
      const Text(
        'Vehicle & Fleet Details',
        style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 13),
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _selectedVehicleType,
        dropdownColor: const Color(0xFF1E293B),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: _darkInputDecoration(
          label: 'Vehicle Type *',
          hint: 'Select vehicle',
          icon: Icons.two_wheeler_outlined,
        ),
        items: _vehicleTypes
            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
            .toList(),
        onChanged: (v) {
          if (v != null) setState(() => _selectedVehicleType = v);
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _vehicleModelCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: AppColors.primaryLight,
        decoration: _darkInputDecoration(
          label: 'Vehicle Make & Model *',
          hint: 'e.g. Honda CG 125',
          icon: Icons.directions_bike_outlined,
        ),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Vehicle model is required' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _plateNumberCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: AppColors.primaryLight,
        decoration: _darkInputDecoration(
          label: 'Vehicle Plate Number *',
          hint: 'e.g. BK-M-2025-88',
          icon: Icons.confirmation_number_outlined,
        ),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Plate number is required' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _licenseNumberCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: AppColors.primaryLight,
        decoration: _darkInputDecoration(
          label: 'Driving License (Optional)',
          hint: 'e.g. DL-MALAKAND-2025',
          icon: Icons.credit_card_outlined,
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _selectedZone,
        dropdownColor: const Color(0xFF1E293B),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: _darkInputDecoration(
          label: 'Preferred Operating Zone *',
          hint: 'Select zone',
          icon: Icons.map_outlined,
        ),
        items: _batkhelaZones
            .map((z) => DropdownMenuItem(value: z, child: Text(z)))
            .toList(),
        onChanged: (v) {
          if (v != null) setState(() => _selectedZone = v);
        },
      ),
    ];
  }
}
