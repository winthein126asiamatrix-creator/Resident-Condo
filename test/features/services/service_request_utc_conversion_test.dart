import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:test/core/network/dio_api_service.dart';
import 'package:test/core/utils/app_timezone.dart';
import 'package:test/features/services/data/datasources/condo_service_remote_data_source.dart';
import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/repositories/condo_service_repository.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/domain/usecases/condo_service_usecases.dart';
import 'package:test/features/services/presentation/controllers/condo_service_controller.dart';

const _serviceId = 'rbt_2';
const _localDate = '2026-12-09';
const _yangon = 'Asia/Yangon';
const _kolkata = 'Asia/Kolkata';
const _localSlot = '11:00 - 11:30';

ServiceRequest _request({
  String date = _localDate,
  String slot = _localSlot,
  String timezone = _yangon,
}) => ServiceRequest(
  id: 'local-service-request',
  serviceId: _serviceId,
  serviceName: 'Deep clean',
  scheduledDate: date,
  scheduledSlot: slot,
  status: ServiceRequestStatus.requested,
  price: 0,
  requestedOn: '',
  provider: null,
  timezone: timezone,
);

/// Captures the body the remote data source hands to `POST /service-requests`.
class _CapturingApiService extends Fake implements DioApiService {
  Object? lastData;
  int postCalls = 0;

  @override
  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    postCalls++;
    lastData = data;
    final response = <String, dynamic>{};
    if (parse != null) return parse(response);
    return response as T;
  }
}

class _StubRepository extends Fake implements CondoServiceRepository {
  _StubRepository(this.periods);

  final ServiceUnavailablePeriods periods;
  ServiceRequest? submitted;

  @override
  Future<ServiceUnavailablePeriods> getUnavailablePeriods(String id) async =>
      periods;

  @override
  Future<ServiceRequest> createRequest(ServiceRequest request) async {
    submitted = request;
    return request;
  }
}

CondoService _serviceIn(String timezone) => CondoService(
  id: 'rbt_4',
  name: 'Deep clean',
  timezone: timezone,
  bookingTimeSettings: ServiceBookingTimeSettings(
    durationMinutes: 60,
    availabilityStartTime: '08:00',
    availabilityEndTime: '17:00',
  ),
);

