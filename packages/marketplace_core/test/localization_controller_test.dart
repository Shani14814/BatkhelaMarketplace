import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    HostingerApiClient.instance.overrideIsTestEnvironment = true;
    HostingerApiClient.instance.allowPersistenceInTests = false;
    LocaleController.instance.resetForTesting();
  });

  tearDown(() {
    HostingerApiClient.instance.overrideIsTestEnvironment = null;
    HostingerApiClient.instance.allowPersistenceInTests = false;
    LocaleController.instance.resetForTesting();
  });

  group('LocaleController & AppLocalizationFoundation', () {
    test('defaults to English en_US with LTR direction', () {
      final ctrl = LocaleController.instance;
      expect(ctrl.locale, const Locale('en', 'US'));
      expect(ctrl.isUrdu, isFalse);
      expect(ctrl.isRtl, isFalse);
      expect(ctrl.textDirection, TextDirection.ltr);
      expect(ctrl.tr('nav_home'), 'Home');
      expect(ctrl.tr('cart_title', {'count': '3'}), 'Your Cart (3)');
    });

    test('toggling to Urdu switches to ur_PK with RTL and translated strings', () async {
      final ctrl = LocaleController.instance;
      var notifyCount = 0;
      void listener() => notifyCount++;
      ctrl.addListener(listener);
      addTearDown(() => ctrl.removeListener(listener));

      await ctrl.toggleLocale(persist: false);
      expect(ctrl.locale, const Locale('ur', 'PK'));
      expect(ctrl.isUrdu, isTrue);
      expect(ctrl.isRtl, isTrue);
      expect(ctrl.textDirection, TextDirection.rtl);
      expect(ctrl.tr('nav_home'), 'ہوم');
      expect(ctrl.tr('cart_title', {'count': '2'}), 'آپ کی ٹوکری (2)');
      expect(notifyCount, 1);

      await ctrl.toggleLocale(persist: false);
      expect(ctrl.locale, const Locale('en', 'US'));
      expect(ctrl.textDirection, TextDirection.ltr);
      expect(notifyCount, 2);
    });

    test('persists and restores locale via SharedPreferences when persistence is enabled', () async {
      SharedPreferences.setMockInitialValues({});
      HostingerApiClient.instance.allowPersistenceInTests = true;

      final ctrl = LocaleController.instance;
      await ctrl.setLocale(const Locale('ur', 'PK'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocaleController.prefsKey), 'ur_PK');

      ctrl.resetForTesting();
      expect(ctrl.locale, const Locale('en', 'US'));

      await ctrl.restoreLocale();
      expect(ctrl.locale, const Locale('ur', 'PK'));
      expect(ctrl.isRtl, isTrue);
    });
  });

  group('Dual-Channel OTP (WhatsApp Click-to-Verify & Email OTP)', () {
    test('sendPhoneOtp supports whatsapp channel with click-to-verify URL in demo mode', () async {
      AuthService.instance.initialize(
        repository: DemoAuthRepository(),
        isDemoMode: true,
      );

      final ok = await AuthService.instance.sendPhoneOtp(
        '+923451234567',
        channel: 'whatsapp',
      );
      expect(ok, isTrue);
      final otpData = AuthService.instance.lastOtpDataNotifier.value;
      expect(otpData?['channel'], 'whatsapp');
      expect(otpData?['whatsapp_verify_url'], startsWith('https://wa.me/'));
      expect(otpData?['dev_otp_code'] ?? otpData?['otp_code'], '123456');
    });

    test('sendPhoneOtp supports email channel and captures email metadata in demo mode', () async {
      AuthService.instance.initialize(
        repository: DemoAuthRepository(),
        isDemoMode: true,
      );

      final ok = await AuthService.instance.sendPhoneOtp(
        '+923451234567',
        channel: 'email',
        email: 'user@batkhela.pk',
      );
      expect(ok, isTrue);
      final otpData = AuthService.instance.lastOtpDataNotifier.value;
      expect(otpData?['channel'], 'email');
      expect(otpData?['email'], 'user@batkhela.pk');
    });
  });
}
