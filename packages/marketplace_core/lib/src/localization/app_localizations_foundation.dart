import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/hostinger_api_client.dart';

/// Localization Foundation for English and Urdu (with RTL support)
class AppLocalizationFoundation {
  static const List<Locale> supportedLocales = [
    Locale('en', 'US'), // English
    Locale('ur', 'PK'), // Urdu
  ];

  static const Locale defaultLocale = Locale('en', 'US');

  static const Map<String, Map<String, String>> translations = {
    'en': {
      // Brand & Auth / OTP
      'brand_title': 'BATKHELA MARKETPLACE',
      'login_subtitle': 'Shop local Batkhela bazaar & restaurants',
      'phone_label': 'Phone Number',
      'email_optional_label': 'Email Address (Optional)',
      'email_required_label': 'Email Address (Required for Email OTP)',
      'channel_whatsapp': 'WhatsApp Verify',
      'channel_email': 'Email OTP',
      'send_code_btn': 'Send Verification Code',
      'send_email_code_btn': 'Send Email Verification Code',
      'otp_title': 'Verification Code',
      'otp_open_whatsapp': 'Open WhatsApp to Verify',
      'otp_email_sent': 'Email OTP Sent ({email})',
      'otp_resend_code': 'Resend Verification Code',
      'otp_verify_btn': 'Verify & Continue',
      'demo_mode_switch': 'Switch to Demo Testing Mode (Role Selector)',

      // Customer Navigation
      'nav_home': 'Home',
      'nav_explore': 'Explore',
      'nav_cart': 'Cart',
      'nav_search': 'Search',
      'nav_orders': 'Orders',
      'nav_profile': 'Profile',

      // Vendor Navigation
      'nav_dashboard': 'Dashboard',
      'nav_products': 'Products',
      'nav_business': 'Business',
      'nav_more': 'More',

      // Rider Navigation
      'nav_radar': 'Radar',
      'nav_deliveries': 'Deliveries',
      'nav_earnings': 'Earnings',

      // Customer Home & Actions
      'home_popular_picks': 'Popular Picks',
      'home_popular_stores': 'Popular Stores in Batkhela',
      'home_see_all': 'See All →',
      'home_track_live_rider': 'Track Live Rider & Route',
      'home_detect_gps': 'Detect My Real Exact GPS Location',

      // Cart & Checkout
      'cart_empty_title': 'Your Cart is Empty',
      'cart_empty_subtitle':
          'Browse Batkhela restaurants, grocery stores & pharmacies to add items to your cart.',
      'cart_explore_btn': 'Explore Batkhela Marketplace',
      'cart_title': 'Your Cart ({count})',
      'cart_shop': 'Shop: {shop}',
      'cart_clear': 'Clear',
      'cart_subtotal': 'Subtotal',
      'cart_delivery_fee': 'Delivery Fee',
      'cart_free': 'FREE',
      'cart_platform_fee': 'Platform Fee',
      'cart_total_payable': 'Total Payable',
      'cart_proceed_checkout': 'Proceed to Checkout',
      'checkout_title': 'Checkout',
      'checkout_subtitle': 'Confirm your delivery pin & payment',
      'checkout_payment_method': 'Payment Method',
      'checkout_jazzcash': 'JazzCash Mobile Account',
      'checkout_easypaisa': 'EasyPaisa Mobile Account',
      'checkout_upload_subtitle': 'Transfer & upload payment screenshot',

      // Vendor Dashboard & More
      'vendor_orders_queue': 'Orders Queue',
      'vendor_add_product': 'Add Product',
      'vendor_store_profile': 'Store Profile',
      'vendor_riders_hub': 'Riders Hub',

      // Rider Screens
      'rider_deliveries_hub': 'Deliveries Hub',
      'rider_my_earnings': 'My Earnings',
      'rider_open_route': 'Open Route',

      // Language Switcher
      'lang_title': 'Language / زبان',
      'lang_preference': 'Language Preference',
      'lang_choose': 'Choose App Language',
      'lang_english': 'English',
      'lang_urdu': 'اردو (Urdu)',
      'lang_current_en': 'English (Urdu supported)',
      'lang_current_ur': 'اردو (RTL فعال)',
      'lang_saved_en': 'App language switched to English.',
      'lang_saved_ur': 'ایپ کی زبان اردو میں تبدیل کر دی گئی ہے۔',
    },
    'ur': {
      // Brand & Auth / OTP
      'brand_title': 'بٹ خیلہ مارکیٹ پلیس',
      'login_subtitle': 'مقامی بٹ خیلہ بازار اور ریسٹورنٹس سے خریداری کریں',
      'phone_label': 'فون نمبر',
      'email_optional_label': 'ای میل ایڈریس (اختیاری)',
      'email_required_label': 'ای میل ایڈریس (ای میل کوڈ کے لیے لازمی)',
      'channel_whatsapp': 'واٹس ایپ تصدیق',
      'channel_email': 'ای میل او ٹی پی',
      'send_code_btn': 'تصدیقی کوڈ بھیجیں',
      'send_email_code_btn': 'ای میل تصدیقی کوڈ بھیجیں',
      'otp_title': 'تصدیقی کوڈ',
      'otp_open_whatsapp': 'تصدیق کے لیے واٹس ایپ کھولیں',
      'otp_email_sent': 'ای میل کوڈ بھیجا گیا ({email})',
      'otp_resend_code': 'کوڈ دوبارہ بھیجیں',
      'otp_verify_btn': 'تصدیق کریں اور آگے بڑھیں',
      'demo_mode_switch': 'ڈیمو ٹیسٹنگ موڈ میں جائیں (کردار منتخب کریں)',

      // Customer Navigation
      'nav_home': 'ہوم',
      'nav_explore': 'دریافت کریں',
      'nav_cart': 'ٹوکری',
      'nav_search': 'تلاش',
      'nav_orders': 'آرڈرز',
      'nav_profile': 'پروفائل',

      // Vendor Navigation
      'nav_dashboard': 'ڈیش بورڈ',
      'nav_products': 'مصنوعات',
      'nav_business': 'کاروبار',
      'nav_more': 'مزید',

      // Rider Navigation
      'nav_radar': 'راڈار',
      'nav_deliveries': 'ڈیلیوریز',
      'nav_earnings': 'کمائی',

      // Customer Home & Actions
      'home_popular_picks': 'مقبول انتخاب',
      'home_popular_stores': 'بٹ خیلہ کی مشہور دکانیں',
      'home_see_all': 'سب دیکھیں ←',
      'home_track_live_rider': 'رائیڈر اور روٹ لائیو ٹریک کریں',
      'home_detect_gps': 'میرا اصل جی پی ایس مقام معلوم کریں',

      // Cart & Checkout
      'cart_empty_title': 'آپ کی ٹوکری خالی ہے',
      'cart_empty_subtitle':
          'آئٹمز شامل کرنے کے لیے بٹ خیلہ کے ریسٹورنٹس، کریانہ اسٹورز اور فارمیسی دیکھیں۔',
      'cart_explore_btn': 'بٹ خیلہ مارکیٹ پلیس دیکھیں',
      'cart_title': 'آپ کی ٹوکری ({count})',
      'cart_shop': 'دکان: {shop}',
      'cart_clear': 'خالی کریں',
      'cart_subtotal': 'ذیلی کل',
      'cart_delivery_fee': 'ڈیلیوری فیس',
      'cart_free': 'مفت',
      'cart_platform_fee': 'پلیٹ فارم فیس',
      'cart_total_payable': 'کل واجب الادا رقم',
      'cart_proceed_checkout': 'چیک آؤٹ پر جائیں',
      'checkout_title': 'چیک آؤٹ',
      'checkout_subtitle': 'اپنا پتہ اور ادائیگی کی تصدیق کریں',
      'checkout_payment_method': 'ادائیگی کا طریقہ',
      'checkout_jazzcash': 'جاز کیش موبائل اکاؤنٹ',
      'checkout_easypaisa': 'ایزی پیسہ موبائل اکاؤنٹ',
      'checkout_upload_subtitle': 'رقم منتقل کریں اور اسکرین شاٹ اپ لوڈ کریں',

      // Vendor Dashboard & More
      'vendor_orders_queue': 'آرڈرز کی قطار',
      'vendor_add_product': 'مصنوعات شامل کریں',
      'vendor_store_profile': 'اسٹور پروفائل',
      'vendor_riders_hub': 'رائیڈرز حب',

      // Rider Screens
      'rider_deliveries_hub': 'ڈیلیوریز حب',
      'rider_my_earnings': 'میری کمائی',
      'rider_open_route': 'راستہ کھولیں',

      // Language Switcher
      'lang_title': 'زبان / Language',
      'lang_preference': 'زبان کی ترجیح',
      'lang_choose': 'ایپ کی زبان منتخب کریں',
      'lang_english': 'English',
      'lang_urdu': 'اردو (Urdu)',
      'lang_current_en': 'انگریزی (اردو دستیاب ہے)',
      'lang_current_ur': 'اردو (دائیں سے بائیں RTL فعال)',
      'lang_saved_en': 'App language switched to English.',
      'lang_saved_ur': 'ایپ کی زبان اردو میں تبدیل کر دی گئی ہے۔',
    },
  };

