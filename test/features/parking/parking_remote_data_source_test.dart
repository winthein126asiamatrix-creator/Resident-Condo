import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_end_points.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/core/network/token_storage.dart';
import 'package:test/features/parking/data/datasources/parking_remote_data_source.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking_visitor.dart';
import 'package:test/features/parking/domain/entities/parking_slot.dart';
import 'package:test/features/parking/domain/entities/parking.dart';

import 'support/parking_test_support.dart';

class _MemoryTokenStorage implements TokenStorage {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> readTokens() async => tokens;

  @override
  Future<bool> writeTokens(AuthTokens tokens) async {
    this.tokens = tokens;
    return true;
  }

  @override
  Future<void> clearTokens() async {
    tokens = null;
  }
}

class _FakeDioApiService extends DioApiService {
  _FakeDioApiService()
    : super(
        tokenStorage: _MemoryTokenStorage(),
        baseUrl: 'https://example.test/api/v1',
      );

  final List<String> requestedPaths = <String>[];
  final List<Object?> postedBodies = <Object?>[];
  Map<String, dynamic>? lastQuery;
  Object? payload = sampleMyParkingJson;
  Object? error;

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    requestedPaths.add(path);
    lastQuery = query;
    final failure = error;
    if (failure != null) throw failure;
    return parse!(payload);
  }

  @override
  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    requestedPaths.add(path);
    postedBodies.add(data);
    final failure = error;
    if (failure != null) throw failure;
    return parse!(payload);
  }
}

