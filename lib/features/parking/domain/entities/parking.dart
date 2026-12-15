/// Resident-facing parking models.
///
/// Vehicles and slots are deliberately independent: a vehicle is never tied
/// to one slot, so every registered vehicle can use every assigned slot.
library;

enum ParkingSlotStatus { occupied, available, reserved }

extension ParkingSlotStatusLabel on ParkingSlotStatus {
  String get label => switch (this) {
    ParkingSlotStatus.occupied => 'Occupied',
    ParkingSlotStatus.available => 'Available',
    ParkingSlotStatus.reserved => 'Reserved',
  };
}

/// A bay assigned to the resident by condominium management.
class ParkingSlot {
  const ParkingSlot({
    required this.id,
    required this.number,
    required this.location,
    required this.status,
    this.note = '',
  });

  final String id;
  final String number;
  final String location;
  final ParkingSlotStatus status;
  final String note;
}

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
    final today = VisitorParkingRules.dateOnly(now ?? DateTime.now());
    if (VisitorParkingRules.dateOnly(preferredStartDate).isBefore(today)) {
      return 'The preferred start date cannot be in the past.';
    }
    return null;
  }
}

enum ResidentVehicleType { car, motorcycle, van }

extension ResidentVehicleTypeLabel on ResidentVehicleType {
  String get label => switch (this) {
    ResidentVehicleType.car => 'Car',
    ResidentVehicleType.motorcycle => 'Motorcycle',
    ResidentVehicleType.van => 'Van',
  };
}

/// A vehicle registered to the resident by management.
///
/// Intentionally carries no slot reference: any vehicle may use any assigned
/// slot.
class ResidentVehicle {
  const ResidentVehicle({
    required this.id,
    required this.type,
    required this.brand,
    required this.model,
    required this.color,
    required this.licensePlate,
    this.year = '',
    this.isPrimary = false,
  });

  final String id;
  final ResidentVehicleType type;
  final String brand;
  final String model;
  final String color;
  final String licensePlate;
  final String year;
  final bool isPrimary;

  String get displayName => '$brand $model'.trim();
}

/// Guest vehicle parking lifecycle.
///
/// Current implemented flow: a request starts [pending], management approves
/// it and assigns a slot, and the resident can cancel pending or approved
/// requests.
///
/// Agreed future flow (not implemented yet): instant availability-based
/// reservation. If a bay is available the reservation is confirmed and a slot
/// assigned immediately; if not, no reservation is created. Normal guest
/// reservations have no pending/rejected approval stage, and admin handles
/// check-in and check-out. This is deliberately separate from the additional
/// parking slot approval workflow.
enum VisitorRequestStatus {
  pending,
  approved,
  active,
  completed,
  cancelled,
  rejected,
  expired,
}

extension VisitorRequestStatusLabel on VisitorRequestStatus {
  String get label => switch (this) {
    VisitorRequestStatus.pending => 'Pending',
    VisitorRequestStatus.approved => 'Approved',
    VisitorRequestStatus.active => 'Active',
    VisitorRequestStatus.completed => 'Completed',
    VisitorRequestStatus.cancelled => 'Cancelled',
    VisitorRequestStatus.rejected => 'Rejected',
    VisitorRequestStatus.expired => 'Expired',
  };

  /// Only pending and approved requests may be cancelled by the resident.
  bool get isCancellable =>
      this == VisitorRequestStatus.pending ||
      this == VisitorRequestStatus.approved;
}

/// Tabs used by the Requests section.
enum ParkingRequestFilter { upcoming, active, history }

extension ParkingRequestFilterLabel on ParkingRequestFilter {
  String get label => switch (this) {
    ParkingRequestFilter.upcoming => 'Upcoming',
    ParkingRequestFilter.active => 'Active',
    ParkingRequestFilter.history => 'History',
  };