  /// Check if the current locale is RTL (Right-to-Left)
  static bool isRtl(Locale locale) {
    return locale.languageCode == 'ur' || locale.languageCode == 'ar';
  }

  /// Text direction for given locale
  static TextDirection textDirectionFor(Locale locale) {
    return isRtl(locale) ? TextDirection.rtl : TextDirection.ltr;
  }

  /// Translate [key] for [locale] (defaults to [LocaleController.instance.locale])
  static String tr(
    String key, {
    Locale? locale,
    Map<String, String>? params,
  }) {
    final activeLocale = locale ?? LocaleController.instance.locale;
    final lang = translations.containsKey(activeLocale.languageCode)
        ? activeLocale.languageCode
        : 'en';
    String value = translations[lang]?[key] ?? translations['en']?[key] ?? key;
    if (params != null && params.isNotEmpty) {
      params.forEach((pKey, pVal) {
        value = value.replaceAll('{$pKey}', pVal);
      });
    }
    return value;
  }
}

/// Reactive Bilingual Locale Controller (`en_US` <-> `ur_PK`) with SharedPreferences persistence
class LocaleController extends ChangeNotifier {
  LocaleController._();

  static final LocaleController instance = LocaleController._();
  static const String prefsKey = 'btk_app_locale_v1';

