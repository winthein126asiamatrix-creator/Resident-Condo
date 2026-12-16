/// The resident's parking allocations, from `GET /parking/my`.
///
/// `free` and `permanent` are allocation metadata as defined by the backend
/// contract. They are deliberately never interpreted as physical parking
/// occupancy: `free` is the unit's default-slot flag, not "available", and
/// `permanent` says nothing about whether a vehicle is parked.
class MyParkingResponse {
  const MyParkingResponse({
    required this.unitId,
    required this.unit,
    this.tower,
    this.maxVisitHours,
    required this.allocations,
  });

  final int unitId;
  final String unit;

  /// Nullable tower name.
  final String? tower;

  /// Maximum configured visit duration.
  ///
  /// The exact application to Guest Parking reservations is not confirmed, so
  /// the value is parsed and preserved but never enforced by the resident app.
  final int? maxVisitHours;

  /// All parking allocations assigned to the resident's unit. May be empty.
  final List<MyParkingAllocation> allocations;

  static MyParkingResponse parse(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid parking response.');
    }
    return MyParkingResponse.fromJson(Map<String, dynamic>.from(json));
  }

  factory MyParkingResponse.fromJson(Map<String, dynamic> json) {
    final unitId = _nullableInt(json['unit_id']);
    if (unitId == null) {
      throw const FormatException('Parking response is missing unit_id.');
    }
    final allocationsJson = json['allocations'];
    return MyParkingResponse(
      unitId: unitId,
      unit: _asString(json['unit']),
      tower: _nullableString(json['tower']),
      maxVisitHours: _nullableInt(json['max_visit_hours']),
      allocations: allocationsJson is List
          ? allocationsJson
                .whereType<Map>()
                .map(
                  (item) => MyParkingAllocation.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const <MyParkingAllocation>[],
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'unit_id': unitId,
    'unit': unit,
    'tower': tower,
    'max_visit_hours': maxVisitHours,
    'allocations': allocations.map((item) => item.toJson()).toList(),
  };
}

/// One parking allocation assigned to the resident's unit.
class MyParkingAllocation {
  const MyParkingAllocation({
    required this.id,
    required this.slot,
    this.zone,
    required this.free,
    required this.permanent,
  });

  final int id;

  /// Parking slot identifier, e.g. `B1-A-012`.
  final String slot;

  /// Nullable zone the slot belongs to.
  final MyParkingZone? zone;

  /// The default unit slot according to the backend contract.
  ///
  /// NOT physical parking availability.
  final bool free;

  /// True for the permanent default slot, false for a rented slot.
  ///
  /// NOT an occupancy flag.
  final bool permanent;

  factory MyParkingAllocation.fromJson(Map<String, dynamic> json) {
    final zoneJson = json['zone'];
    return MyParkingAllocation(
      id: _asInt(json['id']),
      slot: _asString(json['slot']).trim(),
      zone: zoneJson is Map
          ? MyParkingZone.fromJson(Map<String, dynamic>.from(zoneJson))
          : null,
      free: _asBool(json['free']),
      permanent: _asBool(json['permanent']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'slot': slot,
    'zone': zone?.toJson(),
    'free': free,
    'permanent': permanent,
  };
}

/// Parking zone assigned to a slot.
class MyParkingZone {
  const MyParkingZone({required this.id, required this.name});

  final int id;
  final String name;

  factory MyParkingZone.fromJson(Map<String, dynamic> json) =>
      MyParkingZone(id: _asInt(json['id']), name: _asString(json['name']));

  Map<String, dynamic> toJson() => <String, dynamic>{'id': id, 'name': name};
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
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
