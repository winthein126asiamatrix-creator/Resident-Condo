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


enum ParkingSlotRequestStatus {
  pending,
  approved,
  rejected,
  active;

  factory ParkingSlotRequestStatus.fromJson(String value) {
    return ParkingSlotRequestStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => ParkingSlotRequestStatus.pending,
    );
  }

  String toJson() => name;
}

extension ParkingSlotRequestStatusLabel on ParkingSlotRequestStatus {
  String get label => switch (this) {
    ParkingSlotRequestStatus.pending => 'Pending',
    ParkingSlotRequestStatus.approved => 'Approved',
    ParkingSlotRequestStatus.rejected => 'Rejected',
    ParkingSlotRequestStatus.active => 'Active',
  };

  /// Only an approved request adds to the resident's entitlement.
  bool get addsToEntitlement => this == ParkingSlotRequestStatus.approved;
}


/// A resident's request for parking beyond their current entitlement.
///
/// Pending and rejected requests never change the assigned slots: management
/// approves first, and only then does the entitlement grow.

class ParkingSlotRequestsResponse {
  const ParkingSlotRequestsResponse({
    required this.requests,
  });

  final List<ParkingSlotRequest> requests;

  static ParkingSlotRequestsResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid parking requests response.');
    }
    return ParkingSlotRequestsResponse.fromJson(
      Map<String, dynamic>.from(json),
    );
  }

  factory ParkingSlotRequestsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return ParkingSlotRequestsResponse(
      requests: (json['data'] as List<dynamic>)
          .map(
            (item) => ParkingSlotRequest.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}





class ParkingSlotRequest {
  const ParkingSlotRequest({
    required this.id,
    required this.name,
    required this.status,
    required this.slotId,
    required this.slotName,
    required this.startDate,
    required this.endDate,
    required this.durationMonths,
    required this.monthlyFee,
    required this.requestedDate,
    this.note = '',
  });

  final int id;
  final String name;
  final ParkingSlotRequestStatus status;
  final int slotId;
  final String slotName;
  final DateTime startDate;
  final DateTime endDate;
  final int durationMonths;
  final double monthlyFee;
  final DateTime requestedDate;
  final String note;

  factory ParkingSlotRequest.fromJson(Map<String, dynamic> json) {
    return ParkingSlotRequest(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      status: ParkingSlotRequestStatus.fromJson(
        json['state'] as String,
      ),
      slotId: (json['slot_id'] as num).toInt(),
      slotName: json['slot_name'] as String,
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      durationMonths: (json['duration_months'] as num).toInt(),
      monthlyFee: (json['monthly_fee'] as num).toDouble(),
      requestedDate: DateTime.parse(
        json['requested_date'] as String,
      ),
      note: json['note'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'state': status.toJson(),
      'slot_id': slotId,
      'slot_name': slotName,
      'start_date': _formatDate(startDate),
      'end_date': _formatDate(endDate),
      'duration_months': durationMonths,
      'monthly_fee': monthlyFee,
      'requested_date': requestedDate.toIso8601String(),
      'note': note,
    };
  }

  static String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}


/// Validation shared by the slot request sheet and the local data source.
abstract final class SlotRequestRules {
  static const int maxSlotsPerRequest = 5;

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String? validate({
    required int durationMonths,
    required DateTime? preferredStartDate,
    DateTime? now,
  }) {
    if (durationMonths < 1) {
      return 'Request at least one additional slot.';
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