  Locale _locale = AppLocalizationFoundation.defaultLocale;

  Locale get locale => _locale;
  bool get isUrdu => _locale.languageCode == 'ur';
  bool get isRtl => AppLocalizationFoundation.isRtl(_locale);
  TextDirection get textDirection => AppLocalizationFoundation.textDirectionFor(_locale);
  String get currentLanguageLabel => isUrdu
      ? AppLocalizationFoundation.tr('lang_urdu', locale: _locale)
      : AppLocalizationFoundation.tr('lang_english', locale: _locale);

  String tr(String key, [Map<String, String>? params]) {
    return AppLocalizationFoundation.tr(key, locale: _locale, params: params);
  }

  bool get _canPersist {
    final client = HostingerApiClient.instance;
    return !client.isTestEnvironment || client.allowPersistenceInTests;
  }

  Locale _normalizeLocale(Locale locale) {
    return locale.languageCode == 'ur'
        ? const Locale('ur', 'PK')
        : const Locale('en', 'US');
  }

  /// Restore persisted locale preference from SharedPreferences (defaults to English)
  Future<void> restoreLocale() async {
    if (!_canPersist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefsKey);
      if (saved == null || saved.isEmpty) return;
      final restored = saved.startsWith('ur')
          ? const Locale('ur', 'PK')
          : const Locale('en', 'US');
      if (restored != _locale) {
        _locale = restored;
        notifyListeners();
      }
    } catch (_) {
      // Keep default English locale on storage read errors
    }
  }

  /// Set active app locale and persist to SharedPreferences
  Future<void> setLocale(Locale locale, {bool persist = true}) async {
    final normalized = _normalizeLocale(locale);
    if (_locale != normalized) {
      _locale = normalized;
      notifyListeners();
    }
    if (persist && _canPersist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          prefsKey,
          '${normalized.languageCode}_${normalized.countryCode ?? (normalized.languageCode == 'ur' ? 'PK' : 'US')}',
        );
      } catch (_) {}
    }
  }

  Future<void> setLanguageCode(String code, {bool persist = true}) {
    return setLocale(
      code == 'ur' ? const Locale('ur', 'PK') : const Locale('en', 'US'),
      persist: persist,
    );
  }

  Future<void> toggleLocale({bool persist = true}) {
    return setLocale(
      isUrdu ? const Locale('en', 'US') : const Locale('ur', 'PK'),
      persist: persist,
    );
  }

  void resetForTesting() {
    _locale = AppLocalizationFoundation.defaultLocale;
    notifyListeners();
  }
}
