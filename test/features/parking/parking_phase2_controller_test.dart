import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/files/pdf_file_saver.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking_slot.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';

import 'support/parking_test_support.dart';

class FakePdfFileSaver extends PdfFileSaver {
  FakePdfFileSaver();

  final List<({Uint8List bytes, String fileName})> saves = [];
  PdfSaveResult result = const PdfSaveResult(
    fileName: 'saved.pdf',
    location: 'memory/saved.pdf',
  );
  Object? error;

  @override
  Future<PdfSaveResult> save({
    required Uint8List bytes,
    required String fileName,
  }) async {
    saves.add((bytes: bytes, fileName: fileName));
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

ParkingController buildController(
  FakeParkingRemoteDataSource remote, {
  FakePdfFileSaver? saver,
}) {
  return ParkingController(
    ParkingUseCases(
      ParkingRepositoryImpl(
        ParkingLocalDataSource(
          guestParkingReservations: const [],
          slotRequests: const [],
        ),
        remote,
      ),
    ),
    pdfFileSaver: saver,
  );
}

void main() {
  group('available slots and slot selection', () {
    test('loads slots for a request', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = AvailableSlotsResponse(
          requestId: 21,
          items: [
            ParkingSlot.fromJson({
              'id': 9,
              'code': 'B1-V-003',
              'location': {'id': 1, 'name': 'Basement 1'},
              'zone': {'id': 2, 'name': 'Visitor Zone A'},
            }),
          ],
          page: 1,
          limit: 20,
          total: 1,
        );
      final controller = buildController(remote);

      await controller.loadAvailableSlots(SlotQuery.forRequest(21));

      expect(remote.slotsCalls, 1);
      expect(controller.availableSlots.single.id, 9);
      expect(controller.availableSlots.single.code, 'B1-V-003');
      expect(controller.availableSlotsRequestId.value, 21);
      expect(controller.availableSlotsError.value, isNull);
    });

    test('dates mode sends the window and pagination reuses it', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = const AvailableSlotsResponse(
          items: [],
          page: 1,
          limit: 20,
          total: 2,
        );
      final controller = buildController(remote);
      final query = SlotQuery.forDates(
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
      );

      await controller.loadAvailableSlots(query);
      await controller.loadMoreAvailableSlots();

      expect(remote.slotQueries.length, 2);
      expect(remote.slotQueries.first, query);
      expect(remote.slotQueries.last, query);
    });

    test('a stale dates response is ignored', () async {
      final remote = FakeParkingRemoteDataSource()..holdSlots = true;
      final controller = buildController(remote);
      final first = SlotQuery.forDates(
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 10),
      );
      final second = SlotQuery.forDates(
        visitFrom: DateTime.utc(2026, 12, 18, 11),
        visitTo: DateTime.utc(2026, 12, 18, 12),
      );

      final firstLoad = controller.loadAvailableSlots(first);
      await pumpEventQueue();
      final secondLoad = controller.loadAvailableSlots(second);
      await pumpEventQueue();
      expect(remote.pendingSlotCalls.length, 2);

      // The newer response arrives first.
      remote.pendingSlotCalls[1].complete(
        AvailableSlotsResponse(
          items: [
            ParkingSlot.fromJson({'id': 9, 'code': 'NEW-SLOT'}),
          ],
          page: 1,
          limit: 20,
          total: 1,
        ),
      );
      await secondLoad;
      expect(controller.availableSlots.single.id, 9);

      // The older response arrives late and must be ignored.
      remote.pendingSlotCalls[0].complete(
        AvailableSlotsResponse(
          items: [
            ParkingSlot.fromJson({'id': 1, 'code': 'OLD-SLOT'}),
          ],
          page: 1,
          limit: 20,
          total: 1,
        ),
      );
      await firstLoad;
      expect(controller.availableSlots.single.id, 9);
      expect(controller.availableSlots.single.code, 'NEW-SLOT');
    });

    test('slot selection sends the integer slot id and an idempotency key', () async {
      final remote = FakeParkingRemoteDataSource();
      final controller = buildController(remote);

      await controller.selectParkingSlot(slotId: 9, requestId: 21);

      expect(remote.slotSelectionCalls, 1);
      expect(remote.slotBodies.single, {'slot_id': 9, 'request_id': 21});
      expect(remote.idempotencyKeys.single, matches(RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      )));
      expect(controller.selectedSlotId.value, 9);
    });

