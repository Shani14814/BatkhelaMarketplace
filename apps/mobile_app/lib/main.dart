import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'src/screens/auth/auth_gate.dart';
import 'src/services/live_sync_controller.dart';

bool _isProductionSupabaseConfigured(String url, String key) {
  final cleanUrl = url.trim().toLowerCase();
  final cleanKey = key.trim().toLowerCase();

  if (cleanUrl.isEmpty || cleanKey.isEmpty) return false;
  if (cleanUrl.contains('placeholder') ||
      cleanUrl.contains('your-project') ||
      cleanUrl.contains('example.com')) {
    return false;
  }
  if (cleanKey.contains('placeholder') ||
      cleanKey.contains('your-anon-key') ||
      cleanKey.length < 20) {
    return false;
  }

  final uri = Uri.tryParse(cleanUrl);
  return uri != null && uri.hasScheme && (uri.scheme == 'https' || uri.scheme == 'http') && uri.hasAuthority;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  final isSupabaseConfigured = _isProductionSupabaseConfigured(supabaseUrl, supabaseAnonKey);

  if (isSupabaseConfigured) {
    try {
      await SupabaseService.initialize(
        supabaseUrl: supabaseUrl.trim(),
        publishableKey: supabaseAnonKey.trim(),
      );
      AuthService.instance.initialize(
        repository: SupabaseAuthRepository(),
        isDemoMode: false,
      );
      MarketplaceDataService.instance.initialize(
        isDemoMode: false,
        customNotificationRepo: DemoNotificationRepository(seedDemoData: false),
      );
    } catch (e) {
      debugPrint('Supabase initialization failed. Defaulting to Demo Mode for safety.');
      AuthService.instance.initialize(
        repository: DemoAuthRepository(),
        isDemoMode: true,
      );
      MarketplaceDataService.instance.initialize(
        isDemoMode: true,
        customNotificationRepo: DemoNotificationRepository(seedDemoData: false),
      );
    }
  } else {
    AuthService.instance.initialize(
      repository: DemoAuthRepository(),
      isDemoMode: true,
    );
    MarketplaceDataService.instance.initialize(
      isDemoMode: true,
      customNotificationRepo: DemoNotificationRepository(seedDemoData: false),
    );
  }

  // Restore persisted session immediately from local storage (instant auto-login)
  await AuthService.instance.restoreSession(verifyWithServer: false);
  await LocaleController.instance.restoreLocale();
  LiveSyncController.instance.startLiveSync();

  runApp(const BatkhelaMarketplaceMobileApp());

  // Refresh sliding 90-day JWT & live status in background without blocking cold start
  if (AuthService.instance.isAuthenticated && !HostingerApiClient.instance.isTestEnvironment) {
    unawaited(AuthService.instance.refreshProfileFromServer());
  }
}

class BatkhelaMarketplaceMobileApp extends StatelessWidget {
  const BatkhelaMarketplaceMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: LocaleController.instance,
      builder: (context, _) {
        final l10n = LocaleController.instance;
        return MaterialApp(
          title: 'Parsalpanda',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          locale: l10n.locale,
          supportedLocales: AppLocalizationFoundation.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            return Directionality(
              textDirection: l10n.textDirection,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const AuthGate(),
        );
      },
    );
  }
}
