/// A vehicle type offered by `GET /parking/vehicle-types`.
///
/// The backend [id] is the only value that may be sent as `vehicle_type`; the
/// [name] is display text and the [code] identifies the type locally.
class ParkingVehicleType {
  const ParkingVehicleType({
    required this.id,
    required this.name,
    required this.code,
  });

  /// API-provided identifier, kept as a [String] because the backend may use
  /// non-numeric ids such as `a23`.
  final String id;
  final String name;
  final String code;

  /// Parses one item, or returns null when it has no usable id.
  static ParkingVehicleType? tryParse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final id = _asString(map['id']).trim();
    if (id.isEmpty) return null;
    return ParkingVehicleType(
      id: id,
      name: _asString(map['name']).trim(),
      code: _asString(map['code']).trim(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'code': code,
  };
}

/// `GET /parking/vehicle-types` response.
class ParkingVehicleTypesResponse {
  const ParkingVehicleTypesResponse({required this.items});

  final List<ParkingVehicleType> items;

  static ParkingVehicleTypesResponse parse(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) {
      throw const FormatException('Invalid vehicle types response.');
    }
    return ParkingVehicleTypesResponse(
      items: raw
          .map(ParkingVehicleType.tryParse)
          .whereType<ParkingVehicleType>()
          .toList(growable: false),
    );
  }

  factory ParkingVehicleTypesResponse.fromJson(Map<String, dynamic> json) =>
      parse(json);
}

String _asString(Object? value) =>
    value is String ? value : (value == null || value == false ? '' : '$value');
