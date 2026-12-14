import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/config/domain/entities/condo_config.dart';
import 'package:test/features/lease/domain/entities/lease.dart';
import 'package:test/features/lease/domain/repositories/lease_repository.dart';
import 'package:test/features/lease/domain/services/lease_renewal_terms.dart';
import 'package:test/features/lease/domain/usecases/lease_usecases.dart';
import 'package:test/features/lease/presentation/controllers/lease_controller.dart';

Lease _lease() {
  return Lease(
    id: '1',
    reference: 'LSE-1',
    unitId: '10',
    unitLabel: 'Tower A · 1205',
    status: LeaseStatus.active,
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2099, 12, 31),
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
  int createCalls = 0;
  LeaseRenewal? created;

  @override
  Future<LeaseRenewal> createRenewal(LeaseRenewal renewal) async {
    createCalls++;
    created = renewal;
    return renewal;
  }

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LeaseController renewal duration validation', () {
    late _FakeLeaseRepository repository;
    late LeaseController controller;

    setUp(() {
      repository = _FakeLeaseRepository();
      controller = LeaseController(LeaseUseCases(repository));
    });

    test('rejects a term below the configured minimum', () async {
      final renewal = await controller.requestRenewal(
        lease: _lease(),
        proposedStart: DateTime(2027, 1, 1),
        proposedEnd: DateTime(2027, 5, 31),
        proposedRent: 1000,
        terms: const LeaseRenewalTerms(
          config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
        ),
      );

      expect(renewal, isNull);
      expect(repository.createCalls, 0);
      expect(controller.errorMessage.value, contains('at least 6 months'));
    });

    test('rejects a term above the configured maximum', () async {
      final renewal = await controller.requestRenewal(
        lease: _lease(),
        proposedStart: DateTime(2027, 1, 1),
        proposedEnd: DateTime(2028, 1, 31),
        proposedRent: 1000,
        terms: const LeaseRenewalTerms(
          config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
        ),
      );

      expect(renewal, isNull);
      expect(repository.createCalls, 0);
      expect(controller.errorMessage.value, contains('exceed 12 months'));
    });

    test('accepts a term inside the configured range', () async {
      final renewal = await controller.requestRenewal(
        lease: _lease(),
        proposedStart: DateTime(2027, 1, 1),
        proposedEnd: DateTime(2027, 12, 31),
        proposedRent: 1000,
        terms: const LeaseRenewalTerms(
          config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
        ),
      );

      expect(renewal, isNotNull);
      expect(repository.createCalls, 1);
      expect(repository.created?.proposedStart, 'Jan 1, 2027');
      expect(repository.created?.proposedEnd, 'Dec 31, 2027');
    });

    test('does not impose limits when no configuration exists', () async {
      final renewal = await controller.requestRenewal(
        lease: _lease(),
        proposedStart: DateTime(2027, 1, 1),
        proposedEnd: DateTime(2027, 5, 31),
        proposedRent: 1000,
        terms: const LeaseRenewalTerms(),
      );

      expect(renewal, isNotNull);
      expect(repository.createCalls, 1);
    });

    test('rejects any term when the configured range is inverted', () async {
      final renewal = await controller.requestRenewal(
        lease: _lease(),
        proposedStart: DateTime(2027, 1, 1),
        proposedEnd: DateTime(2027, 9, 30),
        proposedRent: 1000,
        terms: const LeaseRenewalTerms(
          config: LeaseConfig(minLeaseMonths: 12, maxLeaseMonths: 6),
        ),
      );

      expect(renewal, isNull);
      expect(repository.createCalls, 0);
      expect(controller.errorMessage.value, contains('misconfigured'));
    });
  });
}
