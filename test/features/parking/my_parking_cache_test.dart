import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/cache/api_cache_store.dart';
import 'package:test/core/cache/app_cache_database.dart';
import 'package:test/features/auth/data/models/auth_user.dart';
import 'package:test/features/parking/data/datasources/my_parking_local_data_source.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/session/presentation/controllers/session_controller.dart';

import 'support/parking_test_support.dart';

Future<AppCacheDatabase> _openTempCache() async {
  final dir = await Directory.systemTemp.createTemp('resident_condo_cache_');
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

Future<void> _waitFor(bool Function() condition) async {
  for (var attempt = 0; attempt < 100 && !condition(); attempt++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cache is account scoped', () async {
    final db = await _openTempCache();
    final cache = MyParkingLocalDataSource(cache: ApiCacheStore(db));

    await cache.save(1, sampleMyParking());

    expect((await cache.read(1))?.unitId, 12);
    // Another resident can never read the previous account's allocations.
    expect(await cache.read(2), isNull);
  });

  test('clear invalidates the cached allocations', () async {
    final db = await _openTempCache();
    final cache = MyParkingLocalDataSource(cache: ApiCacheStore(db));
    await cache.save(1, sampleMyParking());

    await cache.clear();

    expect(await cache.read(1), isNull);
  });

  test('unreadable payloads are discarded', () async {
    final db = await _openTempCache();
    final store = ApiCacheStore(db);
    await store.save(
      key: MyParkingLocalDataSource.cacheKey,
      accountKey: '1',
      payload: 'oops',
    );
    final cache = MyParkingLocalDataSource(cache: store);

    expect(await cache.read(1), isNull);
    expect(await store.read(MyParkingLocalDataSource.cacheKey), isNull);
  });

  test('controller shows cached allocations while the API refreshes', () async {
    final db = await _openTempCache();
    final cache = MyParkingLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => '1',
    );
    await cache.save(1, sampleMyParking());

    final remote = FakeParkingRemoteDataSource()
      ..pending = Completer<MyParkingResponse>();
    final controller = ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(
          ParkingLocalDataSource(
            guestParkingReservations: const [],
            slotRequests: const [],
          ),
          remote,
        ),
      ),
      myParkingCache: cache,
    );

    final future = controller.loadMyParking();
    await _waitFor(() => controller.myParking.value != null);

    // Cache first, while the API request is still in flight.
    expect(controller.myParking.value?.allocations.length, 2);
    expect(remote.calls, 1);

    remote.pending!.complete(sampleMyParking());
    await future;
  });

  test('hydrateMyParkingFromCache never calls the API', () async {
    final db = await _openTempCache();
    final cache = MyParkingLocalDataSource(
      cache: ApiCacheStore(db),
      accountKey: () => '1',
    );
    await cache.save(1, sampleMyParking());
    final remote = FakeParkingRemoteDataSource();
    final session = SessionController()
      ..setSession(
        const AuthUser(id: 1, name: 'Resident', phone: '', role: 'owner'),
      );
    final controller = ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(
          ParkingLocalDataSource(
            guestParkingReservations: const [],
            slotRequests: const [],
          ),
          remote,
        ),
      ),
      myParkingCache: cache,
      sessionController: session,
    );

    await controller.hydrateMyParkingFromCache();

    expect(controller.myParking.value?.allocations.length, 2);
    expect(remote.calls, 0);
  });

  test('controller clear drops the allocations', () async {
    final controller = ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(
          ParkingLocalDataSource(
            guestParkingReservations: const [],
            slotRequests: const [],
          ),
          FakeParkingRemoteDataSource(),
        ),
      ),
    );
    await controller.loadMyParking();
    expect(controller.myParking.value, isNotNull);

    controller.clear();

    expect(controller.myParking.value, isNull);
    expect(controller.myParkingError.value, isNull);
  });
}
