/// Guest parking requests returned by the backend.
///
/// The backend state values are kept exactly as returned ([GuestParkingRequestSummary.stateValue]);
/// the enum is only a display mapping and never replaces the API value.
library;

import '../../../../core/utils/backend_state.dart';

/// Display mapping of the backend `state` values.
///
/// The backend owns the transitions; the app never invents an approval stage.
enum GuestParkingRequestState { invoiced, allocated, cancel, unknown,expired,rejected}

extension GuestParkingRequestStateX on GuestParkingRequestState {
  /// Maps a raw backend value. Unknown future values stay unknown instead of
  /// being silently treated as confirmed.
  static GuestParkingRequestState parse(String value) {
    switch (value.trim().toLowerCase()) {
      case 'expired':
        return GuestParkingRequestState.expired;
      case 'invoiced':
        return GuestParkingRequestState.invoiced;
      case 'allotted':
        return GuestParkingRequestState.allocated;
      case 'cancelled':
        return GuestParkingRequestState.cancel;
      case 'rejected':
        return GuestParkingRequestState.rejected;
      default:
        return GuestParkingRequestState.unknown;
    }
  }

  String get label => switch (this) {
    GuestParkingRequestState.expired => 'Expired',
    GuestParkingRequestState.allocated => 'Allocated',
    GuestParkingRequestState.rejected => 'Rejected',
    GuestParkingRequestState.cancel => 'Cancelled',
    GuestParkingRequestState.unknown => 'Unknown',
    GuestParkingRequestState.invoiced => 'Invoiced',
  };

  /// Pending and confirmed requests still hold a bay.
  bool get isActive =>
      this == GuestParkingRequestState.allocated;
}

/// One row of `GET /parking/requests`.
class GuestParkingRequestSummary {
  const GuestParkingRequestSummary({
    required this.id,
    required this.name,
    required this.stateValue,
    required this.visitorName,
    required this.plateNumber,
    required this.tower,
    required this.slot,
    this.visitFrom,
    this.visitTo,
    this.checkIn,
    this.checkOut,
    required this.canCancel,
    this.passUrl,
  });

  final int id;
  final String name;

  /// Raw backend state, preserved exactly as returned.
  final String stateValue;
  final String visitorName;
  final String plateNumber;
  final String tower;
  final String slot;
  final DateTime? visitFrom;
  final DateTime? visitTo;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// Server-side decision: cancellation is only offered when this is true.
  final bool canCancel;
  final String? passUrl;

  GuestParkingRequestState get state =>
      GuestParkingRequestStateX.parse(stateValue);

  /// Defense-in-depth for the cancel action.
  ///
  /// The backend's `can_cancel` stays the primary authority. This only hides
  /// the action for states the confirmed contract treats as terminal or for a
  /// request that is already checked in / checked out.
  bool get isLocallyCancellable {
    if (isCancelledState(stateValue)) return false;
    if (checkOut != null || checkIn != null) return false;
    return switch (state) {
      GuestParkingRequestState.expired ||
      GuestParkingRequestState.rejected ||
      GuestParkingRequestState.invoiced => false,
      _ => true,
    };
  }

