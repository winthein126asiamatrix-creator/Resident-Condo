/// Parking request summary returned inside a Visitor response.
///
/// This is a Visitor-owned, display-only model. It mirrors the
/// `parking_request` object of `GET /parking/visitors/{id}` and the `request`
/// object of `POST /parking/visitors`, but it deliberately does not import the
/// Parking feature. The Visitor feature may show parking information; it must
/// never depend on Parking controllers, pages or entities.
class VisitorParkingRequest {
  const VisitorParkingRequest({
    this.id,
    this.name = '',
    this.stateValue = '',
    this.visitorName = '',
    this.plateNumber = '',
    this.tower = '',
    this.slot,
    this.visitFrom,
    this.visitTo,
    this.checkIn,
    this.checkOut,
    this.canCancel = false,
    this.passUrl,
  });

  /// Parking request id. It is never used as the Visitor id.
  final int? id;
  final String name;

  /// Raw backend state, preserved exactly (`new`, `allotted`, `invoiced`, …).
  final String stateValue;
  final String visitorName;
  final String plateNumber;
  final String tower;

  /// Null until a slot is assigned.
  final String? slot;
  final DateTime? visitFrom;
  final DateTime? visitTo;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// Server-side decision for the parking request itself.
  final bool canCancel;

  /// Authenticated path of the parking pass PDF, when present.
  final String? passUrl;

  bool get hasAssignedSlot => (slot ?? '').trim().isNotEmpty;

  /// Display label for [stateValue]; unknown values are shown raw.
  String get stateLabel => switch (stateValue.trim().toLowerCase()) {
    'new' => 'New',
    'confirm' || 'confirmed' => 'Confirmed',
    'allotted' || 'allocated' => 'Allocated',
    'invoiced' => 'Invoiced',
    'cancelled' || 'canceled' => 'Cancelled',
    'rejected' => 'Rejected',
    'expired' => 'Expired',
    '' => 'Unknown',
    final other => other[0].toUpperCase() + other.substring(1),
  };

  factory VisitorParkingRequest.fromJson(Map<String, dynamic> json) {
    return VisitorParkingRequest(
      id: _nullableInt(json['id']),
      name: _asString(json['name']),
      stateValue: _asString(json['state']),
      visitorName: _asString(json['visitor_name']),
      plateNumber: _asString(json['plate_number']),
      tower: _asString(json['tower']),
      slot: _nullableString(json['slot']),
      visitFrom: _nullableDateTime(json['visit_from']),
      visitTo: _nullableDateTime(json['visit_to']),
      checkIn: _nullableDateTime(json['check_in']),
      checkOut: _nullableDateTime(json['check_out']),
      canCancel: _asBool(json['can_cancel']),
      passUrl: _nullableString(json['pass_url']),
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
