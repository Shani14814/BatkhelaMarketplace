import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:mobile_app/main.dart';
import 'package:mobile_app/src/data/customer_demo_data.dart';
import 'package:mobile_app/src/data/rider_demo_data.dart';
import 'package:mobile_app/src/data/vendor_demo_data.dart';
import 'package:mobile_app/src/screens/role_selector_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    AuthService.instance.initialize(
      repository: DemoAuthRepository(),
      isDemoMode: true,
    );
  });

  test('Live runtime controllers initialize with ZERO hardcoded fake stores, orders, products, or riders', () {
    expect(CustomerDemoData.stores, isEmpty);
    expect(CustomerDemoData.demoOrders, isEmpty);
    expect(VendorDemoController.instance.orders, isEmpty);
    expect(VendorDemoController.instance.products, isEmpty);
    expect(VendorDemoController.instance.riderApplications, isEmpty);
    expect(RiderDemoController.instance.assignments, isEmpty);
  });

  testWidgets('App launch renders AuthGate with Sign In / Create Account tabs and demo mode switch', (WidgetTester tester) async {
    await AuthService.instance.signOut();
    await tester.pumpWidget(const BatkhelaMarketplaceMobileApp());
    await tester.pumpAndSettle();

    expect(find.text('PARSALPANDA'), findsOneWidget);
    expect(find.byKey(const Key('customer_tab_signin')), findsOneWidget);
    expect(find.byKey(const Key('customer_tab_signup')), findsOneWidget);
    final demoBtn = find.text('Switch to Demo Testing Mode (Role Selector)');
    expect(demoBtn, findsOneWidget);

    // Tap switch to demo mode
    await tester.ensureVisible(demoBtn);
    await tester.pumpAndSettle();
    await tester.tap(demoBtn);
    await tester.pumpAndSettle();

    expect(find.byType(RoleSelectorScreen), findsOneWidget);
    expect(find.text('Customer Experience'), findsOneWidget);
    expect(find.text('Vendor Store Portal'), findsOneWidget);
    expect(find.text('Rider Delivery App'), findsOneWidget);
  });
}
