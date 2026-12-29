import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/cache/api_cache_store.dart';
import 'package:test/core/cache/app_cache_database.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/features/facilities/data/datasources/facility_local_data_source.dart';
import 'package:test/features/facilities/data/datasources/facility_remote_data_source.dart';
import 'package:test/features/facilities/data/repositories/facility_repository_impl.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';

import 'support/facility_test_support.dart';

Future<AppCacheDatabase> _openTempCache() async {
  final dir = await Directory.systemTemp.createTemp('resident_condo_facilities_');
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

FacilityRepositoryImpl _repository({
  required FacilityLocalDataSource local,
  required FakeDioApiService service,
}) => FacilityRepositoryImpl(local, FacilityRemoteDataSource(service));

Map<String, dynamic> _envelope(Object? data) => <String, dynamic>{
  'success': true,
  'data': data,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('facility cache is empty by default and account scoped', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    var account = 'user:1';
    final local = FacilityLocalDataSource(
      cache: store,
      accountKey: () => account,
    );

    expect(await local.readFacilities(), isNull);
    expect(await local.readReservations(), isNull);

    await local.saveFacilities([]);
    final savedEmpty = await local.readFacilities();
    expect(savedEmpty, isNotNull);
    expect(savedEmpty, isEmpty);

    await local.saveFacilities([sampleFacility()]);
    expect(await local.readFacilities(), hasLength(1));

    // Another resident can never read the previous account's cache.
    account = 'user:2';
    expect(await local.readFacilities(), isNull);
    expect(await local.readReservations(), isNull);

    account = 'user:1';
    expect(await local.readFacilities(), hasLength(1));
  });

  test('clearing account cache removes facilities and reservations', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    final local = FacilityLocalDataSource(
      cache: store,
      accountKey: () => 'user:1',
    );
    await local.saveFacilities([sampleFacility()]);
    await local.saveReservations([
      FacilityReservation.fromJson(reservationJson()),
    ]);

    await store.clearAccountData();

    expect(await local.readFacilities(), isNull);
    expect(await local.readReservations(), isNull);
  });

  test('unreadable cache payloads are discarded', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    final local = FacilityLocalDataSource(
      cache: store,
      accountKey: () => 'user:1',
    );
    final key =
        '${FacilityLocalDataSource.facilitiesCacheKeyPrefix}:user:1';
    await store.save(key: key, accountKey: 'user:1', payload: 'oops');

    expect(await local.readFacilities(), isNull);
    expect(await store.read(key), isNull);
  });

  test('reservation cache upserts, removes and deduplicates by id', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    final local = FacilityLocalDataSource(
      cache: store,
      accountKey: () => 'user:1',
    );
    final first = FacilityReservation.fromJson(reservationJson(id: 'RES-1'));
    final second = FacilityReservation.fromJson(reservationJson(id: 'RES-2'));

    await local.saveReservations([first, first]);
    expect(await local.readReservations(), hasLength(1));

    await local.upsertReservation(second);
    expect(
      (await local.readReservations())!.map((item) => item.id),
      ['RES-2', 'RES-1'],
    );

    final updated = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', status: 'approved', canCancel: true),
    );
    await local.upsertReservation(updated);
    final upserted = await local.readReservations();
    expect(upserted, hasLength(2));
    expect(upserted!.firstWhere((item) => item.id == 'RES-1').status, 'approved');

    await local.removeReservation('RES-2');
    expect((await local.readReservations())!.single.id, 'RES-1');
  });

  test('facilities are cached only after a successful API response', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    final local = FacilityLocalDataSource(
      cache: store,
      accountKey: () => 'user:1',
    );
    final service = FakeDioApiService()
      ..payloadsByPath['/facilities'] = _envelope(<String, dynamic>{
        'items': [facilityJson()],
        'generated_at': '2026-12-23T12:00:00+06:30',
      });
    final repo = _repository(local: local, service: service);

    final facilities = await repo.getFacilities();
    expect(facilities.single.name, 'Fitness Centre');
    expect((await local.readFacilities())!.single.id, 'facility-gym');

    service.errorsByPath['/facilities'] = const ApiException(
      'No connection.',
      kind: ApiFailureKind.network,
    );
    await expectLater(repo.getFacilities(), throwsA(isA<ApiException>()));

    // The failed request did not overwrite the last real snapshot.
    final cached = await repo.getCachedFacilities();
    expect(cached, hasLength(1));
    expect(cached!.single.id, 'facility-gym');
  });

  test('a failed facilities request never returns fabricated data', () async {
    final db = await _openTempCache();
    final local = FacilityLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => 'user:1',
    );
    final service = FakeDioApiService()
      ..errorsByPath['/facilities'] = const ApiException(
        'No connection.',
        kind: ApiFailureKind.network,
      );
    final repo = _repository(local: local, service: service);

    await expectLater(repo.getFacilities(), throwsA(isA<ApiException>()));
    expect(await repo.getCachedFacilities(), isNull);
  });

  test('refreshing reservations drops 404/403 and keeps network failures',
      () async {
    final db = await _openTempCache();
    final local = FacilityLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => 'user:1',
    );
    await local.saveReservations([
      FacilityReservation.fromJson(reservationJson(id: 'RES-1')),
      FacilityReservation.fromJson(reservationJson(id: 'RES-2')),
      FacilityReservation.fromJson(reservationJson(id: 'RES-3')),
    ]);
    final service = FakeDioApiService()
      ..errorsByPath['/facility-reservations/RES-1'] = const ApiException(
        'Not found.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      )
      ..errorsByPath['/facility-reservations/RES-3'] = const ApiException(
        'Forbidden.',
        kind: ApiFailureKind.forbidden,
        statusCode: 403,
      )
      ..errorsByPath['/facility-reservations/RES-2'] = const ApiException(
        'No connection.',
        kind: ApiFailureKind.network,
      );
    final repo = _repository(local: local, service: service);

    final result = await repo.refreshReservations();

    expect(result.warning, isNotNull);
    expect(result.reservations.map((item) => item.id), ['RES-2']);
    expect(
      (await local.readReservations())!.map((item) => item.id),
      ['RES-2'],
    );
  });

  test('reservation detail 404 removes the stale cached record', () async {
    final db = await _openTempCache();
    final local = FacilityLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => 'user:1',
    );
    await local.saveReservations([
      FacilityReservation.fromJson(reservationJson(id: 'RES-1')),
    ]);
    final service = FakeDioApiService()
      ..errorsByPath['/facility-reservations/RES-1'] = const ApiException(
        'Not found.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      );
    final repo = _repository(local: local, service: service);

    await expectLater(
      repo.getReservation('RES-1'),
      throwsA(isA<ApiException>()),
    );
    expect(await local.readReservations(), isEmpty);
  });

  test(
    'cancel merges the partial response into the known record when the refetch fails',
    () async {
      final db = await _openTempCache();
      final local = FacilityLocalDataSource(
        cache: ApiCacheStore(db),
        accountKey: () => 'user:1',
      );
      final known = FacilityReservation.fromJson(
        reservationJson(id: 'RES-1', canCancel: true),
      );
      await local.saveReservations([known]);
      final service = FakeDioApiService()
        ..payloadsByPath['/facility-reservations/RES-1/cancel'] = _envelope(
          <String, dynamic>{
            'id': 'RES-1',
            'status': 'cancelled',
            'cancelled_at': '2026-12-23T10:00:00+06:30',
          },
        )
        ..errorsByPath['/facility-reservations/RES-1'] = const ApiException(
          'No connection.',
          kind: ApiFailureKind.network,
        );
      final repo = _repository(local: local, service: service);

      final updated = await repo.cancelReservation(known);

      expect(updated.id, 'RES-1');
      expect(updated.status, 'cancelled');
      expect(updated.cancelledAt, '2026-12-23T10:00:00+06:30');
      expect(updated.canCancel, isFalse);
      // The partial response never replaces the full record.
      expect(updated.facilityName, known.facilityName);
      expect(updated.facilityId, known.facilityId);
      expect(updated.date, known.date);
      expect(updated.startAt, known.startAt);
      expect(updated.endAt, known.endAt);
      expect(updated.durationMinutes, known.durationMinutes);
      expect(updated.guestCount, known.guestCount);
      expect(updated.createdAt, known.createdAt);

      final cached = await local.readReservations();
      expect(cached, hasLength(1));
      expect(cached!.single.status, 'cancelled');
      expect(cached.single.facilityName, known.facilityName);
      expect(
        service.requestedPaths,
        containsAll(<String>[
          '/facility-reservations/RES-1/cancel',
          '/facility-reservations/RES-1',
        ]),
      );
    },
  );

  test('cancel uses the refetched full reservation when available', () async {
    final db = await _openTempCache();
    final local = FacilityLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => 'user:1',
    );
    final known = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', canCancel: true),
    );
    await local.saveReservations([known]);
    final fresh = FacilityReservation.fromJson(
      reservationJson(
        id: 'RES-1',
        status: 'cancelled',
        canCancel: false,
        cancelledAt: '2026-12-23T10:00:00+06:30',
        facilityName: 'Fitness Centre (Updated)',
      ),
    );
    final service = FakeDioApiService()
      ..payloadsByPath['/facility-reservations/RES-1/cancel'] = _envelope(
        <String, dynamic>{
          'id': 'RES-1',
          'status': 'cancelled',
          'cancelled_at': '2026-12-23T10:00:00+06:30',
        },
      )
      ..payloadsByPath['/facility-reservations/RES-1'] = _envelope(
        reservationJson(
          id: 'RES-1',
          status: 'cancelled',
          canCancel: false,
          cancelledAt: '2026-12-23T10:00:00+06:30',
          facilityName: 'Fitness Centre (Updated)',
        ),
      );
    final repo = _repository(local: local, service: service);

    final updated = await repo.cancelReservation(known);

    expect(updated.facilityName, fresh.facilityName);
    expect(updated.status, 'cancelled');
    expect((await local.readReservations())!.single.facilityName,
        'Fitness Centre (Updated)');
  });

  test('created reservations are added to the account cache', () async {
    final db = await _openTempCache();
    final local = FacilityLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => 'user:1',
    );
    final service = FakeDioApiService()
      ..payloadsByPath['/facility-reservations'] = _envelope(
        reservationJson(id: 'RES-9'),
      );
    final repo = _repository(local: local, service: service);
    final request = FacilityReservationRequest(
      facilityId: 'facility-gym',
      date: '2026-12-24',
      startAt: '2026-12-24T09:00:00+06:30',
      durationMinutes: 60,
      guestCount: 2,
    );

    final created = await repo.createReservation(
      request,
      idempotencyKey: 'key-1',
    );

    expect(created.id, 'RES-9');
    final cached = await local.readReservations();
    expect(cached, hasLength(1));
    expect(cached!.single.id, 'RES-9');
  });
}
