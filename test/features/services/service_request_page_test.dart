import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/repositories/condo_service_repository.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/domain/usecases/condo_service_usecases.dart';
import 'package:test/features/services/presentation/controllers/condo_service_controller.dart';
import 'package:test/features/services/presentation/pages/service_request_page.dart';

class _Repo implements CondoServiceRepository {
  _Repo(this.service);
  CondoService service;

  @override
  Future<ServiceUnavailablePeriods> getUnavailablePeriods(int id) async =>
      ServiceUnavailablePeriods(
        serviceId: id,
        timezone: 'UTC',
        periods: const <UnavailablePeriod>[],
      );
  @override
  Future<List<CondoService>> getServices({int page = 1}) async => [service];
  @override
  Future<List<CondoService>?> getCachedServices() async => null;
  @override
  Future<ServiceRequestPageResult> getRequests({
    required String status,
    int page = 1,
  }) async => ServiceRequestPageResult.empty;
  @override
  Future<ServiceRequestPageResult?> getCachedRequests({
    required String status,
  }) async => null;
  @override
  Future<ServiceRequest> createRequest(ServiceRequest request) async => request;
  @override
  Future<ServiceRequest> updateStatus(
    ServiceRequest request,
    ServiceRequestStatus status,
  ) async => request;
  @override
  Future<ServiceRequest> cancelRequest(ServiceRequest request) async => request;
  @override
  Future<ServiceRequest> rateRequest(
    ServiceRequest request,
    int rating,
    String feedback,
  ) async => request;
}

ServiceTimeSlot _slot(int id, String start, {String status = 'available'}) =>
    ServiceTimeSlot(
      id: id,
      startTime: start,
      endTime: '11:00',
      status: status,
      sourceDate: _day,
      sourceStartTime: start,
      sourceEndTime: '11:00',
      displayStartTime: _local12(start),
      displayEndTime: '11:00 AM',
    );

const _day = '2999-12-02';

String _local12(String hhmm) {
  final parts = hhmm.split(':');
  var hour = int.parse(parts[0]);
  final minute = int.parse(parts[1]);
  final period = hour >= 12 ? 'PM' : 'AM';
  hour = hour % 12 == 0 ? 12 : hour % 12;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
}

void main() {
  testWidgets('ServiceRequestPage renders calendar + time + sticky bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = CondoService(
      id: 1,
      name: 'Deep clean',
      availableDates: <ServiceAvailableDate>[
        ServiceAvailableDate(
          date: _day,
          sourceDate: _day,
          slots: <ServiceTimeSlot>[
            _slot(1, '09:00'),
            _slot(2, '10:00', status: 'booked'),
            _slot(3, '13:00'),
          ],
        ),
      ],
    );

    final controller = CondoServiceController(
      CondoServiceUseCases(_Repo(service)),
    );
    Get.testMode = true;
    Get.reset();
    Get.put<CondoServiceController>(controller);
    controller.initSchedulingForService(service);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(420, 1000),
        builder: (context, _) =>
            GetMaterialApp(home: const ServiceRequestPage()),
      ),
    );
    await tester.pumpAndSettle();

    // Calendar
    expect(
      find.byKey(const Key('service-date-picker-horizontal')),
      findsOneWidget,
    );
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Mo'), findsOneWidget);
    expect(find.text('Su'), findsOneWidget);
    // Time slot section
    expect(find.byKey(const Key('service-time-slot-section')), findsOneWidget);
    expect(find.text('Time slot'), findsOneWidget);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Hide booked times'), findsOneWidget);
    // Sticky bar
    expect(find.byKey(const Key('service-selected-visit-bar')), findsOneWidget);
    expect(find.text('Selected visit'), findsOneWidget);
    expect(find.text('Pick a time'), findsOneWidget); // no time selected yet

    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('confirm-service-booking')),
    );
    expect(confirm.onPressed, isNull); // disabled until valid time

    // No layout overflow exception.
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting an available slot enables Confirm + updates visit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = CondoService(
      id: 1,
      name: 'Deep clean',
      availableDates: <ServiceAvailableDate>[
        ServiceAvailableDate(
          date: _day,
          sourceDate: _day,
          slots: <ServiceTimeSlot>[_slot(1, '09:00')],
        ),
      ],
    );
    final controller = CondoServiceController(
      CondoServiceUseCases(_Repo(service)),
    );
    Get.testMode = true;
    Get.reset();
    Get.put<CondoServiceController>(controller);
    controller.initSchedulingForService(service);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(420, 1200),
        builder: (context, _) =>
            GetMaterialApp(home: const ServiceRequestPage()),
      ),
    );
    await tester.pumpAndSettle();

    controller.onDateSelected(ServiceScheduling.parseDateKey(_day)!);
    controller.selectSlot(controller.selectedDateSlots.first);
    await tester.pumpAndSettle();

    expect(find.text('Pick a time'), findsNothing);
    expect(find.textContaining('09:00 AM'), findsWidgets);
    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('confirm-service-booking')),
    );
    expect(confirm.onPressed, isNotNull); // enabled
    expect(tester.takeException(), isNull);
  });
}