void main() {
  test('calls GET /parking/my exactly once and parses the response', () async {
    final service = _FakeDioApiService();
    final response = await ApiParkingRemoteDataSource(service).getMyParking();

    // The base URL already ends with /api/v1, so the path must not repeat it.
    expect(ApiEndPoints.parkingMy, '/parking/my');
    expect(service.requestedPaths, ['/parking/my']);
    expect(response.unitId, 12);
    expect(response.allocations.length, 2);
  });

  test('calls GET /parking/rentals with no query parameters', () async {
    final service = _FakeDioApiService()
      ..payload = rentalsJson([
        rentalJson(id: 1, state: 'submitted'),
        rentalJson(id: 2, state: 'active', slotId: 4, slotName: 'B1-01'),
      ]);

    final response = await ApiParkingRemoteDataSource(service)
        .getRentalParking();

    expect(ApiEndPoints.parkingSlotRentals, '/parking/rentals');
    expect(service.requestedPaths, ['/parking/rentals']);
    expect(service.lastQuery, isNull);
    expect(response.requests.length, 2);
    expect(response.requests.first.status, ParkingSlotRequestStatus.submitted);
    expect(response.requests.last.status, ParkingSlotRequestStatus.active);
    expect(response.requests.last.slotName, 'B1-01');
  });

  test('repository delegates to the remote source', () async {
    final remote = FakeParkingRemoteDataSource();
    final repository = ParkingRepositoryImpl(ParkingLocalDataSource(), remote);

    final response = await repository.getMyParking();

    expect(remote.calls, 1);
    expect(response.unitId, 12);
  });

  test('requests the paginated guest list with page and limit', () async {
    final service = _FakeDioApiService()
      ..payload = guestRequestsJson(
        items: [guestRequestJson(id: 21), guestRequestJson(id: 22)],
        page: 2,
        limit: 10,
        total: 12,
      );

    final response = await ApiParkingRemoteDataSource(service)
        .getGuestParkingRequests(page: 2, limit: 10);

    expect(service.requestedPaths, ['/parking/requests']);
    expect(service.lastQuery, {'page': 2, 'limit': 10});
    expect(response.items.length, 2);
    expect(response.page, 2);
    expect(response.limit, 10);
    expect(response.total, 12);
  });

  test('requests one guest request by id', () async {
    final service = _FakeDioApiService()
      ..payload = guestRequestDetailsJson(id: 7);

    final details = await ApiParkingRemoteDataSource(service)
        .getGuestParkingRequestDetails(7);

    expect(service.requestedPaths, ['/parking/requests/7']);
    expect(details.id, 7);
    expect(details.hostResident, 'Alex Johnson');
  });

  test('posts the visitor registration body to /parking/visitors', () async {
    final service = _FakeDioApiService()
      ..payload = <String, dynamic>{
        'visitor': {'id': 5, 'name': 'Ko Aung'},
        'request': null,
        'pass_url': null,
        'available_slots_count': 2,
        'next_action': null,
      };
    final request = VisitorRegistrationRequest(
      name: 'Ko Aung',
      visitFrom: DateTime.utc(2026, 12, 18, 9),
      visitTo: DateTime.utc(2026, 12, 18, 12),
      hasVehicle: true,
      plateNumber: 'YGN-5678',
      vehicleTypeCode: 'sedan',
      vehicleModel: ' Toyota Prius ',
    );

    final response = await ApiParkingRemoteDataSource(service)
        .registerVisitor(request);

    expect(ApiEndPoints.parkingVisitors, '/parking/visitors');
    expect(service.requestedPaths, ['/parking/visitors']);
    expect(service.postedBodies.single, request.toJson());
    final body = service.postedBodies.single as Map<String, dynamic>;
    expect(body['vehicle_type'], 'sedan');
    expect(body['vehicle_model'], 'Toyota Prius');
    expect(response.visitor.id, 5);
    expect(response.request, isNull);
    expect(response.availableSlotsCount, 2);
  });

  test('sends request-mode slot query parameters', () async {
    final service = _FakeDioApiService()
      ..payload = {'items': [], 'page': 1, 'limit': 20, 'total': 0};

    await ApiParkingRemoteDataSource(service)
        .getAvailableSlots(page: 1, limit: 20, query: SlotQuery.forRequest(21));

    expect(service.requestedPaths, ['/parking/available-slots']);
    expect(service.lastQuery, {'page': 1, 'limit': 20, 'request_id': 21});
  });

  test('sends dates-mode slot query parameters', () async {
    final service = _FakeDioApiService()
      ..payload = {'items': [], 'page': 2, 'limit': 10, 'total': 0};

    await ApiParkingRemoteDataSource(service).getAvailableSlots(
      page: 2,
      limit: 10,
      query: SlotQuery.forDates(
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        towerId: 3,
      ),
    );

    expect(service.lastQuery, {
      'page': 2,
      'limit': 10,
      'visit_from': '2026-12-18T09:00:00.000Z',
      'visit_to': '2026-12-18T12:00:00.000Z',
      'tower_id': 3,
    });
  });

  group('API failures are never an empty allocation list', () {
    final failures = <String, ApiException>{
      '401': const ApiException(
        'Your session has expired. Please sign in again.',
        kind: ApiFailureKind.unauthorized,
        statusCode: 401,
      ),
      '503': const ApiException(
        'The parking feature is not installed.',
        kind: ApiFailureKind.server,
        statusCode: 503,
      ),
      '404': const ApiException(
        'That information is no longer available.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      ),
      '500': const ApiException(
        'The server had a problem. Please try again shortly.',
        kind: ApiFailureKind.server,
        statusCode: 500,
      ),
      'network': const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      ),
      'timeout': const ApiException(
        'The server took too long to respond. Please try again.',
        kind: ApiFailureKind.timeout,
      ),
    };

    for (final entry in failures.entries) {
      test(entry.key, () async {
        final service = _FakeDioApiService()..error = entry.value;
        final dataSource = ApiParkingRemoteDataSource(service);

        await expectLater(
          dataSource.getMyParking(),
          throwsA(same(entry.value)),
        );
      });
    }
  });

  group('guest list failures are not an empty list', () {
    final failures = <String, ApiException>{
      '401': const ApiException(
        'Your session has expired. Please sign in again.',
        kind: ApiFailureKind.unauthorized,
        statusCode: 401,
      ),
      '404 unit': const ApiException(
        'That information is no longer available.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      ),
      '503': const ApiException(
        'The parking feature is not installed.',
        kind: ApiFailureKind.server,
        statusCode: 503,
      ),
      'network': const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      ),
    };

    for (final entry in failures.entries) {
      test(entry.key, () async {
        final service = _FakeDioApiService()..error = entry.value;
        final dataSource = ApiParkingRemoteDataSource(service);

        await expectLater(
          dataSource.getGuestParkingRequests(page: 1, limit: 20),
          throwsA(same(entry.value)),
        );
      });
    }
  });

  group('guest details failures are not fabricated requests', () {
    final failures = <String, ApiException>{
      '401': const ApiException(
        'Your session has expired. Please sign in again.',
        kind: ApiFailureKind.unauthorized,
        statusCode: 401,
      ),
      '404 request': const ApiException(
        'Request not found.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      ),
      'network': const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      ),
    };

    for (final entry in failures.entries) {
      test(entry.key, () async {
        final service = _FakeDioApiService()..error = entry.value;
        final dataSource = ApiParkingRemoteDataSource(service);

        await expectLater(
          dataSource.getGuestParkingRequestDetails(21),
          throwsA(same(entry.value)),
        );
      });
    }
  });
}
