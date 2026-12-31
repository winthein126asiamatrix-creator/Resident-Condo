import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_end_points.dart';
import 'package:test/features/complaints/data/datasources/complaint_remote_data_source.dart';

import 'support/complaint_test_support.dart';
import '../facilities/support/facility_test_support.dart';

void main() {
  test(
    'GET /complaints/categories parses items, labels and backend order',
    () async {
      final service = FakeDioApiService()..payload = complaintCategoriesJson();
      final source = ComplaintRemoteDataSource(service);

      final categories = await source.getCategories();

      expect(ApiEndPoints.complaintCategories, '/complaints/categories');
      expect(service.requestedPaths, ['/complaints/categories']);
      expect(service.lastQuery, isNull);
      expect(categories.map((c) => c.code).toList(), [
        'utilities',
        'cleanliness',
      ]);
      expect(categories.map((c) => c.label).toList(), [
        'Backend Utilities Label',
        'Backend Cleanliness Label',
      ]);
      expect(categories.map((c) => c.sortOrder).toList(), [1, 2]);
      expect(categories.map((c) => c.id).toList(), [7, 2]);
    },
  );

  test(
    'inactive or codeless items are excluded without requiring is_active',
    () async {
      final service = FakeDioApiService()
        ..payload = <String, dynamic>{
          'items': <Object?>[
            <String, dynamic>{
              'id': 1,
              'code': 'noise',
              'label': 'Noise',
              'sort_order': 1,
            },
            <String, dynamic>{
              'id': 2,
              'code': 'inactive',
              'label': 'Inactive',
              'sort_order': 2,
              'is_active': false,
            },
            <String, dynamic>{
              'id': 3,
              'code': '',
              'label': 'Blank code',
              'sort_order': 3,
            },
          ],
        };

      final categories = await ComplaintRemoteDataSource(service)
          .getCategories();

      expect(categories.map((c) => c.code).toList(), ['noise']);
      expect(categories.single.isActive, isTrue);
    },
  );

  test('a response without an items list yields no categories', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{'items': <Object?>[]};

    expect(await ComplaintRemoteDataSource(service).getCategories(), isEmpty);
  });
}
