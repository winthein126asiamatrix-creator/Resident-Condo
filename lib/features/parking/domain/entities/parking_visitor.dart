import '../../../visitors/domain/entities/parking_visitor.dart';
import 'guest_parking_request.dart';

/// Visitor records live in the Visitor feature; Parking only re-exports them
/// for its registration response. The dependency is one-way: Parking imports
/// Visitors, never the other way round.
export '../../../visitors/domain/entities/parking_visitor.dart'
    show VisitorSummary, VisitorDetail, VisitorListResponse;

/// Body of `POST /parking/visitors`.
///
/// UTC instants are serialized as ISO-8601; the wall-clock values are resolved
/// to instants by the form through the existing timezone utilities.
class VisitorRegistrationRequest {
  const VisitorRegistrationRequest({
    required this.name,
    this.phone,
    this.email,
    required this.visitFrom,
    required this.visitTo,
    required this.hasVehicle,
    this.plateNumber,
    this.vehicleBrand,
    this.vehicleModel,
    this.vehicleColor,
    this.vehicleTypeCode,
    this.slotId,
    this.note,
  });

  final String name;
  final String? phone;
  final String? email;
  final DateTime visitFrom;
  final DateTime visitTo;
  final bool hasVehicle;
  final String? plateNumber;
  final String? vehicleBrand;
  final String? vehicleModel;
  final String? vehicleColor;

  /// Vehicle type **code** (`4w`, `2w`, …) from `GET /parking/vehicle-types`.
  ///
  /// §8.3 documents `vehicle_type` as the code; §7.2's note about using the
  /// returned id as `vehicle_type_id` is a separate, unconfirmed field.
  final String? vehicleTypeCode;

  /// Optional free slot chosen for the parking request created with the
  /// visitor (from `GET /parking/available-slots`). Only sent with a vehicle.
  final int? slotId;
  final String? note;

  static const int maxNoteLength = 500;

  /// First validation error, or null. [maxVisitHours] comes from the backend
  /// parking response and is only enforced when available.
  String? validate({int? maxVisitHours}) {
    if (name.trim().isEmpty) {
      return 'Visitor name is required.';
    }
    if (!visitTo.isAfter(visitFrom)) {
      return 'Expected departure must be after arrival.';
    }
    if (maxVisitHours != null &&
        visitTo.difference(visitFrom) > Duration(hours: maxVisitHours)) {
      return 'The visit cannot exceed $maxVisitHours hours.';
    }
    if ((plateNumber ?? '').trim().isEmpty) {
      return 'License plate is required when a vehicle is registered.';
    }
    if ((vehicleModel ?? '').trim().isEmpty) {
      return 'Vehicle model is required when a vehicle is registered.';
    }
    if ((note ?? '').length > maxNoteLength) {
      return 'The note cannot exceed $maxNoteLength characters.';
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    final plate = plateNumber?.trim() ?? '';
    return <String, dynamic>{
      'name': name.trim(),
      if ((phone ?? '').trim().isNotEmpty) 'phone': phone!.trim(),
      if ((email ?? '').trim().isNotEmpty) 'email': email!.trim(),
      'visit_from': visitFrom.toUtc().toIso8601String(),
      'visit_to': visitTo.toUtc().toIso8601String(),
      'has_vehicle': hasVehicle,
      if (hasVehicle && plate.isNotEmpty) 'plate_number': plate,
      if ((vehicleBrand ?? '').trim().isNotEmpty)
        'vehicle_brand': vehicleBrand!.trim(),
      if (hasVehicle && (vehicleModel ?? '').trim().isNotEmpty)
        'vehicle_model': vehicleModel!.trim(),
      if ((vehicleColor ?? '').trim().isNotEmpty)
        'vehicle_color': vehicleColor!.trim(),
      if (hasVehicle && (vehicleTypeCode ?? '').trim().isNotEmpty)
        'vehicle_type': vehicleTypeCode!.trim(),
      if (hasVehicle && slotId != null) 'slot_id': slotId,
      if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
    };
  }
}

/// `201` response of `POST /parking/visitors`.
class VisitorRegistrationResponse {
  const VisitorRegistrationResponse({
    required this.visitor,
    this.request,
    this.passUrl,
    this.availableSlotsCount,
    this.nextAction,
    this.estimatedAmount,
    this.isEstimate,
  });

  final VisitorSummary visitor;

  /// Null when the registration had no vehicle.
  ///
  /// The request starts in the backend `new` state and has no assigned slot;
  /// its raw state is preserved by [GuestParkingRequestSummary.stateValue].
  final GuestParkingRequestSummary? request;

  /// Path of the visitor pass PDF, not a public unauthenticated URL.
  final String? passUrl;

  /// Number of free visitor slots during the requested period. A count, not a
  /// list of spots.
  final int? availableSlotsCount;

  /// Raw backend hint, e.g. `select_slot`. Never treated as a UI instruction.
  final String? nextAction;
  final double? estimatedAmount;
  final bool? isEstimate;

  static VisitorRegistrationResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid visitor registration response.');
    }
    return VisitorRegistrationResponse.fromJson(
      Map<String, dynamic>.from(json),
    );
  }

  factory VisitorRegistrationResponse.fromJson(Map<String, dynamic> json) {
    final visitorJson = json['visitor'];
    if (visitorJson is! Map) {
      throw const FormatException(
        'Visitor registration response is missing the visitor.',
      );
    }
    final requestJson = json['request'];
    return VisitorRegistrationResponse(
      visitor: VisitorSummary.fromJson(
        Map<String, dynamic>.from(visitorJson),
      ),
      request: requestJson is Map
          ? GuestParkingRequestSummary.fromJson(
              Map<String, dynamic>.from(requestJson),
            )
          : null,
      passUrl: _nullableString(json['pass_url']),
      availableSlotsCount: _nullableInt(json['available_slots_count']),
      nextAction: _nullableString(json['next_action']),
      estimatedAmount: _nullableDouble(json['estimated_amount']),
      isEstimate: json['is_estimate'] is bool
          ? json['is_estimate'] as bool
          : null,
    );
  }
}

int? _nullableInt(Object? value) {
  if (value == null || value == false) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

double? _nullableDouble(Object? value) {
  if (value == null || value == false) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

String? _nullableString(Object? value) {
  if (value is! String) {
    if (value == null || value == false) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