    test('a 409 refreshes the slot list before a retry', () async {
      final remote = FakeParkingRemoteDataSource()
        ..slotSelectionError = const ApiException(
          'SLOT_TAKEN',
          kind: ApiFailureKind.server,
          statusCode: 409,
        );
      final controller = buildController(remote);

      await controller.selectParkingSlot(slotId: 9, requestId: 21);

      // One refresh triggered after the conflict.
      expect(remote.slotsCalls, 1);
      expect(controller.slotSelectionError.value, 'SLOT_TAKEN');
    });

    test('duplicate slot submissions are ignored while one runs', () async {
      final remote = FakeParkingRemoteDataSource();
      final controller = buildController(remote);

      final first = controller.selectParkingSlot(slotId: 9);
      final second = controller.selectParkingSlot(slotId: 9);
      await Future.wait([first, second]);

      expect(remote.slotSelectionCalls, 1);
    });
  });

  group('request cancellation', () {
    test('cancels by request id with the optional reason', () async {
      final remote = FakeParkingRemoteDataSource();
      final controller = buildController(remote);

      final updated = await controller.cancelParkingRequest(
        21,
        reason: 'Plans changed',
      );

      expect(updated, isNotNull);
      expect(remote.cancelledRequestIds, [21]);
      expect(remote.cancelReasons, ['Plans changed']);
      expect(remote.listCalls, 1); // list refreshed
      expect(remote.detailCalls, 1); // detail refreshed
    });

    test('a NOT_CANCELLABLE error is surfaced', () async {
      final remote = FakeParkingRemoteDataSource()
        ..requestCancelError = const ApiException(
          'The request cannot be cancelled.',
          kind: ApiFailureKind.server,
          statusCode: 409,
        );
      final controller = buildController(remote);

      final updated = await controller.cancelParkingRequest(21);

      expect(updated, isNull);
      expect(
        controller.requestCancelError.value,
        'The request cannot be cancelled.',
      );
    });
  });

  group('receipt download and PDF validation', () {
    test('saves a valid receipt PDF using Content-Disposition', () async {
      final saver = FakePdfFileSaver();
      final remote = FakeParkingRemoteDataSource();
      final controller = buildController(remote, saver: saver);

      await controller.downloadParkingReceipt(21);

      expect(remote.receiptRequestIds, [21]);
      expect(saver.saves.single.fileName, 'Visitor-Pass-VIS-7.pdf');
    });

    test('rejects a response without the %PDF signature', () async {
      final saver = FakePdfFileSaver();
      final remote = FakeParkingRemoteDataSource()
        ..binaryResponse = ApiBinaryResponse(
          bytes: Uint8List.fromList(utf8.encode('{"not": "a pdf"}')),
          contentType: 'application/json',
        );
      final controller = buildController(remote, saver: saver);

      final saved = await controller.downloadParkingReceipt(21);

      expect(saved, isNull);
      expect(saver.saves, isEmpty);
      expect(controller.receiptError.value, isNotNull);
    });

    test('falls back to a safe file name without a header', () async {
      final saver = FakePdfFileSaver();
      final remote = FakeParkingRemoteDataSource()
        ..binaryResponse = ApiBinaryResponse(
          bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 receipt')),
          contentType: 'application/pdf',
        );
      final controller = buildController(remote, saver: saver);

      await controller.downloadParkingReceipt(21);

      expect(saver.saves.single.fileName, 'Parking-Receipt-21.pdf');
    });
  });
}
