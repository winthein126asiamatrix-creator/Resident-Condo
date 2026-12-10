import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/cache/api_cache_store.dart';
import 'package:test/core/cache/app_cache_database.dart';
import 'package:test/core/utils/app_dates.dart';
import 'package:test/features/lease/data/datasources/lease_local_data_source.dart';
import 'package:test/features/lease/data/models/lease_model.dart';
import 'package:test/features/lease/domain/entities/lease.dart';
import 'package:test/features/lease/domain/repositories/lease_repository.dart';
import 'package:test/features/lease/domain/usecases/lease_usecases.dart';
import 'package:test/features/lease/presentation/controllers/lease_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Lease API status mapping', () {
    const supported = <String, LeaseStatus>{
      'active': LeaseStatus.active,
      'approved': LeaseStatus.approved,
      'expiring_soon': LeaseStatus.expiringSoon,
      'expiring': LeaseStatus.expiringSoon,
      'expired': LeaseStatus.expired,
      'renewed': LeaseStatus.renewed,
      'terminated': LeaseStatus.terminated,
      'termination': LeaseStatus.terminated,
    };

    for (final entry in supported.entries) {
      test('maps "${entry.key}" to ${entry.value.name}', () {
        expect(_leaseFromJson(status: entry.key).status, entry.value);
      });
    }

    test('unknown status is not presented as active', () {
      final lease = _leaseFromJson(status: 'pending_review');

      expect(lease.status, LeaseStatus.unknown);
      expect(lease.status, isNot(LeaseStatus.active));
      expect(LeaseModel.fromEntity(lease).toJson()['status'], 'unknown');
    });
  });

  group('Lease display uses the API lease', () {
    final today = AppDates.dateOnly(DateTime.now());

    test(
      'expired lease stays expired when an approved renewal is effective',
      () {
        final original = _lease(
          status: LeaseStatus.expired,
          start: today.subtract(const Duration(days: 400)),
          end: today.subtract(const Duration(days: 10)),
        );
        final controller = _controller(
          leases: <Lease>[original],
          renewals: <LeaseRenewal>[
            _renewal(
              leaseId: original.id,
              start: today.subtract(const Duration(days: 5)),
            ),
          ],
        );

        final shown = controller.activeLease!;

        expect(shown.status, LeaseStatus.expired);
        expect(shown.status, isNot(LeaseStatus.active));
      },
    );

    test('active lease stays active', () {
      final original = _lease(
        status: LeaseStatus.active,
        start: today.subtract(const Duration(days: 30)),
        end: today.add(const Duration(days: 100)),
      );
      final controller = _controller(
        leases: <Lease>[original],
        renewals: <LeaseRenewal>[
          _renewal(
            leaseId: original.id,
            start: today.subtract(const Duration(days: 5)),
          ),
        ],
      );

      expect(controller.activeLease!.status, LeaseStatus.active);
    });

    test('expiringSoon lease stays expiringSoon', () {
      final original = _lease(
        status: LeaseStatus.expiringSoon,
        start: today.subtract(const Duration(days: 300)),
        end: today.add(const Duration(days: 30)),
      );
      final controller = _controller(
        leases: <Lease>[original],
        renewals: <LeaseRenewal>[
          _renewal(
            leaseId: original.id,
            start: today.subtract(const Duration(days: 5)),
          ),
        ],
      );

      expect(controller.activeLease!.status, LeaseStatus.expiringSoon);
    });

    test('approved renewal with a future start stays in the upcoming card', () {
      final original = _lease(
        status: LeaseStatus.active,
        start: today.subtract(const Duration(days: 30)),
        end: today.add(const Duration(days: 100)),
      );
      final approved = _renewal(
        leaseId: original.id,
        start: today.add(const Duration(days: 10)),
      );
      final controller = _controller(
        leases: <Lease>[original],
        renewals: <LeaseRenewal>[approved],
      );

      expect(controller.upcomingApprovedRenewalFor(original), same(approved));
    });

    test('effective approved renewal does not replace dates or rent', () {
      final original = _lease(
        status: LeaseStatus.active,
        start: today.subtract(const Duration(days: 30)),
        end: today.add(const Duration(days: 100)),
        rent: 1200,
      );
      final controller = _controller(
        leases: <Lease>[original],
        renewals: <LeaseRenewal>[
          _renewal(
            leaseId: original.id,
            start: today.subtract(const Duration(days: 5)),
            rent: 9999,
          ),
        ],
      );

      final shown = controller.activeLease!;

      expect(shown.startDate, original.startDate);
      expect(shown.endDate, original.endDate);
      expect(shown.monthlyRent, original.monthlyRent);
    });
  });

  group('Lease cache parity', () {
    test('save/read preserves lease status', () async {
      final db = await _openTempCache();
      final dataSource = LeaseLocalDataSource(
        cache: ApiCacheStore(db),
        accountKey: () => 'resident:1',
      );
      final leases = <Lease>[
        _lease(id: '1', status: LeaseStatus.active),
        _lease(id: '2', status: LeaseStatus.approved),
        _lease(id: '3', status: LeaseStatus.expired),
        _lease(id: '4', status: LeaseStatus.unknown),
      ];

      await dataSource.saveLeases(leases);
      final restored = await dataSource.readLeases();

      expect(restored, isNotNull);
      expect(
        restored!.map((lease) => lease.status).toList(),
        leases.map((lease) => lease.status).toList(),
      );
    });
  });
}

