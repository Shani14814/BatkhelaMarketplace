import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:marketplace_core/marketplace_core.dart';
import 'package:admin_web/src/data/admin_demo_data.dart';
import 'package:admin_web/src/screens/admin_dashboard_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildTestableWidget(Widget child) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: child,
    );
  }

  group('Super Admin Web Governance Control Center Tests', () {
    testWidgets('Starts with ZERO hardcoded fake vendors, riders, or promotions and shows v2.6 badge', (tester) async {
      AdminDemoController.instance.resetToEmpty();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      expect(AdminDemoController.instance.vendors, isEmpty);
      expect(AdminDemoController.instance.riders, isEmpty);
      expect(AdminDemoController.instance.promotions, isEmpty);
      expect(find.text('Parsalpanda Admin • v2.6'), findsOneWidget);
      expect(find.text('Malakand Bakers & Sweets'), findsNothing);
      expect(find.text('Batkhela Central Pharmacy'), findsNothing);
      expect(find.text('Kamran Khan'), findsNothing);

      // Empty-state cards on Vendors and Riders tabs
      await tester.tap(find.text('Vendors'));
      await tester.pumpAndSettle();
      expect(find.text('No stores registered yet'), findsOneWidget);

      await tester.tap(find.text('Riders'));
      await tester.pumpAndSettle();
      expect(find.text('No riders registered yet'), findsOneWidget);
    });

    testWidgets('Overview renders governance KPIs and excludes Customers and Orders tabs', (tester) async {
      AdminDemoController.instance.seedDemoFixturesForTesting();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      // Brand Header
      expect(find.text('PARSALPANDA'), findsOneWidget);
      expect(find.text('Super Admin Control'), findsOneWidget);

      // Customers & Orders must NOT appear anywhere in Super Admin
      expect(find.text('Customers'), findsNothing);
      expect(find.text('Orders'), findsNothing);
      expect(find.text('Customer Directory'), findsNothing);
      expect(find.text('Platform Orders Center'), findsNothing);
      expect(find.text('Realtime Orders Stream'), findsNothing);

      // Governance KPI Cards & Quick Action Cards on Overview
      expect(find.text('Active Vendors'), findsOneWidget);
      expect(find.text('Pending Vendor Approvals'), findsWidgets);
      expect(find.text('Active Riders'), findsOneWidget);
      expect(find.text('Pending Rider Approvals'), findsOneWidget);
      expect(find.text('Active Categories'), findsOneWidget);
      expect(find.text('Active Promotions'), findsOneWidget);
      expect(find.text('Pending Rider Verifications'), findsOneWidget);
    });

    testWidgets('Sidebar navigation switches across all 8 governance domains', (tester) async {
      AdminDemoController.instance.seedDemoFixturesForTesting();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      // 1. Vendors Tab
      await tester.tap(find.text('Vendors'));
      await tester.pumpAndSettle();
      expect(find.text('Vendor Store Directory & Governance'), findsOneWidget);
      expect(find.text('Approved Marketplace Stores'), findsOneWidget);

      // 2. Riders Tab
      await tester.tap(find.text('Riders'));
      await tester.pumpAndSettle();
      expect(find.text('Rider Fleet Verification & Onboarding'), findsOneWidget);
      expect(find.text('Active Delivery Fleet Roster'), findsOneWidget);

      // 3. Categories Tab
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      expect(find.text('Marketplace Category Catalog'), findsOneWidget);
      expect(find.text('Restaurants & BBQ'), findsOneWidget);

      // 4. Homepage Tab
      await tester.tap(find.text('Homepage'));
      await tester.pumpAndSettle();
      expect(find.text('Dynamic Customer Homepage Section Manager'), findsOneWidget);
      expect(find.text('Top Promotional Hero Banners'), findsOneWidget);

      // 5. Promotions Tab
      await tester.tap(find.text('Promotions'));
      await tester.pumpAndSettle();
      expect(find.text('Banner Campaigns & Store Boosts'), findsOneWidget);
      expect(find.text('Test Launch Campaign'), findsOneWidget);

      // 6. Cities / Zones Tab
      await tester.tap(find.text('Cities / Zones'));
      await tester.pumpAndSettle();
      expect(find.text('Regional Expansion Matrix'), findsOneWidget);
      expect(find.text('Batkhela (Central & Bypass)'), findsOneWidget);

      // 7. Settings Tab
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Platform Governance & Regional Expansion'), findsOneWidget);
      expect(find.text('Marketplace Core Configuration'), findsOneWidget);

      // 8. Back to Overview Tab
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Platform Governance Overview'), findsOneWidget);
      expect(find.text('Active Vendors'), findsOneWidget);
    });

    testWidgets('Vendor approval, suspension, reactivation, and commission update work', (tester) async {
      AdminDemoController.instance.seedDemoFixturesForTesting();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Vendors'));
      await tester.pumpAndSettle();

      // Approve first pending store if present
      final approveBtn = find.widgetWithText(ElevatedButton, 'Approve Store');
      if (approveBtn.evaluate().isNotEmpty) {
        await tester.tap(approveBtn.first);
        await tester.pumpAndSettle();
      }

      // Suspend first approved store then reactivate it
      final suspendBtn = find.text('Suspend Store');
      expect(suspendBtn, findsWidgets);
      await tester.ensureVisible(suspendBtn.first);
      await tester.pumpAndSettle();
      await tester.tap(suspendBtn.first);
      await tester.pumpAndSettle();
      expect(find.text('Reactivate Store'), findsOneWidget);

      final reactivateBtn = find.text('Reactivate Store').first;
      await tester.ensureVisible(reactivateBtn);
      await tester.pumpAndSettle();
      await tester.tap(reactivateBtn);
      await tester.pumpAndSettle();

      // Open Commission editor dialog and save updated percentage
      final commissionBtn = find.text('Commission').first;
      await tester.ensureVisible(commissionBtn);
      await tester.pumpAndSettle();
      await tester.tap(commissionBtn);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '12.5');
      await tester.tap(find.text('Update Commission'));
      await tester.pumpAndSettle();
      expect(find.text('12.5% Commission'), findsWidgets);

      // Verify Delete button opens confirmation dialog and removes vendor
      final beforeCount = AdminDemoController.instance.vendors.length;
      final deleteBtn = find.text('Delete').first;
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(find.text('Delete Vendor Store?'), findsOneWidget);
      await tester.tap(find.text('Delete Permanently'));
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.vendors.length, beforeCount - 1);
    });

    testWidgets('Rider application approval workflow updates status', (tester) async {
      AdminDemoController.instance.seedDemoFixturesForTesting();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riders'));
      await tester.pumpAndSettle();

      final approveBtn = find.widgetWithText(ElevatedButton, 'Approve Rider');
      if (approveBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(approveBtn.first);
        await tester.pumpAndSettle();
        await tester.tap(approveBtn.first);
        await tester.pumpAndSettle();
        expect(find.text('Approve Rider & Choose Vendor'), findsOneWidget);
        await tester.tap(find.text('Approve & Assign'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Active Partner'), findsWidgets);

      // Verify Rider Delete button opens confirmation dialog and removes rider
      final beforeRiders = AdminDemoController.instance.riders.length;
      final deleteRiderBtn = find.text('Delete').first;
      await tester.ensureVisible(deleteRiderBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteRiderBtn);
      await tester.pumpAndSettle();
      expect(find.text('Delete Rider Account?'), findsOneWidget);
      await tester.tap(find.text('Delete Permanently'));
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.riders.length, beforeRiders - 1);
    });

    testWidgets('Category management supports toggling and Add Category dialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();

      final switchFinder = find.byType(Switch).first;
      final initialVal = AdminDemoController.instance.categories.first.isEnabled;
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.categories.first.isEnabled, !initialVal);

      await tester.tap(find.text('Add Category'));
      await tester.pumpAndSettle();

      expect(find.text('Add Marketplace Category'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Handicrafts & Gems');
      await tester.tap(find.text('Create Category'));
      await tester.pumpAndSettle();

      expect(AdminDemoController.instance.categories.any((c) => c.name == 'Handicrafts & Gems'), isTrue);
    });

    testWidgets('Homepage sections and Promotions toggle visibility in state', (tester) async {
      AdminDemoController.instance.seedDemoFixturesForTesting();
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Homepage'));
      await tester.pumpAndSettle();
      final homeSwitch = find.byType(Switch).first;
      final initialHomeVis = AdminDemoController.instance.homepageSections.first.isVisible;
      await tester.tap(homeSwitch);
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.homepageSections.first.isVisible, !initialHomeVis);

      await tester.tap(find.text('Promotions'));
      await tester.pumpAndSettle();
      final promSwitch = find.byType(Switch).first;
      final initialPromActive = AdminDemoController.instance.promotions.first.isActive;
      await tester.tap(promSwitch);
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.promotions.first.isActive, !initialPromActive);
    });

    testWidgets('Cities / Zones tab toggles expansion zones and adds new city', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cities / Zones'));
      await tester.pumpAndSettle();

      expect(find.text('Batkhela (Central & Bypass)'), findsOneWidget);
      expect(find.text('Timergara'), findsOneWidget);

      final citySwitch = find.byType(Switch).at(1);
      await tester.tap(citySwitch);
      await tester.pumpAndSettle();
      expect(AdminDemoController.instance.regionalCities[1].isActive, isTrue);

      await tester.tap(find.text('Add City / Zone'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Chakdara');
      await tester.tap(find.text('Add Zone'));
      await tester.pumpAndSettle();
      expect(find.text('Chakdara'), findsOneWidget);
    });

    testWidgets('Settings tab saves fees and wallet accounts without inline Cities duplication', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Base Delivery Fee (PKR)'), findsOneWidget);
      expect(find.text('JazzCash Account Number'), findsOneWidget);
      expect(find.text('EasyPaisa Account Number'), findsOneWidget);
      expect(find.text('Save Platform Settings'), findsOneWidget);
      expect(find.text('Manage Cities / Zones'), findsOneWidget);

      await tester.tap(find.text('Save Platform Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Platform settings & wallet accounts saved!'), findsOneWidget);
    });

    testWidgets('Governance notification bell opens partner alerts modal cleanly', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestableWidget(const AdminDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Platform Governance Alerts'), findsOneWidget);
      expect(find.text('Pending vendor/rider onboarding & system notices'), findsOneWidget);
    });
  });
}
