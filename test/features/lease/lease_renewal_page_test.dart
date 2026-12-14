import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/features/config/domain/entities/app_config.dart';
import 'package:test/features/config/domain/entities/condo_config.dart';
import 'package:test/features/config/domain/repositories/config_repository.dart';
import 'package:test/features/config/domain/usecases/config_usecases.dart';
import 'package:test/features/config/presentation/controllers/condo_config_controller.dart';
import 'package:test/features/lease/domain/entities/lease.dart';
import 'package:test/features/lease/domain/repositories/lease_repository.dart';
import 'package:test/features/lease/domain/usecases/lease_usecases.dart';
import 'package:test/features/lease/presentation/controllers/lease_controller.dart';
import 'package:test/features/lease/presentation/pages/lease_renewal_page.dart';

Lease _lease() {
  return Lease(
    id: '1',
    reference: 'LSE-1',
    unitId: '10',
    unitLabel: 'Tower A · 1205',
    status: LeaseStatus.active,
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 12, 31),
    currency: 'USD',
    monthlyRent: 1200,
    securityDeposit: 600,
    rentDueDay: 1,
    owner: const LeaseParty(
      id: '7',
      name: 'Owner',
      role: LeasePartyRole.owner,
      phone: '',
      email: '',
      idNumber: '',
    ),
    tenant: null,
    lastRentPaymentDate: '',
    documentNames: const <String>[],
    terms: const <String>[],
  );
}

class _FakeLeaseRepository implements LeaseRepository {
  @override
  Future<LeaseRenewal> createRenewal(LeaseRenewal renewal) async => renewal;

  @override
  Future<List<Lease>> getLeases() async => const <Lease>[];

  @override
  Future<List<Lease>?> getCachedLeases() async => null;

  @override
  Future<Lease?> getLease(String id) async => null;

  @override
  Future<List<LeaseRenewal>> getRenewals() async => const <LeaseRenewal>[];

  @override
  Future<List<LeaseRenewal>?> getCachedRenewals() async => null;

  @override
  Future<LeaseRenewal> withdrawRenewal(LeaseRenewal renewal) async => renewal;
}

class _FakeConfigRepository implements ConfigRepository {
  @override
  Future<AppConfig> fetchAppConfig() => throw UnimplementedError();

  @override
  Future<AppConfig?> readCachedAppConfig() async => null;

  @override
  Future<void> cacheAppConfig(AppConfig config) async {}

  @override
  Future<CondoConfig> fetchCondoConfig() async => const CondoConfig();

  @override
  Future<CondoConfig?> readCachedCondoConfig(String accountKey) async => null;

  @override
  Future<void> cacheCondoConfig(String accountKey, CondoConfig config) async {}

  @override
  Future<void> clearCondoConfig(String accountKey) async {}
}

Future<void> _pumpRenewalPage(
  WidgetTester tester, {
  LeaseConfig? leaseConfig,
  bool hasConfig = true,
  bool isLoading = false,
  String? configError,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final configController = CondoConfigController(
    ConfigUseCases(_FakeConfigRepository()),
  );
  if (hasConfig) {
    configController.config.value = CondoConfig(
      lease: leaseConfig ?? const LeaseConfig(),
    );
  }
  configController.isLoading.value = isLoading;
  configController.errorMessage.value = configError;
  Get.put<CondoConfigController>(configController);

  final leaseController = LeaseController(
    LeaseUseCases(_FakeLeaseRepository()),
  );
  Get.put<LeaseController>(leaseController);
  leaseController.selectedLease.value = _lease();

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 2400),
      builder: (context, _) => GetMaterialApp(home: const LeaseRenewalPage()),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // The loading notice has an indeterminate spinner, which never settles.
    await tester.pump();
  }
}

FilledButton _submitButton(WidgetTester tester) {
  return tester.widget<FilledButton>(find.byKey(const Key('submit-renewal')));
}