LeaseController _controller({
  List<Lease> leases = const <Lease>[],
  List<LeaseRenewal> renewals = const <LeaseRenewal>[],
}) {
  final controller = LeaseController(LeaseUseCases(_FakeLeaseRepository()));
  controller.leases.addAll(leases);
  controller.renewals.addAll(renewals);
  return controller;
}

Lease _lease({
  String id = '1',
  LeaseStatus status = LeaseStatus.active,
  DateTime? start,
  DateTime? end,
  double rent = 1200,
}) {
  return Lease(
    id: id,
    reference: 'LSE-$id',
    unitId: '10',
    unitLabel: 'Tower A · 1205',
    status: status,
    startDate: start ?? DateTime(2020, 1, 1),
    endDate: end ?? DateTime(2099, 12, 31),
    currency: 'USD',
    monthlyRent: rent,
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

LeaseRenewal _renewal({
  String id = 'renewal-1',
  required String leaseId,
  required DateTime start,
  DateTime? end,
  double rent = 1500,
}) {
  return LeaseRenewal(
    id: id,
    leaseId: leaseId,
    requestedOn: 'Jan 1, 2026',
    proposedStart: AppDates.format(start),
    proposedEnd: AppDates.format(end ?? start.add(const Duration(days: 365))),
    proposedRent: rent,
    status: RenewalStatus.approved,
    requestedBy: 'Tenant',
  );
}

LeaseModel _leaseFromJson({required String status}) {
  return LeaseModel.fromJson(<String, dynamic>{
    'id': 1,
    'reference': 'LSE-1',
    'status': status,
    'unit': <String, dynamic>{'id': 10, 'label': 'Tower A · 1205'},
    'start_date': '2026-01-01',
    'end_date': '2026-12-31',
    'monthly_rent': 1200,
    'security_deposit': 600,
    'rent_due_day': 1,
    'owner': <String, dynamic>{'id': 7, 'name': 'Owner'},
  });
}

Future<AppCacheDatabase> _openTempCache() async {
  final dir = await Directory.systemTemp.createTemp('resident_condo_lease_');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory') return dir.path;
    return null;
  });
  addTearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  final db = AppCacheDatabase();
  addTearDown(db.close);
  return db;
}

class _FakeLeaseRepository implements LeaseRepository {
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
  Future<LeaseRenewal> createRenewal(LeaseRenewal renewal) async => renewal;

  @override
  Future<LeaseRenewal> withdrawRenewal(LeaseRenewal renewal) async => renewal;
}
