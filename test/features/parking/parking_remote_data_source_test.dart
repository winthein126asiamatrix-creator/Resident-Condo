import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_end_points.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/core/network/token_storage.dart';
import 'package:test/features/parking/data/datasources/parking_remote_data_source.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';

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

  test('repository delegates to the remote source', () async {
    final remote = FakeParkingRemoteDataSource();
    final repository = ParkingRepositoryImpl(ParkingLocalDataSource(), remote);

    final response = await repository.getMyParking();

    expect(remote.calls, 1);
    expect(response.unitId, 12);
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
}