  bool matches(VisitorRequestStatus status) => switch (this) {
    ParkingRequestFilter.upcoming =>
      status == VisitorRequestStatus.pending ||
          status == VisitorRequestStatus.approved,
    ParkingRequestFilter.active => status == VisitorRequestStatus.active,
    ParkingRequestFilter.history =>
      status == VisitorRequestStatus.completed ||
          status == VisitorRequestStatus.cancelled ||
          status == VisitorRequestStatus.rejected ||
          status == VisitorRequestStatus.expired,
  };
}

enum ParkingSection { myParking, visitor, requests }

extension ParkingSectionLabel on ParkingSection {
  String get label => switch (this) {
    ParkingSection.myParking => 'My Parking',
    ParkingSection.visitor => 'Guests',
    ParkingSection.requests => 'Requests',
  };
}

/// A visitor parking request. Visitor vehicles live only here; they are never
/// added to the resident's vehicle list.
class VisitorParkingRequest {
  const VisitorParkingRequest({
    required this.id,
    required this.visitorName,
    required this.phone,
    required this.vehicleType,
    required this.brandModel,
    required this.color,
    required this.licensePlate,
    required this.visitDate,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.requestedOn,
    this.purpose = '',
    this.assignedSlot,
  });

  final String id;
  final String visitorName;
  final String phone;
  final ResidentVehicleType vehicleType;
  final String brandModel;
  final String color;
  final String licensePlate;

  /// Date-only visit date.
  final DateTime visitDate;

  /// `HH:mm` in the device's local time.
  final String startTime;
  final String endTime;
  final String purpose;
  final VisitorRequestStatus status;

  /// Filled by management/demo data only; residents never pick it.
  final String? assignedSlot;
  final DateTime requestedOn;

  VisitorParkingRequest copyWith({VisitorRequestStatus? status}) {
    return VisitorParkingRequest(
      id: id,
      visitorName: visitorName,
      phone: phone,
      vehicleType: vehicleType,
      brandModel: brandModel,
      color: color,
      licensePlate: licensePlate,
      visitDate: visitDate,
      startTime: startTime,
      endTime: endTime,
      purpose: purpose,
      status: status ?? this.status,
      assignedSlot: assignedSlot,
      requestedOn: requestedOn,
    );
  }
}

/// Validation shared by the visitor form and the controller so date and time
/// comparisons are always done the same way.
abstract final class VisitorParkingRules {
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Strict `HH:mm` (or `H:mm`) minutes-of-day, or null when invalid.
  static int? minutesOfDay(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour > 23 || minute > 59) {
      return null;
    }
    return hour * 60 + minute;
  }

  /// Returns the first validation error, or null when the request is valid.
  ///
  /// [now] is injectable so tests can pin the current date and time.
  static String? validate({
    required String visitorName,
    required String phone,
    required String brandModel,
    required String color,
    required String licensePlate,
    required DateTime? visitDate,
    required String startTime,
    required String endTime,
    DateTime? now,
  }) {
    if (visitorName.trim().isEmpty) {
      return 'Enter the guest name.';
    }
    if (phone.trim().isEmpty) {
      return 'Enter the phone number.';
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 6) {
      return 'Enter a valid phone number.';
    }
    if (brandModel.trim().isEmpty) {
      return 'Enter the vehicle brand and model.';
    }
    if (color.trim().isEmpty) {
      return 'Enter the vehicle color.';
    }
    if (licensePlate.trim().isEmpty) {
      return 'Enter the license plate.';
    }
    if (visitDate == null) {
      return 'Choose the visit date.';
    }

    final current = now ?? DateTime.now();
    final today = dateOnly(current);
    final day = dateOnly(visitDate);
    if (day.isBefore(today)) {
      return 'The visit date cannot be in the past.';
    }

    final start = minutesOfDay(startTime);
    if (start == null) {
      return 'Choose the start time.';
    }
    final end = minutesOfDay(endTime);
    if (end == null) {
      return 'Choose the end time.';
    }
    if (end <= start) {
      return 'The end time must be after the start time.';
    }
    if (day.isAtSameMomentAs(today)) {
      final nowMinutes = current.hour * 60 + current.minute;
      if (start <= nowMinutes) {
        return 'The start time must be later than the current time.';
      }
    }
    return null;
  }
}
