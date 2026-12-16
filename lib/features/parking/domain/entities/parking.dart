import 'package:get/get.dart';

enum ParkingSpaceType { allocated, tenant, guest, visitor }

extension ParkingSpaceTypeLabel on ParkingSpaceType {
  String get label {
    switch (this) {
      case ParkingSpaceType.allocated:
        return 'parkingSpaceTypeAllocated'.tr;
      case ParkingSpaceType.tenant:
        return 'parkingSpaceTypeTenant'.tr;
      case ParkingSpaceType.guest:
        return 'parkingSpaceTypeGuest'.tr;
      case ParkingSpaceType.visitor:
        return 'parkingSpaceTypeVisitor'.tr;
    }
  }
}

enum ParkingStatus { occupied, available, reserved, blocked }

extension ParkingStatusLabel on ParkingStatus {
  String get label {
    switch (this) {
      case ParkingStatus.occupied:
        return 'spaceOccupied'.tr;
      case ParkingStatus.available:
        return 'spaceAvailable'.tr;
      case ParkingStatus.reserved:
        return 'spaceReserved'.tr;
      case ParkingStatus.blocked:
        return 'spaceBlocked'.tr;
    }
  }
}

class ParkingSpace {
  const ParkingSpace({
    required this.id,
    required this.slot,
    required this.level,
    required this.type,
    required this.status,
    required this.monthlyFee,
    required this.vehicle,
    required this.licensePlate,
    required this.assignedTo,
    this.notes = '',
    this.isActive = true,
    this.isGuestBookable = false,
  });

  final String id;
  final String slot;
  final String level;
  final ParkingSpaceType type;
  final ParkingStatus status;
  final double monthlyFee;
  final String vehicle;
  final String licensePlate;
  final String assignedTo;
  final String notes;

  /// Management can deactivate a physical spot; inactive spots are never
  /// shown as bookable for guest parking.
  final bool isActive;

  /// Only spots explicitly flagged as guest-bookable may be selected for a
  /// guest vehicle parking registration.
  final bool isGuestBookable;

  ParkingSpace copyWith({
    ParkingStatus? status,
    String? vehicle,
    String? licensePlate,
    bool? isActive,
    bool? isGuestBookable,
  }) {
    return ParkingSpace(
      id: id,
      slot: slot,
      level: level,
      type: type,
      status: status ?? this.status,
      monthlyFee: monthlyFee,
      vehicle: vehicle ?? this.vehicle,
      licensePlate: licensePlate ?? this.licensePlate,
      assignedTo: assignedTo,
      notes: notes,
      isActive: isActive ?? this.isActive,
      isGuestBookable: isGuestBookable ?? this.isGuestBookable,
    );
  }
}

enum ParkingEventType { entry, exit }

extension ParkingEventTypeLabel on ParkingEventType {
  String get label {
    switch (this) {
      case ParkingEventType.entry:
        return 'Entry';
      case ParkingEventType.exit:
        return 'Exit';
    }
  }
}

class ParkingEvent {
  const ParkingEvent({
    required this.id,
    required this.type,
    required this.timestamp,
    required this.plate,
    required this.slot,
  });

  final String id;
  final ParkingEventType type;
  final String timestamp;
  final String plate;
  final String slot;
}

// ---------------------------------------------------------------------------
// Additional Parking Request (separate from Guest Vehicle Parking).
//
// Ported from the phase2 branch. This is a demo/local implementation until the
// backend parking request API is available (`ApiEndPoints.parkingRequests`
// exists but has no remote data source yet).
// ---------------------------------------------------------------------------

/// The kind of bay an additional slot request is for.
enum ParkingType { assigned, covered, openAir, evCharging }

extension ParkingTypeLabel on ParkingType {
  String get label => switch (this) {
    ParkingType.assigned => 'Assigned Parking',
    ParkingType.covered => 'Covered Parking',
    ParkingType.openAir => 'Open Parking',
    ParkingType.evCharging => 'EV Charging',
  };
}

enum ParkingSlotRequestStatus { pending, approved, rejected }

extension ParkingSlotRequestStatusLabel on ParkingSlotRequestStatus {
  String get label => switch (this) {
    ParkingSlotRequestStatus.pending => 'Pending',
    ParkingSlotRequestStatus.approved => 'Approved',
    ParkingSlotRequestStatus.rejected => 'Rejected',
  };

  /// Only an approved request adds to the resident's entitlement.
  bool get addsToEntitlement => this == ParkingSlotRequestStatus.approved;
}

/// A resident's request for parking beyond their current entitlement.
///
/// Pending and rejected requests never change the assigned slots: management
/// approves first, and only then does the entitlement grow.
class ParkingSlotRequest {
  const ParkingSlotRequest({
    required this.id,
    required this.requestedSlots,
    required this.requestDate,
    required this.preferredStartDate,
    required this.reason,
    required this.status,
    required this.parkingType,
    this.notes = '',
  });

  final String id;
  final int requestedSlots;
  final DateTime requestDate;
  final DateTime preferredStartDate;
  final String reason;

  /// Optional extra context the resident typed in the form.
  final String notes;
  final ParkingType parkingType;
  final ParkingSlotRequestStatus status;
}

/// Validation shared by the slot request sheet and the local data source.
abstract final class SlotRequestRules {
  static const int maxSlotsPerRequest = 5;

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String? validate({
    required int requestedSlots,
    required DateTime? preferredStartDate,
    DateTime? now,
  }) {
    if (requestedSlots < 1) {
      return 'Request at least one additional slot.';
    }
    if (requestedSlots > maxSlotsPerRequest) {
      return 'You can request up to $maxSlotsPerRequest slots at a time.';
    }
    if (preferredStartDate == null) {
      return 'Choose the preferred start date.';
    }
    final today = dateOnly(now ?? DateTime.now());
    if (dateOnly(preferredStartDate).isBefore(today)) {
      return 'The preferred start date cannot be in the past.';
    }
    return null;
  }
}