  factory GuestParkingRequestSummary.fromJson(Map<String, dynamic> json) {
    final id = _nullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Parking request is missing its id.');
    }
    return GuestParkingRequestSummary(
      id: id,
      name: _asString(json['name']),
      stateValue: _asString(json['state']),
      visitorName: _asString(json['visitor_name']),
      plateNumber: _asString(json['plate_number']),
      tower: _asString(json['tower']),
      slot: _asString(json['slot']),
      visitFrom: _nullableDateTime(json['visit_from']),
      visitTo: _nullableDateTime(json['visit_to']),
      checkIn: _nullableDateTime(json['check_in']),
      checkOut: _nullableDateTime(json['check_out']),
      canCancel: _asBool(json['can_cancel']),
      passUrl: _nullableString(json['pass_url']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'state': stateValue,
    'visitor_name': visitorName,
    'plate_number': plateNumber,
    'tower': tower,
    'slot': slot,
    'visit_from': visitFrom?.toUtc().toIso8601String(),
    'visit_to': visitTo?.toUtc().toIso8601String(),
    'check_in': checkIn?.toUtc().toIso8601String(),
    'check_out': checkOut?.toUtc().toIso8601String(),
    'can_cancel': canCancel,
    'pass_url': passUrl,
  };
}

/// `GET /parking/requests` envelope.
class GuestParkingRequestsResponse {
  const GuestParkingRequestsResponse({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<GuestParkingRequestSummary> items;
  final int page;
  final int limit;
  final int total;

  static GuestParkingRequestsResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid parking requests response.');
    }
    return GuestParkingRequestsResponse.fromJson(
      Map<String, dynamic>.from(json),
    );
  }

  factory GuestParkingRequestsResponse.fromJson(Map<String, dynamic> json) {
    final itemsJson = json['items'];
    if (itemsJson is! List) {
      throw const FormatException('Parking requests response has no items.');
    }
    final page = _nullableInt(json['page']);
    final limit = _nullableInt(json['limit']);
    final total = _nullableInt(json['total']);
    if (page == null || limit == null || total == null) {
      throw const FormatException(
        'Parking requests response is missing pagination fields.',
      );
    }
    return GuestParkingRequestsResponse(
      items: itemsJson
          .whereType<Map>()
          .map(
            (item) => GuestParkingRequestSummary.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList(growable: false),
      page: page,
      limit: limit,
      total: total,
    );
  }
}

/// `GET /parking/requests/{id}`: every summary field plus the detail fields.
class GuestParkingRequestDetails extends GuestParkingRequestSummary {
  const GuestParkingRequestDetails({
    required super.id,
    required super.name,
    required super.stateValue,
    required super.visitorName,
    required super.plateNumber,
    required super.tower,
    required super.slot,
    super.visitFrom,
    super.visitTo,
    super.checkIn,
    super.checkOut,
    required super.canCancel,
    super.passUrl,
    required this.hostUnit,
    required this.hostResident,
    required this.location,
    required this.zone,
    this.durationHours,
    this.computedAmount,
    this.amountPaid,
    this.balance,
    this.createdAt,
  });

  final String hostUnit;
  final String hostResident;
  final String location;
  final String zone;
  final int? durationHours;
  final double? computedAmount;
  final double? amountPaid;

  /// Null until the invoice is posted. Never rendered as zero.
  final double? balance;
  final DateTime? createdAt;

  factory GuestParkingRequestDetails.fromJson(Map<String, dynamic> json) {
    final base = GuestParkingRequestSummary.fromJson(json);
    return GuestParkingRequestDetails(
      id: base.id,
      name: base.name,
      stateValue: base.stateValue,
      visitorName: base.visitorName,
      plateNumber: base.plateNumber,
      tower: base.tower,
      slot: base.slot,
      visitFrom: base.visitFrom,
      visitTo: base.visitTo,
      checkIn: base.checkIn,
      checkOut: base.checkOut,
      canCancel: base.canCancel,
      passUrl: base.passUrl,
      hostUnit: _asString(json['host_unit']),
      hostResident: _asString(json['host_resident']),
      location: _asString(json['location']),
      zone: _asString(json['zone']),
      durationHours: _nullableInt(json['duration_hours']),
      computedAmount: _nullableDouble(json['computed_amount']),
      amountPaid: _nullableDouble(json['amount_paid']),
      balance: _nullableDouble(json['balance']),
      createdAt: _nullableDateTime(json['created_at']),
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
  // Money objects are `{amount, currency}`: keep the amount, no currency is
  // invented in the UI.
  if (value is Map) return _nullableDouble(value['amount']);
  return double.tryParse('$value');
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
