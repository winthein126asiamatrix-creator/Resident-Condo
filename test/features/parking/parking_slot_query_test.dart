import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/parking_slot.dart';

void main() {
  final from = DateTime.utc(2026, 12, 18, 9);
  final to = DateTime.utc(2026, 12, 18, 12);

  test('request mode sends only request_id', () {
    final query = SlotQuery.forRequest(21).toQueryParameters();

    expect(query, {'request_id': 21});
    expect(query.containsKey('visit_from'), isFalse);
    expect(query.containsKey('visit_to'), isFalse);
  });

  test('dates mode sends the UTC window and no request_id', () {
    final query = SlotQuery.forDates(
      visitFrom: from,
      visitTo: to,
    ).toQueryParameters();

    expect(query, {
      'visit_from': '2026-12-18T09:00:00.000Z',
      'visit_to': '2026-12-18T12:00:00.000Z',
    });
    expect(query.containsKey('request_id'), isFalse);
  });

  test('optional filters are included', () {
    final query = SlotQuery.forDates(
      visitFrom: from,
      visitTo: to,
      locationId: 1,
      zoneId: 2,
      towerId: 3,
    ).toQueryParameters();

    expect(query['location_id'], 1);
    expect(query['zone_id'], 2);
    expect(query['tower_id'], 3);
  });

  test('local DateTimes are converted to UTC exactly once', () {
    final local = DateTime(2026, 12, 18, 9);
    final query = SlotQuery.forDates(
      visitFrom: local,
      visitTo: local.add(const Duration(hours: 2)),
    ).toQueryParameters();

    expect(query['visit_from'], local.toUtc().toIso8601String());
    expect(query['visit_from'], endsWith('Z'));
  });

  test('equal queries compare equal', () {
    expect(
      SlotQuery.forDates(visitFrom: from, visitTo: to),
      SlotQuery.forDates(visitFrom: from, visitTo: to),
    );
    expect(SlotQuery.forRequest(1), isNot(SlotQuery.forRequest(2)));
    expect(SlotQuery.forRequest(1).isRequestMode, isTrue);
    expect(SlotQuery.forDates(visitFrom: from, visitTo: to).isRequestMode, isFalse);
  });
}