void main() {
  group('AppTimezone UTC formatting', () {
    test('11:00 and 11:30 Asia/Yangon become 04:30 and 05:00 UTC', () {
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:00',
          timeZone: _yangon,
        ),
        '04:30',
      );
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:30',
          timeZone: _yangon,
        ),
        '05:00',
      );
    });

    test('11:00 and 11:30 Asia/Kolkata become 05:30 and 06:00 UTC', () {
      // Same local times, different configured zone: the UTC+05:30 offset is
      // resolved from the timezone database, never hardcoded.
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:00',
          timeZone: _kolkata,
        ),
        '05:30',
      );
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:30',
          timeZone: _kolkata,
        ),
        '06:00',
      );
    });

    test('output is HH:mm with no timezone suffix', () {
      for (final time in <String>['00:00', '08:15', '11:00', '23:59']) {
        final converted = AppTimezone.formatUtcTime(
          date: _localDate,
          time: time,
          timeZone: _yangon,
        );
        expect(converted, matches(RegExp(r'^\d{2}:\d{2}$')), reason: time);
        expect(converted, isNot(contains('Z')), reason: time);
        expect(converted, isNot(contains('+')), reason: time);
      }
    });

    test('date-boundary conversion keeps the caller local date', () {
      // 00:30 Dec 9 in Yangon is 18:00 Dec 8 UTC.
      expect(
        AppTimezone.toUtcDateTime(
          date: _localDate,
          time: '00:30',
          timeZone: _yangon,
        ),
        DateTime.utc(2026, 12, 8, 18),
      );
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '00:30',
          timeZone: _yangon,
        ),
        '18:00',
      );
    });

    test('UTC service timezone is a no-op', () {
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:00',
          timeZone: 'UTC',
        ),
        '11:00',
      );
    });

    test('empty time stays empty instead of becoming midnight', () {
      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '',
          timeZone: _yangon,
        ),
        '',
      );
    });

    test('device timezone does not affect conversion', () {
      AppTimezone.ensureInitialized();
      final original = tz.local;
      addTearDown(() => tz.setLocalLocation(original));
      tz.setLocalLocation(tz.getLocation('America/New_York'));

      expect(
        AppTimezone.formatUtcTime(
          date: _localDate,
          time: '11:00',
          timeZone: _yangon,
        ),
        '04:30',
      );
    });
  });

  group('service request payload', () {
    test('sends UTC times and preserves service_id and local date', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);

      await datasource.createRequest(_request());

      final payload = Map<String, dynamic>.from(api.lastData! as Map);
      expect(payload['service_id'], _serviceId);
      expect(payload['date'], _localDate);
      expect(payload['start_time'], '04:30');
      expect(payload['end_time'], '05:00');
      expect(payload['start_time'], matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(payload['end_time'], matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(payload['start_time'], isNot(contains('Z')));
      expect(payload['end_time'], isNot(contains('+00:00')));
    });

    test('UTC+05:30 service sends 05:30/06:00 for 11:00/11:30', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);
      final request = _request(timezone: _kolkata);

      await datasource.createRequest(request);
      final first = Map<String, dynamic>.from(api.lastData! as Map);

      expect(first['service_id'], _serviceId);
      expect(first['date'], _localDate);
      expect(first['start_time'], '05:30');
      expect(first['end_time'], '06:00');
      expect(first['start_time'], matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(first['end_time'], matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(first['start_time'], isNot(contains('Z')));
      expect(first['end_time'], isNot(contains('+')));

      // A retry starts from the same local request and must not shift again.
      expect(request.scheduledSlot, _localSlot);
      expect(request.timezone, _kolkata);
      await datasource.createRequest(request);
      expect(api.lastData, first);
    });

    test('UTC+05:30 date-boundary keeps the selected local date', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);

      // 00:15-00:45 Dec 9 in Kolkata is 18:45-19:15 Dec 8 UTC.
      await datasource.createRequest(
        _request(timezone: _kolkata, slot: '00:15 - 00:45'),
      );

      final payload = Map<String, dynamic>.from(api.lastData! as Map);
      expect(payload['date'], _localDate);
      expect(payload['start_time'], '18:45');
      expect(payload['end_time'], '19:15');
    });

    test('does not mutate the request and does not convert twice', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);
      final request = _request();

      await datasource.createRequest(request);
      final first = Map<String, dynamic>.from(api.lastData! as Map);

      // The request keeps service-local time, so a retry starts from the same
      // input instead of shifting an already-converted value.
      expect(request.scheduledSlot, _localSlot);
      expect(request.timezone, _yangon);

      await datasource.createRequest(request);
      expect(api.postCalls, 2);
      expect(api.lastData, first);
    });

    test('date-boundary payload keeps the selected local date', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);

      await datasource.createRequest(_request(slot: '00:30 - 01:00'));

      final payload = Map<String, dynamic>.from(api.lastData! as Map);
      expect(payload['date'], _localDate);
      expect(payload['start_time'], '18:00');
      expect(payload['end_time'], '18:30');
    });

    test('UTC service times are sent unchanged', () async {
      final api = _CapturingApiService();
      final datasource = CondoServiceRemoteDataSource(api);

      await datasource.createRequest(_request(timezone: 'UTC'));

      final payload = Map<String, dynamic>.from(api.lastData! as Map);
      expect(payload['start_time'], '11:00');
      expect(payload['end_time'], '11:30');
    });

    test(
      'bookService carries the scheduling timezone into the payload',
      () async {
        final repository = _StubRepository(
          ServiceUnavailablePeriods(
            serviceId: 'rbt_4',
            timezone: 'UTC',
            periods: const <UnavailablePeriod>[],
          ),
        );
        final controller = CondoServiceController(
          CondoServiceUseCases(repository),
        );
        final service = _serviceIn(_yangon);
        controller.selectService(service);
        await controller.refreshAvailability();

        // Tomorrow in the service timezone is always selectable and future.
        final date = ServiceScheduling.todayInTimezone(_yangon)
            .add(const Duration(days: 1));
        controller.onDateSelected(date);
        final slot = controller.selectedDateSlots.firstWhere(
          (candidate) => candidate.isAvailable,
        );
        controller.selectSlot(slot);

        final request = await controller.bookService(
          service: service,
          date: controller.scheduledDateForBooking!,
          slot: controller.bookingSlotValue!,
        );
        expect(request, isNotNull);
        expect(repository.submitted, isNotNull);
        expect(repository.submitted!.timezone, _yangon);

        final api = _CapturingApiService();
        await CondoServiceRemoteDataSource(api)
            .createRequest(repository.submitted!);
        final payload = Map<String, dynamic>.from(api.lastData! as Map);
        final expectedStart = AppTimezone.formatUtcTime(
          date: repository.submitted!.scheduledDate,
          time: slot.startTime,
          timeZone: _yangon,
        );
        expect(payload['start_time'], expectedStart);
        expect(payload['date'], repository.submitted!.scheduledDate);
      },
    );
  });
}
