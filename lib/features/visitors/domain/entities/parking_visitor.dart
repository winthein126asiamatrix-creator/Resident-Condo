/// Visitor records from the Parking & Visitor API.
///
/// [VisitorSummary.id] is the **Visitor ID** used by the visitor detail,
/// cancel and pass endpoints; it is never the parking Request ID.
/// [VisitorSummary.parkingRequestId] links to the latest parking request when
/// a vehicle was registered, but the two ids stay separate.
library;

import '../../../../core/utils/backend_state.dart';
import 'visitor_parking_request.dart';

/// A visitor record.
class VisitorSummary {
  const VisitorSummary({
    this.id,
    this.reference = '',
    required this.name,
    this.phone,
    this.email,
    this.stateValue = '',
    this.visitFrom,
    this.visitTo,
    this.checkIn,
    this.checkOut,
    this.hasCheckInOutEvidence = false,
    this.hostUnit = '',
    this.hasVehicle = false,
    this.plateNumber,
    this.vehicleType,
    this.vehicleBrand,
    this.vehicleModel,
    this.vehicleColor,
    this.note,
    this.parkingRequestId,
    this.parkingState,
    this.passUrl,
  });

  final int? id;

  /// Human reference such as `VIS/2026/0007`.
  final String reference;
  final String name;
  final String? phone;
  final String? email;

  /// Raw backend state (`draft`, `submitted`, `cancelled`, …).
  final String stateValue;
  final DateTime? visitFrom;
  final DateTime? visitTo;

  /// Actual check-in timestamp from the list/detail response, when present.
  final DateTime? checkIn;

  /// Actual check-out timestamp from the list/detail response, when present.
  final DateTime? checkOut;

  /// True only when the response carried both `check_in` and `check_out`
  /// keys. Missing fields mean "no evidence", which is different from two
  /// explicit nulls (not checked in / not checked out yet).
  final bool hasCheckInOutEvidence;

  final String hostUnit;
  final bool hasVehicle;
  final String? plateNumber;

  /// Vehicle type **code** (`4w`, `2w`) as returned by the API.
  final String? vehicleType;
  final String? vehicleBrand;
  final String? vehicleModel;
  final String? vehicleColor;
  final String? note;

  /// Latest parking request for this visitor, when a vehicle is present.
  final int? parkingRequestId;

  /// Mirrors the parking request state.
  final String? parkingState;

  /// Authenticated path of the visitor pass PDF.
  final String? passUrl;

  /// Display label for [stateValue]; unknown values are shown raw.
  String get stateLabel => switch (stateValue.trim().toLowerCase()) {
    'draft' => 'Draft',
    'submitted' => 'Submitted',
    'cancelled' => 'Cancelled',
    '' => 'Unknown',
    final other => other[0].toUpperCase() + other.substring(1),
  };

  /// Cancellation is only offered for a visitor the backend still allows it
  /// for, and never for an already cancelled record.
  bool get isCancellable => !isCancelledState(stateValue);

  /// True when the visit starts after [now] and was not cancelled.
  ///
  /// Used for the summary card. It only describes the records loaded in the
  /// app, because the list API exposes no summary endpoint.
  bool isUpcomingAt(DateTime now) {
    final from = visitFrom;
    if (from == null) return false;
    if (stateValue.trim().toLowerCase() == 'cancelled') return false;
    return from.isAfter(now.toUtc());
  }

  factory VisitorSummary.fromJson(Map<String, dynamic> json) {
    return VisitorSummary(
      id: _nullableInt(json['id']),
      reference: _asString(json['reference']),
      name: _asString(json['name']),
      phone: _nullableString(json['phone']),
      email: _nullableString(json['email']),
      stateValue: _asString(json['state']),
      visitFrom: _nullableDateTime(json['visit_from']),
      visitTo: _nullableDateTime(json['visit_to']),
      checkIn: _nullableDateTime(json['check_in']),
      checkOut: _nullableDateTime(json['check_out']),
      hasCheckInOutEvidence:
          json.containsKey('check_in') && json.containsKey('check_out'),
      hostUnit: _asString(json['host_unit']),
      hasVehicle: _asBool(json['has_vehicle']),
      plateNumber: _nullableString(json['plate_number']),
      vehicleType: _nullableString(json['vehicle_type']),
      vehicleBrand: _nullableString(json['vehicle_brand']),
      vehicleModel: _nullableString(json['vehicle_model']),
      vehicleColor: _nullableString(json['vehicle_color']),
      note: _nullableString(json['note']),
      parkingRequestId: _nullableInt(json['parking_request_id']),
      parkingState: _nullableString(json['parking_state']),
      passUrl: _nullableString(json['pass_url']),
    );
  }
}

