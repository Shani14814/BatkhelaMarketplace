import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:mobile_app/src/screens/customer/cart_sheet.dart';
import 'package:mobile_app/src/screens/customer/checkout_screen.dart';
import 'package:mobile_app/src/screens/customer/order_confirmation_screen.dart';
import 'package:mobile_app/src/screens/customer/product_detail_sheet.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    AuthService.instance.initialize(
      repository: DemoAuthRepository(),
      isDemoMode: true,
    );
    CartController.instance.clear();
  });

  Widget buildTestApp(Widget home) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: home),
    );
  }

  group('Customer Checkout Journey End-to-End Tests', () {
    final testProduct = Product(
      id: 'prod_test_1',
      vendorId: 'vendor_1',
      name: 'Shinwari Lamb Karahi',
      category: 'Food & Dining',
      price: 1500.0,
      discountPrice: 1400.0,
      isAvailable: true,
      imageUrl: '',
      createdAt: DateTime.now(),
    );

    testWidgets('ProductDetailSheet allows customizing, updating quantity, and adding to cart', (tester) async {
      await tester.pumpWidget(buildTestApp(
        ProductDetailSheet(
          product: testProduct,
          vendorId: 'vendor_1',
          vendorName: 'Khyber Shinwari',
        ),
      ));

      expect(find.text('Shinwari Lamb Karahi'), findsOneWidget);
      expect(find.text('Khyber Shinwari'), findsOneWidget);
      expect(find.text('PKR 1400'), findsWidgets);

      // Increase quantity to 2
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('2'), findsOneWidget);
      expect(find.text('Add to Cart'), findsOneWidget);
      expect(find.text('PKR 2800'), findsOneWidget);

      // Add to cart
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();

      expect(CartController.instance.totalItemCount, 2);
      expect(CartController.instance.subtotal, 2800.0);
    });

    testWidgets('CartSheet displays bill breakdown and navigates to Checkout', (tester) async {
      CartController.instance.addItem(
        testProduct,
        vendorId: 'vendor_1',
        vendorName: 'Khyber Shinwari',
        quantity: 1,
      );

      await tester.pumpWidget(buildTestApp(
        Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () => CartSheet.show(context),
              child: const Text('Open Cart'),
            );
          },
        ),
      ));

      await tester.tap(find.text('Open Cart'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Your Cart'), findsOneWidget);
      expect(find.text('Shinwari Lamb Karahi'), findsOneWidget);
      expect(find.text('Proceed to Checkout'), findsOneWidget);
    });

    testWidgets('CheckoutScreen enforces JazzCash/EasyPaisa proof without COD and places order', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        CartController.instance.resetSettingsToDefaults();
      });

      await AuthService.instance.signInDemo(UserRole.customer);
      CartController.instance.applyPlatformSettings({
        'base_delivery_fee': 60,
        'platform_fee': 25,
        'jazzcash_title': 'Batkhela Official JC',
        'jazzcash_number': '0300-1234567',
        'easypaisa_title': 'Batkhela Official EP',
        'easypaisa_number': '0345-7654321',
      });

      CartController.instance.addItem(
        testProduct,
        vendorId: 'vendor_1',
        vendorName: 'Khyber Shinwari',
        quantity: 1,
      );

      final validPng = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: CheckoutScreen(
          testProofPicker: () async => validPng,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Checkout'), findsOneWidget);
      expect(find.text('Delivery Location'), findsOneWidget);
      expect(find.text('Payment Method'), findsOneWidget);
      // COD must be completely removed
      expect(find.textContaining('Cash on Delivery'), findsNothing);
      expect(find.textContaining('JazzCash Mobile Account'), findsOneWidget);
      expect(find.textContaining('EasyPaisa Mobile Account'), findsOneWidget);
      expect(find.text('0300-1234567'), findsOneWidget);

      // Attempting to place order without TID and proof must fail gracefully
      await tester.tap(find.textContaining('Place Order'));
      await tester.pump();
      expect(find.byType(OrderConfirmationScreen), findsNothing);
      ScaffoldMessenger.of(tester.element(find.text('Checkout'))).clearSnackBars();
      await tester.pumpAndSettle();

      // Enter Transaction ID and attach screenshot proof
      final tidFinder = find.widgetWithText(TextField, 'JazzCash Transaction ID (TID) *');
      await tester.ensureVisible(tidFinder);
      await tester.enterText(tidFinder, 'JC-99887766');

      final attachFinder = find.text('Attach Payment Screenshot *');
      await tester.ensureVisible(attachFinder);
      await tester.tap(attachFinder);
      await tester.pumpAndSettle();

      expect(find.textContaining('Screenshot Attached'), findsOneWidget);

      // Tap Place Order Button
      await tester.tap(find.textContaining('Place Order'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(OrderConfirmationScreen), findsOneWidget);
      expect(find.text('Order Confirmed!'), findsOneWidget);
      expect(CartController.instance.isEmpty, isTrue);
    });
  });
}
