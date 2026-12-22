import 'parking_vehicle_type.dart';

/// Query for `GET /parking/available-slots`.
///
/// Two mutually exclusive modes:
/// * request mode ([requestId]) - the backend uses the request's visit window;
/// * dates mode ([visitFrom]/[visitTo]) - UTC instants, used before a request
///   exists (e.g. while registering a visitor).
///
/// The constructors keep the modes exclusive by construction. The backend
/// documents `request_id` as winning over dates, which can never happen here.
class SlotQuery {
  const SlotQuery.forRequest(
    int this.requestId, {
    this.locationId,
    this.zoneId,
    this.towerId,
  }) : visitFrom = null,
       visitTo = null;

  const SlotQuery.forDates({
    required DateTime this.visitFrom,
    required DateTime this.visitTo,
    this.locationId,
    this.zoneId,
    this.towerId,
  }) : requestId = null;

  final int? requestId;
  final DateTime? visitFrom;
  final DateTime? visitTo;
  final int? locationId;
  final int? zoneId;
  final int? towerId;

  bool get isRequestMode => requestId != null;

  /// Query parameters for the API. Dates are serialized as UTC ISO-8601 with
  /// an explicit `Z` offset, never device-local.
  Map<String, dynamic> toQueryParameters() => <String, dynamic>{
    if (requestId != null) 'request_id': requestId,
    if (visitFrom != null) 'visit_from': visitFrom!.toUtc().toIso8601String(),
    if (visitTo != null) 'visit_to': visitTo!.toUtc().toIso8601String(),
    if (locationId != null) 'location_id': locationId,
    if (zoneId != null) 'zone_id': zoneId,
    if (towerId != null) 'tower_id': towerId,
  };

  @override
  bool operator ==(Object other) =>
      other is SlotQuery &&
      other.requestId == requestId &&
      other.visitFrom == visitFrom &&
      other.visitTo == visitTo &&
      other.locationId == locationId &&
      other.zoneId == zoneId &&
      other.towerId == towerId;

  @override
  int get hashCode =>
      Object.hash(requestId, visitFrom, visitTo, locationId, zoneId, towerId);
}

/// A named reference (`{id, name}`) used by locations, zones and towers.
class ParkingNamedRef {
  const ParkingNamedRef({this.id, required this.name});

  final int? id;
  final String name;

  static ParkingNamedRef? tryParse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final name = _asString(map['name']).trim();
    if (name.isEmpty) return null;
    return ParkingNamedRef(id: _nullableInt(map['id']), name: name);
  }
}

/// One visitor slot from `GET /parking/available-slots`.
class ParkingSlot {
  const ParkingSlot({
    required this.id,
    required this.code,
    this.location,
    this.zone,
    this.tower,
    this.vehicleType,
  });

  /// Integer slot id, sent back as `slot_id` in `POST /parking/slot`.
  final int id;
  final String code;
  final ParkingNamedRef? location;
  final ParkingNamedRef? zone;
  final ParkingNamedRef? tower;
  final ParkingVehicleType? vehicleType;

  factory ParkingSlot.fromJson(Map<String, dynamic> json) {
    final id = _nullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Parking slot is missing its id.');
    }
    final vehicleTypeJson = json['vehicle_type'];
    return ParkingSlot(
      id: id,
      code: _asString(json['code']).trim(),
      location: ParkingNamedRef.tryParse(json['location']),
      zone: ParkingNamedRef.tryParse(json['zone']),
      tower: ParkingNamedRef.tryParse(json['tower']),
      vehicleType: vehicleTypeJson is Map
          ? ParkingVehicleType.tryParse(vehicleTypeJson)
          : null,
    );
  }
}

/// `GET /parking/available-slots` response.
class AvailableSlotsResponse {
  const AvailableSlotsResponse({
    this.requestId,
    this.visitFrom,
    this.visitTo,
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final int? requestId;
  final DateTime? visitFrom;
  final DateTime? visitTo;
  final List<ParkingSlot> items;
  final int page;
  final int limit;
  final int total;

  static AvailableSlotsResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid available slots response.');
    }
    final map = Map<String, dynamic>.from(json);
    final itemsJson = map['items'];
    if (itemsJson is! List) {
      throw const FormatException('Available slots response has no items.');
    }
    final page = _nullableInt(map['page']);
    final limit = _nullableInt(map['limit']);
    final total = _nullableInt(map['total']);
    if (page == null || limit == null || total == null) {
      throw const FormatException(
        'Available slots response is missing pagination fields.',
      );
    }
    return AvailableSlotsResponse(
      requestId: _nullableInt(map['request_id']),
      visitFrom: _nullableDateTime(map['visit_from']),
      visitTo: _nullableDateTime(map['visit_to']),
      items: itemsJson
          .whereType<Map>()
          .map((item) => ParkingSlot.fromJson(Map<String, dynamic>.from(item)))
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

DateTime? _nullableDateTime(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value.trim());
  if (parsed == null) return null;
  return parsed.isUtc ? parsed : parsed.toUtc();
}