/// `GET /parking/visitors/{id}`: the summary plus parking progress.
class VisitorDetail extends VisitorSummary {
  const VisitorDetail({
    required super.id,
    required super.name,
    super.reference,
    super.phone,
    super.email,
    super.stateValue,
    super.visitFrom,
    super.visitTo,
    super.checkIn,
    super.checkOut,
    super.hasCheckInOutEvidence,
    super.hostUnit,
    super.hasVehicle,
    super.plateNumber,
    super.vehicleType,
    super.vehicleBrand,
    super.vehicleModel,
    super.vehicleColor,
    super.note,
    super.parkingRequestId,
    super.parkingState,
    super.passUrl,
    this.canCancel = false,
    this.parkingRequest,
  });

  /// Server-side decision: cancellation is only offered when this is true.
  final bool canCancel;

  /// Latest parking request returned by the Visitor detail API.
  ///
  /// Read-only display data owned by the Visitor feature; it is never used to
  /// drive Parking controllers or navigation.
  final VisitorParkingRequest? parkingRequest;

  /// Defense-in-depth for the cancel action.
  ///
  /// The backend's `can_cancel` stays the primary authority. This only hides
  /// the action when the nested request proves the visit is already checked in
  /// or checked out. A missing nested request never blocks cancellation.
  bool get isLocallyCancellable {
    if (isCancelledState(stateValue)) return false;
    final request = parkingRequest;
    if (request == null) return true;
    if (request.checkOut != null) return false;
    if (request.checkIn != null) return false;
    return true;
  }

  factory VisitorDetail.fromJson(Map<String, dynamic> json) {
    final base = VisitorSummary.fromJson(json);
    final parkingRequestJson = json['parking_request'];
    return VisitorDetail(
      id: base.id,
      name: base.name,
      reference: base.reference,
      phone: base.phone,
      email: base.email,
      stateValue: base.stateValue,
      visitFrom: base.visitFrom,
      visitTo: base.visitTo,
      checkIn: base.checkIn,
      checkOut: base.checkOut,
      hasCheckInOutEvidence: base.hasCheckInOutEvidence,
      hostUnit: base.hostUnit,
      hasVehicle: base.hasVehicle,
      plateNumber: base.plateNumber,
      vehicleType: base.vehicleType,
      vehicleBrand: base.vehicleBrand,
      vehicleModel: base.vehicleModel,
      vehicleColor: base.vehicleColor,
      note: base.note,
      parkingRequestId: base.parkingRequestId,
      parkingState: base.parkingState,
      passUrl: base.passUrl,
      canCancel: _asBool(json['can_cancel']),
      parkingRequest: parkingRequestJson is Map
          ? VisitorParkingRequest.fromJson(
              Map<String, dynamic>.from(parkingRequestJson),
            )
          : null,
    );
  }
}

/// `GET /parking/visitors` envelope.
class VisitorListResponse {
  const VisitorListResponse({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<VisitorSummary> items;
  final int page;
  final int limit;
  final int total;

  static VisitorListResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid visitor list response.');
    }
    final map = Map<String, dynamic>.from(json);
    final itemsJson = map['items'];
    if (itemsJson is! List) {
      throw const FormatException('Visitor list response has no items.');
    }
    final page = _nullableInt(map['page']);
    final limit = _nullableInt(map['limit']);
    final total = _nullableInt(map['total']);
    if (page == null || limit == null || total == null) {
      throw const FormatException(
        'Visitor list response is missing pagination fields.',
      );
    }
    return VisitorListResponse(
      items: itemsJson
          .whereType<Map>()
          .map((item) => VisitorSummary.fromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false),
      page: page,
      limit: limit,
      total: total,
    );
  }
}

int? _nullableInt(Object? value) {
  if (value == null || value == false) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

String _asString(Object? value) =>
    value is String ? value : (value == null || value == false ? '' : '$value');

String? _nullableString(Object? value) {
  final text = _asString(value).trim();
  return text.isEmpty ? null : text;
}

bool _asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}

DateTime? _nullableDateTime(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value.trim());
  if (parsed == null) return null;
  return parsed.isUtc ? parsed : parsed.toUtc();
}
