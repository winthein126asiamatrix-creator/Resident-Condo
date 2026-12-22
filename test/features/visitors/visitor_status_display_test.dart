import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_display_status.dart';

VisitorSummary visitor({
  String state = 'submitted',
  DateTime? visitFrom,
  DateTime? visitTo,
}) {
  return VisitorSummary(
    id: 7,
    name: 'Aung Aung',
    stateValue: state,
    visitFrom: visitFrom,
    visitTo: visitTo,
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 22, 3, 30); // 10:00 Asia/Yangon
  final later = DateTime.utc(2026, 12, 22, 5); // 11:30 Asia/Yangon
  final before = DateTime.utc(2026, 12, 22, 2); // 08:30 Asia/Yangon
  final past = DateTime.utc(2026, 12, 22, 1); // 07:30 Asia/Yangon

  VisitorDisplayStatus resolve(
    VisitorSummary value, {
    DateTime? at,
    DateTime? checkIn,
    DateTime? checkOut,
    bool hasEvidence = true,
  }) {
    return VisitorDisplayStatus.resolve(
      value,
      now: at ?? now,
      checkIn: checkIn,
      checkOut: checkOut,
      hasCheckInOutEvidence: hasEvidence,
    );
  }

  test('upcoming: visit has not started and no check-in exists', () {
    final status = resolve(
      visitor(visitFrom: later, visitTo: later.add(const Duration(hours: 2))),
    );

    expect(status.kind, VisitorDisplayStatusKind.upcoming);
    expect(status.label, 'Upcoming');
  });

  test('submitted before departure has no badge', () {
    final status = resolve(
      visitor(visitFrom: before, visitTo: later),
    );

    expect(status.showBadge, isFalse);
    expect(status.rawState, 'submitted');
  });

  test('checked in before departure', () {
    final status = resolve(
      visitor(visitFrom: before, visitTo: later),
      checkIn: before,
    );

    expect(status.kind, VisitorDisplayStatusKind.checkedIn);
    expect(status.label, 'Checked in');
  });

  test('checked in after departure without check-out is Overdue', () {
    final status = resolve(
      visitor(visitTo: past),
      checkIn: past.subtract(const Duration(hours: 2)),
    );

    expect(status.kind, VisitorDisplayStatusKind.overdue);
    expect(status.label, 'Overdue');
  });

  test('never checked in after departure is Expired', () {
    final status = resolve(visitor(visitTo: past));

    expect(status.kind, VisitorDisplayStatusKind.expired);
    expect(status.label, 'Expired');
  });

  test('check-out evidence wins before and after departure', () {
    final checkedOut = resolve(
      visitor(visitTo: past),
      checkIn: past.subtract(const Duration(hours: 2)),
      checkOut: past,
    );

    expect(checkedOut.kind, VisitorDisplayStatusKind.checkedOut);
    expect(checkedOut.label, 'Checked out');
  });

  test('a check-out timestamp alone is conclusive', () {
    final status = resolve(
      visitor(visitTo: past),
      checkOut: past,
      hasEvidence: false,
    );

    expect(status.kind, VisitorDisplayStatusKind.checkedOut);
    expect(status.label, 'Checked out');
  });

  test('cancelled stays cancelled even after departure', () {
    final status = resolve(
      visitor(state: 'cancelled', visitTo: past),
    );

    expect(status.kind, VisitorDisplayStatusKind.cancelled);
    expect(status.label, 'Cancelled');
  });

  test('unknown states stay raw and are never relabelled', () {
    final status = resolve(
      visitor(state: 'new', visitTo: past),
      checkIn: past,
    );

    expect(status.kind, VisitorDisplayStatusKind.other);
    expect(status.label, 'New');
    expect(status.rawState, 'new');
  });

  test('draft stays draft', () {
    final status = resolve(visitor(state: 'draft'), hasEvidence: false);

    expect(status.label, 'Draft');
  });

  test('an empty state reads Unknown', () {
    final status = resolve(visitor(state: ''), hasEvidence: false);

    expect(status.label, 'Unknown');
  });

  test('the list without completion evidence never claims Expired', () {
    final status = resolve(
      visitor(visitTo: past),
      hasEvidence: false,
    );

    expect(status.kind, VisitorDisplayStatusKind.hidden);
    expect(status.showBadge, isFalse);
  });

  test('a missing departure does not expire a submitted record', () {
    final status = resolve(visitor(visitTo: null));

    expect(status.showBadge, isFalse);
  });

  test('the expiry boundary follows the Asia/Yangon clock', () {
    // 17:30 UTC is exactly midnight in Asia/Yangon on Dec 23.
    final visitTo = DateTime.utc(2026, 12, 22, 17, 30);
    final subject = visitor(visitTo: visitTo);

    expect(
      resolve(subject, at: DateTime.utc(2026, 12, 22, 17, 29)).label,
      isNull,
    );
    expect(
      resolve(subject, at: DateTime.utc(2026, 12, 22, 17, 30)).label,
      isNull,
    );
    expect(
      resolve(subject, at: DateTime.utc(2026, 12, 22, 17, 31)).label,
      'Expired',
    );
  });
}
