import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_request.dart';

import 'support/parking_test_support.dart';

void main() {
  test('parses a list response with multiple items and pagination', () {
    final response = GuestParkingRequestsResponse.parse(
      guestRequestsJson(
        items: [
          guestRequestJson(id: 21),
          guestRequestJson(id: 22, slot: 'P-02', state: 'pending'),
        ],
        page: 2,
        limit: 10,
        total: 12,
      ),
    );

    expect(response.items.length, 2);
    expect(response.items.first.id, 21);
    expect(response.items.last.id, 22);
    expect(response.items.last.slot, 'P-02');
    expect(response.page, 2);
    expect(response.limit, 10);
    expect(response.total, 12);
  });

  test('maps the four backend states and keeps the raw value', () {
    const expected = {
      'pending': GuestParkingRequestState.pending,
      'confirm': GuestParkingRequestState.confirm,
      'rejected': GuestParkingRequestState.rejected,
      'cancel': GuestParkingRequestState.cancel,
    };

    for (final entry in expected.entries) {
      final item = GuestParkingRequestSummary.fromJson(
        guestRequestJson(state: entry.key),
      );
      expect(item.state, entry.value);
      expect(item.stateValue, entry.key);
    }
  });

  test('state labels are display-only', () {
    expect(GuestParkingRequestState.pending.label, 'Pending');
    expect(GuestParkingRequestState.confirm.label, 'Confirmed');
    expect(GuestParkingRequestState.rejected.label, 'Rejected');
    expect(GuestParkingRequestState.cancel.label, 'Cancelled');
    expect(GuestParkingRequestState.unknown.label, 'Unknown');
  });

  test('unknown states stay unknown, never confirmed', () {
    final item = GuestParkingRequestSummary.fromJson(
      guestRequestJson(state: 'expired'),
    );

    expect(item.state, GuestParkingRequestState.unknown);
    expect(item.state, isNot(GuestParkingRequestState.confirm));
    expect(item.stateValue, 'expired');
    expect(item.state.isActive, isFalse);
  });

  test('parses nullable check-in, check-out and pass_url', () {
    final pending = GuestParkingRequestSummary.fromJson(guestRequestJson());
    expect(pending.checkIn, isNull);
    expect(pending.checkOut, isNull);
    expect(pending.passUrl, 'https://example.com/pass/21');

    final checked = GuestParkingRequestSummary.fromJson(
      guestRequestJson(
        checkIn: '2026-12-16T09:10:00Z',
        checkOut: '2026-12-16T12:40:00Z',
        passUrl: null,
      ),
    );
    expect(checked.checkIn, DateTime.utc(2026, 12, 16, 9, 10));
    expect(checked.checkOut, DateTime.utc(2026, 12, 16, 12, 40));
    expect(checked.passUrl, isNull);
  });

  test('visit instants are UTC', () {
    final item = GuestParkingRequestSummary.fromJson(guestRequestJson());

    expect(item.visitFrom, DateTime.utc(2026, 12, 16, 9));
    expect(item.visitTo, DateTime.utc(2026, 12, 16, 13));
    expect(item.visitFrom!.isUtc, isTrue);
  });

  test('a missing id is rejected instead of fabricated', () {
    final json = guestRequestJson()..remove('id');

    expect(
      () => GuestParkingRequestSummary.fromJson(json),
      throwsFormatException,
    );
  });

  test('missing pagination fields are rejected', () {
    for (final field in ['items', 'page', 'limit', 'total']) {
      final json = guestRequestsJson()..remove(field);
      expect(
        () => GuestParkingRequestsResponse.parse(json),
        throwsFormatException,
        reason: field,
      );
    }
  });

  test('parses the details response with a posted balance', () {
    final details = GuestParkingRequestDetails.fromJson(
      guestRequestDetailsJson(balance: 25.5),
    );

    expect(details.id, 21);
    expect(details.hostUnit, 'Tower A - 1001');
    expect(details.hostResident, 'Alex Johnson');
    expect(details.location, 'Basement 1');
    expect(details.zone, 'Resident Zone A');
    expect(details.durationHours, 4);
    expect(details.computedAmount, 10.0);
    expect(details.amountPaid, 0.0);
    expect(details.balance, 25.5);
    expect(details.createdAt, DateTime.utc(2026, 12, 15, 10));
  });

  test('a nullable balance stays null when the invoice is not posted', () {
    final details = GuestParkingRequestDetails.fromJson(
      guestRequestDetailsJson(),
    );

    expect(details.balance, isNull);
    expect(details.balance, isNot(0));
  });

  test('details inherit the summary fields', () {
    final details = GuestParkingRequestDetails.fromJson(
      guestRequestDetailsJson(),
    );

    expect(details.visitorName, 'Aung Aung');
    expect(details.plateNumber, 'YGN-1234');
    expect(details.state, GuestParkingRequestState.confirm);
  });
}
