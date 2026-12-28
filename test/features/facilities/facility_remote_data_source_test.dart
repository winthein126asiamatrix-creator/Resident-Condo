import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/core/network/token_storage.dart';
import 'package:test/features/facilities/data/datasources/facility_remote_data_source.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';

import 'support/facility_test_support.dart';

class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<AuthTokens?> readTokens() async => null;

  @override
  Future<bool> writeTokens(AuthTokens tokens) async => true;

  @override
  Future<void> clearTokens() async {}
}

class _FakeDioApiService extends DioApiService {
  _FakeDioApiService()
    : super(
        tokenStorage: _MemoryTokenStorage(),
        baseUrl: 'https://example.test/api/v1',
      );

  final List<String> requestedPaths = <String>[];
  final List<Object?> postedBodies = <Object?>[];
  final List<Options?> capturedOptions = <Options?>[];
  Map<String, dynamic>? lastQuery;
  Object? payload;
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
    if (parse == null) return payload as T;
    return parse(payload);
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
    capturedOptions.add(options);
    final failure = error;
    if (failure != null) throw failure;
    if (parse == null) return payload as T;
    return parse(payload);
  }
}

void main() {
  test('fetches availability without query parameters', () async {
    final service = _FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': availabilityJson(),
      };
    final source = FacilityRemoteDataSource(service);
    final availability = await source.getAvailability('facility-gym');

    expect(service.requestedPaths, ['/facilities/facility-gym/availability']);
    expect(service.lastQuery, isNull);
    expect(availability.date, '2026-12-24');
    expect(availability.availableStartTimes, hasLength(2));
  });

  test('sends date and guest_count only when they are selected', () async {
    final service = _FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': availabilityJson(),
      };
    final source = FacilityRemoteDataSource(service);

    await source.getAvailability('facility-gym');
    expect(service.lastQuery, isNull);

    await source.getAvailability(
      'facility-gym',
      date: '2026-12-25',
      guestCount: 3,
    );
    expect(service.lastQuery, {'date': '2026-12-25', 'guest_count': 3});
  });

  test('posts the reservation body to /facility-reservations', () async {
    final service = _FakeDioApiService()
      ..payload = <String, dynamic>{'success': true, 'data': reservationJson()};
    final source = FacilityRemoteDataSource(service);
    final request = FacilityReservationRequest(
      facilityId: 'facility-gym',
      date: '2026-12-24',
      startAt: '2026-12-24T09:00:00+06:30',
      durationMinutes: 60,
      guestCount: 2,
    );

    final created = await source.createReservation(
      request,
      idempotencyKey: 'key-1',
    );

    expect(service.requestedPaths, ['/facility-reservations']);
    final body = service.postedBodies.single as Map<String, dynamic>;
    expect(body, request.toJson());
    expect(
      body.keys,
      unorderedEquals(<String>[
        'facility_id',
        'date',
        'start_at',
        'duration_minutes',
        'guest_count',
      ]),
    );
    final options = service.capturedOptions.single;
    expect(options?.headers?['Idempotency-Key'], 'key-1');
    expect(created.id, 'RES-100');
  });

  test('surfaces API failures to the caller', () async {
    final service = _FakeDioApiService()
      ..error = ApiException('Availability could not be loaded.');
    final source = FacilityRemoteDataSource(service);

    await expectLater(
      source.getAvailability('facility-gym'),
      throwsA(isA<ApiException>()),
    );
  });
}