void main() {
  testWidgets('quick lengths are generated from the configured range', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
    );

    expect(find.text('Quick lengths'), findsOneWidget);
    expect(find.text('+6 months'), findsOneWidget);
    expect(find.text('+12 months'), findsOneWidget);
    expect(find.text('+4 months'), findsNothing);
    expect(find.text('Renewal terms from 6 to 12 months.'), findsOneWidget);
    expect(_submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('selecting a quick length updates the renewal duration', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
    );

    // The form seeds on 12 months.
    expect(find.text('Dec 31, 2027'), findsOneWidget);

    await tester.tap(find.text('+6 months'));
    await tester.pumpAndSettle();

    expect(find.text('Jun 30, 2027'), findsOneWidget);
    expect(find.textContaining('6 months'), findsWidgets);

    await tester.tap(find.text('+12 months'));
    await tester.pumpAndSettle();

    expect(find.text('Dec 31, 2027'), findsOneWidget);
    expect(find.textContaining('1 year'), findsWidgets);
  });

  testWidgets('the manual end picker is bounded by the configured range', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
    );

    await tester.tap(find.byKey(const Key('renewal-end-date')));
    await tester.pumpAndSettle();

    final picker = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    // The renewal starts on Jan 1, 2027.
    expect(picker.firstDate, DateTime(2027, 6, 30));
    expect(picker.lastDate, DateTime(2028, 1, 30));
  });

  testWidgets('min equals max shows one option', (tester) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 9, maxLeaseMonths: 9),
    );

    expect(find.text('+9 months'), findsOneWidget);
    expect(find.byKey(const Key('renewal-length-1')), findsNothing);
    expect(find.text('Renewal term is fixed at 9 months.'), findsOneWidget);
  });

  testWidgets('no configured values hides the quick section', (tester) async {
    await _pumpRenewalPage(tester, leaseConfig: const LeaseConfig());

    expect(find.text('Quick lengths'), findsNothing);
    expect(find.textContaining('Loading lease term limits'), findsNothing);
    expect(_submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('an inverted range shows a warning and blocks submission', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 12, maxLeaseMonths: 6),
    );

    expect(find.textContaining('misconfigured'), findsOneWidget);
    expect(find.text('Quick lengths'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(_submitButton(tester).onPressed, isNull);
  });

  testWidgets('loading limits are shown and block submission', (tester) async {
    await _pumpRenewalPage(
      tester,
      hasConfig: false,
      isLoading: true,
      settle: false,
    );

    expect(find.text('Loading lease term limits…'), findsOneWidget);
    expect(_submitButton(tester).onPressed, isNull);
  });

  testWidgets('a config failure with no cache offers a retry', (tester) async {
    await _pumpRenewalPage(
      tester,
      hasConfig: false,
      configError: 'Unable to load condo configuration.',
    );

    expect(find.text('Lease term limits are unavailable.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(_submitButton(tester).onPressed, isNull);
  });

  testWidgets('cached limits stay usable while the config refreshes', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      leaseConfig: const LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
      isLoading: true,
    );

    expect(find.text('+6 months'), findsOneWidget);
    expect(find.text('+12 months'), findsOneWidget);
    expect(find.textContaining('Loading lease term limits'), findsNothing);
    expect(_submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('limits arriving later clamp the seeded selection', (
    tester,
  ) async {
    await _pumpRenewalPage(
      tester,
      hasConfig: false,
      isLoading: true,
      settle: false,
    );

    // Seeded on 12 months while the limits are unknown.
    expect(find.text('Dec 31, 2027'), findsOneWidget);

    Get.find<CondoConfigController>().config.value = const CondoConfig(
      lease: LeaseConfig(minLeaseMonths: 24, maxLeaseMonths: 36),
    );
    await tester.pumpAndSettle();

    // 24 months from Jan 1, 2027.
    expect(find.text('Dec 31, 2028'), findsOneWidget);
    expect(find.text('+24 months'), findsOneWidget);
  });
}
