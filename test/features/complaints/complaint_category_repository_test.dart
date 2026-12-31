import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/complaints/data/datasources/complaint_local_data_source.dart';
import 'package:test/features/complaints/data/datasources/complaint_remote_data_source.dart';
import 'package:test/features/complaints/data/repositories/complaint_repository_impl.dart';

import 'support/complaint_test_support.dart';
import '../facilities/support/facility_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('caches under complaints:categories and serves cached catalog first',
      () async {
    final cache = await openTempComplaintCache();
    final service = FakeDioApiService()..payload = complaintCategoriesJson();
    final repository = ComplaintRepositoryImpl(
      ComplaintRemoteDataSource(service),
      ComplaintLocalDataSource(cache),
    );

    final first = await repository.getCategories();
    expect(first.map((c) => c.code).toList(), ['utilities', 'cleanliness']);
    expect(service.requestedPaths, ['/complaints/categories']);
    expect(await cache.read('complaints:categories'), isNotNull);

    final second = await repository.getCategories();
    expect(second.map((c) => c.code).toList(), ['utilities', 'cleanliness']);
    expect(service.requestedPaths, hasLength(1));
  });

  test('forceRefresh re-fetches and updates the cached catalog', () async {
    final cache = await openTempComplaintCache();
    final service = FakeDioApiService()..payload = complaintCategoriesJson();
    final repository = ComplaintRepositoryImpl(
      ComplaintRemoteDataSource(service),
      ComplaintLocalDataSource(cache),
    );

    await repository.getCategories();
    service.payload = <String, dynamic>{
      'items': <Object?>[
        <String, dynamic>{
          'id': 8,
          'code': 'other',
          'label': 'Fresh label',
          'sort_order': 1,
        },
      ],
    };

    final refreshed = await repository.getCategories(forceRefresh: true);

    expect(service.requestedPaths, hasLength(2));
    expect(refreshed.map((c) => c.code).toList(), ['other']);
    expect(
      (await repository.getCachedCategories())?.single.label,
      'Fresh label',
    );
  });

  test('remote failure falls back to cached categories', () async {
    final cache = await openTempComplaintCache();
    final service = FakeDioApiService()..payload = complaintCategoriesJson();
    final repository = ComplaintRepositoryImpl(
      ComplaintRemoteDataSource(service),
      ComplaintLocalDataSource(cache),
    );

    await repository.getCategories();
    service.error = const ApiException('Network unavailable');

    final fallback = await repository.getCategories(forceRefresh: true);

    expect(fallback.map((c) => c.code).toList(), ['utilities', 'cleanliness']);
  });

  test('empty remote response does not overwrite a valid cache', () async {
    final cache = await openTempComplaintCache();
    final service = FakeDioApiService()..payload = complaintCategoriesJson();
    final repository = ComplaintRepositoryImpl(
      ComplaintRemoteDataSource(service),
      ComplaintLocalDataSource(cache),
    );

    await repository.getCategories();
    service.payload = <String, dynamic>{'items': <Object?>[]};

    final result = await repository.getCategories(forceRefresh: true);

    expect(result.map((c) => c.code).toList(), ['utilities', 'cleanliness']);
    expect(
      (await repository.getCachedCategories())?.map((c) => c.code).toList(),
      ['utilities', 'cleanliness'],
    );
  });

  test('remote failure without cache rethrows', () async {
    final cache = await openTempComplaintCache();
    final service = FakeDioApiService()
      ..error = const ApiException('Network unavailable');
    final repository = ComplaintRepositoryImpl(
      ComplaintRemoteDataSource(service),
      ComplaintLocalDataSource(cache),
    );

    await expectLater(
      repository.getCategories(),
      throwsA(isA<ApiException>()),
    );
    expect(await cache.read('complaints:categories'), isNull);
  });

  test('cached snapshot skips inactive or codeless options', () async {
    final cache = await openTempComplaintCache();
    await cache.save(
      key: 'complaints:categories',
      payload: <Object?>[
        <String, dynamic>{
          'code': 'noise',
          'label': 'Noise',
          'is_active': true,
        },
        <String, dynamic>{
          'code': 'legacy',
          'label': 'Legacy',
          'is_active': false,
        },
      ],
    );

    final cached = await ComplaintLocalDataSource(cache).readCategories();

    expect(cached?.map((c) => c.code).toList(), ['noise']);
  });
}
