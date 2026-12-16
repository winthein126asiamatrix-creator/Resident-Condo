import 'package:flutter_test/flutter_test.dart';
import 'package:test/features/parking/domain/entities/parking.dart';

void main() {
  final now = DateTime(2026, 9, 25, 10, 30);

  test('rejects zero requested slots', () {
    expect(
      SlotRequestRules.validate(
        requestedSlots: 0,
        preferredStartDate: now,
        now: now,
      ),
      'Request at least one additional slot.',
    );
  });

  test('rejects more than the maximum per request', () {
    expect(
      SlotRequestRules.validate(
        requestedSlots: SlotRequestRules.maxSlotsPerRequest + 1,
        preferredStartDate: now,
        now: now,
      ),
      contains('up to ${SlotRequestRules.maxSlotsPerRequest} slots'),
    );
  });

  test('requires a preferred start date', () {
    expect(
      SlotRequestRules.validate(
        requestedSlots: 1,
        preferredStartDate: null,
        now: now,
      ),
      'Choose the preferred start date.',
    );
  });

  test('rejects a preferred start date in the past', () {
    expect(
      SlotRequestRules.validate(
        requestedSlots: 1,
        preferredStartDate: now.subtract(const Duration(days: 1)),
        now: now,
      ),
      'The preferred start date cannot be in the past.',
    );
  });

  test('accepts a valid request', () {
    expect(
      SlotRequestRules.validate(
        requestedSlots: 2,
        preferredStartDate: now,
        now: now,
      ),
      isNull,
    );
  });

  test('only approved status adds to the entitlement', () {
    expect(ParkingSlotRequestStatus.approved.addsToEntitlement, isTrue);
    expect(ParkingSlotRequestStatus.pending.addsToEntitlement, isFalse);
    expect(ParkingSlotRequestStatus.rejected.addsToEntitlement, isFalse);
  });
}
