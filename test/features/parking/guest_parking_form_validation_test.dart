import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_form_widgets.dart';

ParkingAvailabilityEntry entry({
  bool isAvailable = true,
  String? unavailableReason,
}) {
  return ParkingAvailabilityEntry(
    space: const ParkingSpace(
      id: 'space-1',
      slot: 'B2-125',
      level: 'Basement 2',
      type: ParkingSpaceType.guest,
      status: ParkingStatus.available,
      monthlyFee: 0,
      vehicle: '',
      licensePlate: '',
      assignedTo: '',
      isGuestBookable: true,
    ),
    isAvailable: isAvailable,
    unavailableReason: unavailableReason,
  );
}

void main() {
  group('formatParkingDuration', () {
    test('formats minutes, hours and days', () {
      expect(formatParkingDuration(const Duration(minutes: 45)), '45 min');
      expect(formatParkingDuration(const Duration(hours: 2)), '2 h');
      expect(
        formatParkingDuration(const Duration(hours: 2, minutes: 30)),
        '2 h 30 min',
      );
      expect(formatParkingDuration(const Duration(days: 1)), '1 d');
      expect(
        formatParkingDuration(const Duration(days: 1, hours: 4)),
        '1 d 4 h',
      );
    });

    test('cross-midnight spans are just the absolute difference', () {
      final arrival = DateTime.utc(2026, 9, 26, 22);
      final departure = DateTime.utc(2026, 9, 27, 2);
      expect(formatParkingDuration(departure.difference(arrival)), '4 h');
    });

    test('month and year boundaries are handled by DateTime arithmetic', () {
      final arrival = DateTime.utc(2026, 12, 31, 23);
      final departure = DateTime.utc(2027, 1, 1, 1);
      expect(formatParkingDuration(departure.difference(arrival)), '2 h');
    });

    test('negative durations render empty', () {
      expect(formatParkingDuration(const Duration(hours: -1)), '');
    });
  });

  group('isValidParkingSchedule', () {
    test('requires both ends', () {
      expect(isValidParkingSchedule(null, DateTime.utc(2026)), isFalse);
      expect(isValidParkingSchedule(DateTime.utc(2026), null), isFalse);
    });

    test('requires departure strictly after arrival', () {
      final start = DateTime.utc(2026, 9, 26, 10);
      expect(isValidParkingSchedule(start, start), isFalse);
      expect(
        isValidParkingSchedule(start, start.subtract(const Duration(hours: 1))),
        isFalse,
      );
      expect(
        isValidParkingSchedule(start, start.add(const Duration(hours: 1))),
        isTrue,
      );
    });

    test('adjacent and cross-midnight ranges are valid', () {
      final arrival = DateTime.utc(2026, 9, 26, 22);
      final departure = DateTime.utc(2026, 9, 27, 2);
      expect(isValidParkingSchedule(arrival, departure), isTrue);
    });
  });

  group('formatParkingDateTime', () {
    test('formats an instant in the condo timezone (Asia/Yangon)', () {
      expect(
        formatParkingDateTime(DateTime.utc(2026, 9, 26, 14, 5)),
        'Sep 26, 2026 · 8:35 PM',
      );
      expect(
        formatParkingDateTime(DateTime.utc(2026, 1, 1, 0, 0)),
        'Jan 1, 2026 · 6:30 AM',
      );
    });

    test('a midnight crossing shows the next local date', () {
      // Spec example: 18:00Z is 00:30 the next day in Yangon.
      expect(
        formatParkingDateTime(DateTime.utc(2026, 12, 17, 18, 0)),
        'Dec 18, 2026 · 12:30 AM',
      );
    });
  });

  group('parkingSpotStatus', () {
    test('maps the availability service reasons to resident labels', () {
      expect(parkingSpotStatus(entry()).label, 'Available');
      expect(
        parkingSpotStatus(
          entry(isAvailable: false, unavailableReason: 'reserved'),
        ).label,
        'Reserved',
      );
      expect(
        parkingSpotStatus(
          entry(isAvailable: false, unavailableReason: 'occupied'),
        ).label,
        'Occupied',
      );
      expect(
        parkingSpotStatus(
          entry(isAvailable: false, unavailableReason: 'blocked'),
        ).label,
        'Blocked',
      );
      expect(
        parkingSpotStatus(
          entry(isAvailable: false, unavailableReason: 'inactive'),
        ).label,
        'Inactive',
      );
      expect(
        parkingSpotStatus(
          entry(isAvailable: false, unavailableReason: 'not guest-bookable'),
        ).label,
        'Unavailable',
      );
    });
  });
}
