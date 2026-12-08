import 'package:test/core/utils/app_dates.dart';

import '../../../../core/utils/app_timezone.dart';

/// One API-provided unavailable range `[start, end)` for a service.
///
/// `start`/`end` are timezone-aware ISO-8601 timestamps converted to absolute
/// UTC `DateTime`s. `reason` is informational. Half-open: a slot ending exactly
/// at `start`, or starting exactly at `end`, does not overlap.
class UnavailablePeriod {
  const UnavailablePeriod({
    required this.start,
    required this.end,
    this.reason,
  });

  final DateTime start;
  final DateTime end;
  final String? reason;

  /// Parses one timezone-aware ISO-8601 interval and normalizes it to UTC.
  ///
  /// Malformed or non-positive intervals fail the whole availability response;
  /// silently dropping a blocker would make unavailable time look bookable.
  static UnavailablePeriod fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid unavailable period.');
    }
    final map = Map<String, dynamic>.from(json);
    final start = _parseIso8601(map['start']);
    final end = _parseIso8601(map['end']);
    if (start == null || end == null) {
      throw const FormatException('Unavailable period has invalid timestamps.');
    }
    if (!end.isAfter(start)) {
      throw const FormatException(
        'Unavailable period must have positive length.',
      );
    }
    final rawReason = map['reason'];
    final reason = rawReason?.toString().trim();
    return UnavailablePeriod(
      start: start,
      end: end,
      reason: (reason == null || reason.isEmpty) ? null : reason,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'start': start.toUtc().toIso8601String(),
    'end': end.toUtc().toIso8601String(),
    if (reason != null) 'reason': reason,
  };

  static DateTime? _parseIso8601(Object? value) {
    if (value is DateTime) {
      return value.isUtc ? value.toUtc() : null;
    }
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty) return null;
    // API timestamps must carry Z or an explicit numeric offset. In particular,
    // never interpret a no-offset timestamp in the device's local timezone.
    if (!RegExp(r'(Z|z|[+-]\d{2}:?\d{2})$').hasMatch(text)) return null;
    if (!RegExp(r'\d{1,2}:\d{2}').hasMatch(text)) return null;
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;
    return parsed.toUtc();
  }
}

/// `GET /api/v1/services/{id}/unavailable-periods` response.
class ServiceUnavailablePeriods {
  const ServiceUnavailablePeriods({
    required this.serviceId,
    required this.timezone,
    required this.periods,
  });

  final int serviceId;

  /// API-provided timezone (e.g. `Asia/Yangon`); preserved. Falls back to UTC.
  final String timezone;

  final List<UnavailablePeriod> periods;

  static const ServiceUnavailablePeriods empty = ServiceUnavailablePeriods(
    serviceId: 0,
    timezone: 'UTC',
    periods: <UnavailablePeriod>[],
  );

  factory ServiceUnavailablePeriods.fromJson(Object? json) {
    var map = json is Map
        ? Map<String, dynamic>.from(json)
        : <String, dynamic>{};
    // Tolerate a nested envelope; DioApiService already unwraps Odoo.
    while (map['data'] is Map && map['unavailable_periods'] == null) {
      final nested = Map<String, dynamic>.from(map['data'] as Map);
      map.remove('data');
      map.addAll(nested);
    }
    final rawPeriods = map['unavailable_periods'];
    if (rawPeriods is! List) {
      throw const FormatException('Missing unavailable_periods list.');
    }
    final periods = rawPeriods
        .map(UnavailablePeriod.fromJson)
        .toList(growable: false);
    final rawServiceId = map['service_id'];
    final serviceId = rawServiceId is int
        ? rawServiceId
        : int.tryParse('$rawServiceId') ?? 0;
    final rawTz = map['timezone'];
    if (rawTz is! String || rawTz.trim().isEmpty) {
      throw const FormatException('Missing service timezone.');
    }
    final timezone = rawTz.trim();
    return ServiceUnavailablePeriods(
      serviceId: serviceId,
      timezone: timezone,
      periods: periods,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'service_id': serviceId,
    'timezone': timezone,
    'unavailable_periods': periods.map((p) => p.toJson()).toList(),
  };
}

enum ServiceRequestStatus {
  requested,
  scheduled,
  inProgress,
  completed,
  cancelled;

  static ServiceRequestStatus fromApi(String? value) =>
      tryFromApi(value) ?? ServiceRequestStatus.requested;

  static ServiceRequestStatus? tryFromApi(String? value) {
    return switch ((value ?? '').trim().toLowerCase().replaceAll('-', '_')) {
      'submitted' || 'requested' => ServiceRequestStatus.requested,
      'scheduled' ||
      'confirmed' ||
      'approved' => ServiceRequestStatus.scheduled,
      'in_progress' ||
      'ongoing' ||
      'started' => ServiceRequestStatus.inProgress,
      'completed' || 'done' => ServiceRequestStatus.completed,
      'cancelled' || 'canceled' || 'rejected' => ServiceRequestStatus.cancelled,
      _ => null,
    };
  }
}

extension ServiceRequestStatusGroup on ServiceRequestStatus {
  bool get isActive =>
      this == ServiceRequestStatus.requested ||
      this == ServiceRequestStatus.scheduled ||
      this == ServiceRequestStatus.inProgress;

  bool get isHistory =>
      this == ServiceRequestStatus.completed ||
      this == ServiceRequestStatus.cancelled;
}

extension ServiceRequestStatusWire on ServiceRequestStatus {
  /// The backend spelling, used when this status is written to the cache and
  /// read back through [ServiceRequestStatus.fromApi].
  String get apiValue {
    switch (this) {
      case ServiceRequestStatus.requested:
        return 'requested';
      case ServiceRequestStatus.scheduled:
        return 'scheduled';
      case ServiceRequestStatus.inProgress:
        return 'in_progress';
      case ServiceRequestStatus.completed:
        return 'completed';
      case ServiceRequestStatus.cancelled:
        return 'cancelled';
    }
  }
}

extension ServiceRequestStatusLabel on ServiceRequestStatus {
  String get label {
    switch (this) {
      case ServiceRequestStatus.requested:
        return 'Requested';
      case ServiceRequestStatus.scheduled:
        return 'Scheduled';
      case ServiceRequestStatus.inProgress:
        return 'In progress';
      case ServiceRequestStatus.completed:
        return 'Completed';
      case ServiceRequestStatus.cancelled:
        return 'Cancelled';
    }
  }

  ServiceRequestStatus? get next {
    switch (this) {
      case ServiceRequestStatus.requested:
        return ServiceRequestStatus.scheduled;
      case ServiceRequestStatus.scheduled:
        return ServiceRequestStatus.inProgress;
      case ServiceRequestStatus.inProgress:
        return ServiceRequestStatus.completed;
      case ServiceRequestStatus.completed:
      case ServiceRequestStatus.cancelled:
        return null;
    }
  }
}

enum ServicePricingType {
  fixed,
  perUnit,
  perHour,
  quote,
  free;

  static ServicePricingType fromApi(String? value) {
    return switch ((value ?? '').trim().toLowerCase()) {
      'per_unit' => ServicePricingType.perUnit,
      'per_hour' => ServicePricingType.perHour,
      'quote' => ServicePricingType.quote,
      'free' => ServicePricingType.free,
      _ => ServicePricingType.fixed,
    };
  }
}

extension ServicePricingTypeLabel on ServicePricingType {
  String get apiValue {
    switch (this) {
      case ServicePricingType.fixed:
        return 'fixed';
      case ServicePricingType.perUnit:
        return 'per_unit';
      case ServicePricingType.perHour:
        return 'per_hour';
      case ServicePricingType.quote:
        return 'quote';
      case ServicePricingType.free:
        return 'free';
    }
  }
}

/// The product unit of measure returned with a service.
///
/// The API sends this as a nested object:
/// `{"id": 33, "name": "5 kg", "display_name": "5 kg"}`. Odoo can also return
/// `false` when a service has no unit, so parsing accepts any JSON value and
/// only builds a model for an actual object.
class ProductUom {
  const ProductUom({this.id, this.name, this.displayName});

  final int? id;
  final String? name;
  final String? displayName;

  static ProductUom? parse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final id = _asInt(map['id']);
    final name = _asText(map['name']);
    final displayName = _asText(map['display_name']) ?? name;
    if (id == null && name == null && displayName == null) return null;
    return ProductUom(
      id: id,
      name: name ?? displayName,
      displayName: displayName,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'display_name': displayName,
  };

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }

  static String? _asText(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty || text == 'false') return null;
    return text;
  }
}

class ServicePricing {
  const ServicePricing({
    required this.type,
    this.price,
    this.unit,
    this.currency,
  });

  final ServicePricingType type;
  final num? price;
  final String? unit;
  final String? currency;

  factory ServicePricing.fromJson(Map<String, dynamic> json) {
    final unit = json['unit'] ?? json['unit_label'];
    final price = json['price'] ?? json['amount'];
    return ServicePricing(
      type: ServicePricingType.fromApi(json['type']?.toString()),
      price: price is num ? price : null,
      unit: unit is String && unit.trim().isNotEmpty && unit != 'false'
          ? unit
          : null,
      currency: json['currency']?.toString(),
    );
  }

  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final grouped = <String, _LocalDateBucket>{};
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List) continue;
      for (final slotEntry in slotsJson.whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
    }
    return grouped.entries
        .map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        )
        .toList();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'type': type.apiValue,
    'price': price,
    'unit': unit,
    'currency': currency,
  };
}

enum ServiceBookingFieldType {
  quantity,
  text,
  singleSelect,
  multiSelect;

  static ServiceBookingFieldType fromApi(String? value) {
    return switch ((value ?? '').trim().toLowerCase()) {
      'text' => ServiceBookingFieldType.text,
      'single_select' => ServiceBookingFieldType.singleSelect,
      'multi_select' => ServiceBookingFieldType.multiSelect,
      _ => ServiceBookingFieldType.quantity,
    };
  }
}

extension ServiceBookingFieldTypeLabel on ServiceBookingFieldType {
  String get apiValue {
    switch (this) {
      case ServiceBookingFieldType.quantity:
        return 'quantity';
      case ServiceBookingFieldType.text:
        return 'text';
      case ServiceBookingFieldType.singleSelect:
        return 'single_select';
      case ServiceBookingFieldType.multiSelect:
        return 'multi_select';
    }
  }
}

class ServiceBookingField {
  const ServiceBookingField({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.min,
    this.max,
    this.options = const <String>[],
    this.defaultValue,
  });

  final String key;
  final String label;
  final ServiceBookingFieldType type;
  final bool required;
  final num? min;
  final num? max;
  final List<String> options;
  final Object? defaultValue;

  factory ServiceBookingField.fromJson(Map<String, dynamic> json) {
    final optionsJson = json['options'];
    return ServiceBookingField(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      type: ServiceBookingFieldType.fromApi(json['type']?.toString()),
      required: json['required'] == true,
      min: json['min'] is num ? json['min'] as num : null,
      max: json['max'] is num ? json['max'] as num : null,
      options: optionsJson is List
          ? optionsJson.map((e) => e.toString()).toList()
          : const <String>[],
      defaultValue: json['default'],
    );
  }

  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final grouped = <String, _LocalDateBucket>{};
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List) continue;
      for (final slotEntry in slotsJson.whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
    }
    return grouped.entries
        .map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        )
        .toList();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'key': key,
    'label': label,
    'type': type.apiValue,
    'required': required,
    'min': min,
    'max': max,
    'options': options,
    'default': defaultValue,
  };
}

class ServiceTimeSlot {
  const ServiceTimeSlot({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.sourceDate = '',
    this.sourceStartTime,
    this.sourceEndTime,
    this.displayStartTime,
    this.displayEndTime,
    this.timezone = 'UTC',
  });

  final int id;
  final String startTime;
  final String endTime;
  final String status;

  /// Original API date for this slot, retained even when [startTime] is shown
  /// in the device's local timezone.
  final String sourceDate;

  /// Original API times, retained for booking requests and cache round trips.
  final String? sourceStartTime;
  final String? sourceEndTime;

  /// Device-local times rendered with AM/PM.
  final String? displayStartTime;
  final String? displayEndTime;

  final String timezone;

  bool get isAvailable => status.toLowerCase() == 'available';

  String get sourceStart => sourceStartTime ?? startTime;
  String get sourceEnd => sourceEndTime ?? endTime;
  String get localStartTime => displayStartTime ?? startTime;
  String get localEndTime => displayEndTime ?? endTime;
  String get displayStart => localStartTime;
  String get displayEnd => localEndTime;
  String get utcStartTime => sourceStart;
  String get utcEndTime => sourceEnd;
  String get originalStartTime => sourceStart;
  String get originalEndTime => sourceEnd;

  factory ServiceTimeSlot.fromJson(
    Map<String, dynamic> json, {
    String? date,
    String? timezone,
  }) {
    final resolvedTimezone = timezone ?? 'UTC';
    final resolvedDate = date ?? '';
    final sourceStart = json['start_time']?.toString() ?? '';
    final sourceEnd = json['end_time']?.toString() ?? '';
    return ServiceTimeSlot(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      startTime: sourceStart,
      endTime: sourceEnd,
      status: json['status']?.toString() ?? '',
      sourceDate: resolvedDate,
      sourceStartTime: sourceStart,
      sourceEndTime: sourceEnd,
      displayStartTime:
          json['display_start_time']?.toString() ??
          (sourceStart.isEmpty
              ? null
              : AppTimezone.formatLocalTime(
                  date: resolvedDate.isEmpty ? '1970-01-01' : resolvedDate,
                  time: sourceStart,
                  timeZone: resolvedTimezone,
                )),
      displayEndTime:
          json['display_end_time']?.toString() ??
          (sourceEnd.isEmpty
              ? null
              : AppTimezone.formatLocalTime(
                  date: resolvedDate.isEmpty ? '1970-01-01' : resolvedDate,
                  time: sourceEnd,
                  timeZone: resolvedTimezone,
                )),
      timezone: resolvedTimezone,
    );
  }

  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final grouped = <String, _LocalDateBucket>{};
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List) continue;
      for (final slotEntry in slotsJson.whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
    }
    return grouped.entries
        .map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        )
        .toList();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'start_time': sourceStart,
    'end_time': sourceEnd,
    'status': status,
    if (sourceDate.isNotEmpty) 'source_date': sourceDate,
    if (displayStartTime != null) 'display_start_time': displayStartTime,
    if (displayEndTime != null) 'display_end_time': displayEndTime,
    'timezone': timezone,
  };
}

class ServiceAvailableDate {
  const ServiceAvailableDate({
    required this.date,
    this.sourceDate,
    this.slots = const <ServiceTimeSlot>[],
    this.timezone = 'UTC',
  });

  /// Device-local date shown in the UI.
  final String date;

  /// Original API date preserved for cache and booking requests.
  final String? sourceDate;

  final List<ServiceTimeSlot> slots;
  final String timezone;

  String get localDate => date;
  String get originalDate => sourceDate ?? date;
  String get displayDate => date;

  factory ServiceAvailableDate.fromJson(
    Map<String, dynamic> json, {
    String? timezone,
  }) {
    final resolvedTimezone =
        timezone ?? (json['timezone']?.toString() ?? 'UTC');
    final slotsJson = json['slots'];
    return ServiceAvailableDate(
      date: json['date']?.toString() ?? '',
      sourceDate: json['source_date']?.toString() ?? json['date']?.toString(),
      slots: slotsJson is List
          ? slotsJson
                .whereType<Map>()
                .map(
                  (e) => ServiceTimeSlot.fromJson(
                    Map<String, dynamic>.from(e),
                    date: json['date']?.toString(),
                    timezone: resolvedTimezone,
                  ),
                )
                .toList()
          : const <ServiceTimeSlot>[],
      timezone: resolvedTimezone,
    );
  }

  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final grouped = <String, _LocalDateBucket>{};
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List) continue;
      for (final slotEntry in slotsJson.whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
    }
    return grouped.entries
        .map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        )
        .toList();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'date': sourceDate ?? date,
    'slots': slots.map((s) => s.toJson()).toList(),
    'timezone': timezone,
  };
}

/// Bookable condo service. Service fees are billed on their own invoice line
/// and never merged with the monthly condo fee.
class CondoService {
  const CondoService({
    required this.id,
    required this.name,
    this.providerName = '',
    this.description = '',
    this.pricing = const ServicePricing(type: ServicePricingType.fixed),
    this.productUom,
    this.estimatedDurationMinutes,
    this.bookingFields = const <ServiceBookingField>[],
    this.availableDates = const <ServiceAvailableDate>[],
    this.isActive = true,
    this.categoryId,
    this.categoryCode,
    this.categoryLabel,
    this.icon,
    this.noticeDays,
    this.timezone = 'UTC',
  });

  final String id;
  final String name;
  final String providerName;
  final String description;
  final ServicePricing pricing;
  final ProductUom? productUom;
  final int? estimatedDurationMinutes;
  final List<ServiceBookingField> bookingFields;
  final List<ServiceAvailableDate> availableDates;
  final bool isActive;
  final int? categoryId;
  final String? categoryCode;
  final String? categoryLabel;
  final Object? icon;
  final int? noticeDays;
  final String timezone;

  /// Category label for display: API `categoryLabel`, else `categoryCode`,
  /// else empty. Nothing is synthesized; unknown categories keep API values.
  String get categoryDisplay {
    final label = categoryLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    return categoryCode?.trim() ?? '';
  }

  /// Stable category identity for icon/color presentation mapping:
  /// `categoryCode`, else `categoryLabel`. Unknown categories keep their value.
  String? get categoryKey {
    final code = categoryCode?.trim();
    if (code != null && code.isNotEmpty) return code;
    final label = categoryLabel?.trim();
    return (label != null && label.isNotEmpty) ? label : null;
  }

  String get provider => providerName;
  double get price => (pricing.price ?? 0).toDouble();
  String get unit => pricing.unit ?? pricing.type.apiValue;
  int get leadTimeDays => estimatedDurationMinutes == null
      ? 1
      : (estimatedDurationMinutes! / 1440).ceil().clamp(1, 365);

  static CondoService parse(Object? json) {
    if (json is! Map) {
      return const CondoService(id: "", name: '');
    }
    return CondoService.fromJson(Map<String, dynamic>.from(json));
  }

  factory CondoService.fromJson(Map<String, dynamic> json) {
    final categoryJson = json['category'];
    Map<String, dynamic>? categoryMap;
    if (categoryJson is Map) {
      categoryMap = Map<String, dynamic>.from(categoryJson);
    }
    final categoryId = categoryMap == null
        ? null
        : (categoryMap['id'] is int
              ? categoryMap['id'] as int
              : int.tryParse('${categoryMap['id']}'));
    final categoryCode = categoryMap == null
        ? null
        : _nonEmptyString(categoryMap['code']);
    // Category label/name is preserved exactly as the API sends it; nothing is
    // synthesized. A bare string `category` is kept as the label.
    final categoryLabel = categoryMap != null
        ? (_nonEmptyString(categoryMap['label']) ??
              _nonEmptyString(categoryMap['name']))
        : _nonEmptyString(categoryJson);

    final pricingJson = json['pricing'];
    ServicePricing pricing;
    if (pricingJson is Map) {
      pricing = ServicePricing.fromJson(Map<String, dynamic>.from(pricingJson));
    } else {
      final priceJson = json['price'];
      final amount = priceJson is Map && priceJson['amount'] is num
          ? (priceJson['amount'] as num)
          : (priceJson is num ? priceJson : null);
      final currency = priceJson is Map
          ? priceJson['currency']?.toString()
          : null;
      final pricingUnitJson = json['pricing_unit'];
      String? unit;
      if (pricingUnitJson is Map) {
        unit = pricingUnitJson['label'] is String
            ? pricingUnitJson['label'] as String
            : (pricingUnitJson['text'] is String
                  ? pricingUnitJson['text'] as String
                  : null);
      }
      pricing = ServicePricing(
        type: ServicePricingType.fixed,
        price: amount,
        unit: unit,
        currency: currency,
      );
    }

    final bookingFieldsJson = json['booking_fields'];
    final availabilityJson = json['availability'];
    final timezone = availabilityJson is Map
        ? (availabilityJson['timezone']?.toString() ?? 'UTC')
        : (json['timezone']?.toString() ?? 'UTC');
    final availableDatesJson =
        json['available_dates'] ??
        (availabilityJson is Map ? availabilityJson['dates'] : null);
    final description = json['description'];
    final provider = json['provider_name'] ?? json['provider'];
    String providerName = '';
    if (provider is String) {
      providerName = provider == 'false' ? '' : provider;
    } else if (provider is Map) {
      final name = provider['name'];
      providerName = name is String ? name : '';
    }
    final icon = json['icon'];
    final noticeDays = json['notice_days'];

    //final availabilityJson = json['availability'];
    // List<dynamic>? availableDatesJson = json['available_dates'] as List?;
    // if (availableDatesJson == null && availabilityJson is Map) {
    //   availableDatesJson = availabilityJson['dates'] as List?;
    // }

    return CondoService(
      id: json['id'],
      name: json['name']?.toString() ?? '',
      providerName: providerName,
      description: description is String ? description : '',
      pricing: pricing,
      productUom: ProductUom.parse(json['product_uom']),
      estimatedDurationMinutes: json['estimated_duration_minutes'] is num
          ? (json['estimated_duration_minutes'] as num).toInt()
          : null,
      bookingFields: bookingFieldsJson is List
          ? bookingFieldsJson
                .whereType<Map>()
                .map(
                  (e) => ServiceBookingField.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
          : const <ServiceBookingField>[],
      availableDates: _localAvailableDates(availableDatesJson, timezone),
      isActive: json['is_active'] != false,
      categoryId: categoryId,
      categoryCode: categoryCode,
      categoryLabel: categoryLabel,
      icon: icon == false ? null : icon,
      noticeDays: noticeDays is num ? noticeDays.toInt() : null,
      timezone: timezone,
    );
  }

  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final result = <ServiceAvailableDate>[];
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List || (slotsJson as List).isEmpty) {
        result.add(
          ServiceAvailableDate(
            date: sourceDate,
            sourceDate: sourceDate,
            slots: const <ServiceTimeSlot>[],
            timezone: timezone,
          ),
        );
        continue;
      }
      final grouped = <String, _LocalDateBucket>{};
      for (final slotEntry in (slotsJson as List).whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
      result.addAll(
        grouped.entries.map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        ),
      );
    }
    return result;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'category': <String, dynamic>{
      'id': categoryId,
      'code': categoryCode,
      // Preserve API label verbatim; no synthesized category label.
      'name': categoryLabel,
      'label': categoryLabel,
    },
    'name': name,
    'provider_name': providerName,
    'description': description,
    'pricing': pricing.toJson(),
    'product_uom': productUom?.toJson(),
    'estimated_duration_minutes': estimatedDurationMinutes,
    'booking_fields': bookingFields.map((f) => f.toJson()).toList(),
    'available_dates': availableDates.map((d) => d.toJson()).toList(),
    'is_active': isActive,
    'icon': icon,
    'notice_days': noticeDays,
    // Preserve service timezone so a cached catalogue round-trip does not
    // silently reset it to UTC; scheduling uses it for slot generation.
    'timezone': timezone,
  };
}

class ServiceRequestCategory {
  const ServiceRequestCategory({this.id = 0, this.code, required this.label});

  final int id;
  final String? code;
  final String label;

  static const ServiceRequestCategory empty = ServiceRequestCategory(label: '');

  /// Whether this carries no category identity at all (nothing to display or
  /// match). Unknown categories keep their API `id`/`code`/`label`.
  bool get isEmpty =>
      id == 0 && (code == null || code!.trim().isEmpty) && label.trim().isEmpty;

  factory ServiceRequestCategory.fromJson(Object? json) {
    if (json is! Map) return empty;
    final map = Map<String, dynamic>.from(json);
    final rawCode = map['code'];
    String? code;
    if (rawCode is String && rawCode.trim().isNotEmpty && rawCode != 'false') {
      code = rawCode.trim();
    }
    final rawLabel = map['label'] ?? map['name'];
    return ServiceRequestCategory(
      id: map['id'] is int
          ? map['id'] as int
          : (int.tryParse('${map['id']}') ?? 0),
      code: code,
      label: rawLabel is String ? rawLabel : '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'code': code,
    'label': label,
  };
}

class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.scheduledDate,
    required this.scheduledSlot,
    required this.status,
    required this.price,
    required this.requestedOn,
    required this.provider,
    this.code = '',
    this.currency = 'MMK',
    this.statusLabel,
    this.qty = 1,
    this.notes = '',
    this.feedback,
    this.rating,
    this.slotId,
    this.bookingDetails = const <String, dynamic>{},
    this.timezone = 'UTC',
    this.categoryInfo,
  });

  final String id;
  final String code;
  final String serviceId;
  final String serviceName;
  final String scheduledDate;
  final String scheduledSlot;
  final ServiceRequestStatus status;
  final String? statusLabel;
  final double price;
  final String currency;
  final int qty;
  final String requestedOn;
  final String? provider;
  final String notes;
  final String? feedback;
  final int? rating;
  final int? slotId;
  final Map<String, dynamic> bookingDetails;
  final String timezone;
  final ServiceRequestCategory? categoryInfo;

  String get displayStatus => statusLabel ?? status.label;

  /// Category label for display from API `categoryInfo`; falls back to `code`.
  /// Null-safe and empty-safe; unknown categories keep their API values.
  String get categoryDisplay {
    final label = categoryInfo?.label.trim();
    if (label != null && label.isNotEmpty) return label;
    return categoryInfo?.code?.trim() ?? '';
  }

  /// Stable category identity for icon/color mapping: `code`, else `label`.
  String? get categoryKey {
    final code = categoryInfo?.code?.trim();
    if (code != null && code.isNotEmpty) return code;
    final label = categoryInfo?.label.trim();
    return (label != null && label.isNotEmpty) ? label : null;
  }

  String get displayScheduledDate {
    final start = scheduledSlot.split(RegExp(r'\s*[-–]\s*')).first.trim();
    if (start.isEmpty || scheduledDate.trim().isEmpty) {
      return scheduledDate;
    }
    return AppTimezone.localDate(
      date: scheduledDate,
      time: start,
      timeZone: timezone,
    );
  }

  String get displayScheduledSlot {
    final parts = scheduledSlot.split(RegExp(r'\s*[-–]\s*'));
    if (parts.isEmpty || parts.first.trim().isEmpty) {
      return scheduledSlot;
    }
    final start = AppTimezone.formatLocalTime(
      date: scheduledDate,
      time: parts.first.trim(),
      timeZone: timezone,
    );
    if (parts.length == 1) {
      return start;
    }
    final end = AppTimezone.formatLocalTime(
      date: scheduledDate,
      time: parts[1].trim(),
      timeZone: timezone,
    );
    return '$start - $end';
  }

  bool get canCancel => status == ServiceRequestStatus.requested;

  bool get canRate =>
      status == ServiceRequestStatus.completed && rating == null;

  factory ServiceRequest.fromJson(Object? json, {ServiceRequest? fallback}) {
    if (json is! Map) {
      return fallback ??
          (throw const FormatException('Invalid service request response'));
    }
    final map = Map<String, dynamic>.from(json);
    final serviceJson = map['service'] is Map
        ? Map<String, dynamic>.from(map['service'] as Map)
        : null;

    String? asString(Object? value) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
      if (value is num) {
        return value.toString();
      }
      return null;
    }

    int? asInt(Object? value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse('$value');
    }

    double? asDouble(Object? value) {
      if (value is num) return value.toDouble();
      return double.tryParse('$value');
    }

    String? providerOf(Object? value) {
      if (value is String) {
        final text = value.trim();
        if (text.isEmpty || text == 'false') return null;
        return text;
      }
      if (value is Map) {
        return asString(value['name']);
      }
      return null;
    }

    // Category is API-driven; no local enum. `categoryInfo` stays null-safe
    // and empty-safe, and unknown categories keep their original id/code/label.
    final categoryJson = map['category'] ?? serviceJson?['category'];
    ServiceRequestCategory? categoryInfo;
    if (categoryJson is Map) {
      categoryInfo = ServiceRequestCategory.fromJson(categoryJson);
    } else if (categoryJson is String) {
      final raw = categoryJson.trim();
      if (raw.isNotEmpty && raw != 'false') {
        // A bare string category carries no separate id/code; keep it as the
        // label (and code) so nothing is dropped. No synonym mapping.
        categoryInfo = ServiceRequestCategory(code: raw, label: raw);
      }
    }
    categoryInfo ??= fallback?.categoryInfo;

    final amountJson = map['amount'];
    final priceJson = map['price'] ?? map['total_price'];
    final servicePricingJson = serviceJson?['pricing'];
    double? price;
    String? currency;
    if (amountJson is num) {
      price = amountJson.toDouble();
    } else if (amountJson is Map) {
      price = asDouble(amountJson['amount'] ?? amountJson['price']);
      currency = asString(amountJson['currency']);
    } else if (priceJson is num) {
      price = priceJson.toDouble();
    } else if (priceJson is Map) {
      price = asDouble(priceJson['amount'] ?? priceJson['price']);
      currency = asString(priceJson['currency']);
    } else if (servicePricingJson is Map) {
      price = asDouble(
        servicePricingJson['amount'] ?? servicePricingJson['price'],
      );
      currency = asString(servicePricingJson['currency']);
    } else if (serviceJson?['price'] is num) {
      price = (serviceJson!['price'] as num).toDouble();
    }
    price ??= fallback?.price ?? 0;
    currency ??= fallback?.currency ?? 'MMK';

    final start = asString(map['start_time']);
    final end = asString(map['end_time']);
    final scheduledSlot = start != null
        ? (end != null ? '$start - $end' : start)
        : asString(map['scheduled_slot'] ?? map['slot']) ??
              fallback?.scheduledSlot ??
              '';
    String? formatTimestamp(String? value) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) return null;
      final parsed = DateTime.tryParse(text);
      if (parsed == null) return null;
      final local = parsed.toLocal();
      final hasTime = RegExp(r'\d{1,2}:\d{2}').hasMatch(text);
      return hasTime ? AppDates.formatDateTime(local) : AppDates.format(local);
    }

    String? resolvedTimezone;
    if (map['timezone'] != null) {
      resolvedTimezone = asString(map['timezone']);
    } else if (map['booking_details'] is Map) {
      resolvedTimezone = asString((map['booking_details'] as Map)['timezone']);
    } else if (map['service'] is Map) {
      final serviceMap = Map<String, dynamic>.from(map['service'] as Map);
      if (serviceMap['availability'] is Map) {
        resolvedTimezone = asString(
          (serviceMap['availability'] as Map)['timezone'],
        );
      }
      resolvedTimezone ??= asString(serviceMap['timezone']);
    }
    resolvedTimezone ??= fallback?.timezone;

    final rawStatus = asString(map['status']);
    final status = rawStatus == null
        ? (fallback?.status ?? ServiceRequestStatus.requested)
        : ServiceRequestStatus.fromApi(rawStatus);

    final providerValue =
        map['provider'] ?? map['provider_name'] ?? serviceJson?['provider'];
    final provider = providerOf(providerValue) ?? fallback?.provider;

    final bookingDetails = map['booking_details'] is Map
        ? Map<String, dynamic>.from(map['booking_details'] as Map)
        : fallback?.bookingDetails ?? const <String, dynamic>{};

    return ServiceRequest(
      id: asString(map['id'] ?? map['reference']) ?? fallback?.id ?? '',
      code: asString(map['code']) ?? fallback?.code ?? '',
      serviceId:
          asString(map['service_id'] ?? serviceJson?['id']) ??
          fallback?.serviceId ??
          '',
      serviceName:
          asString(map['service_name'] ?? serviceJson?['name']) ??
          fallback?.serviceName ??
          '',
      scheduledDate:
          asString(map['date'] ?? map['scheduled_date']) ??
          fallback?.scheduledDate ??
          '',
      scheduledSlot: scheduledSlot,
      status: status,
      statusLabel: asString(map['status_label']) ?? fallback?.statusLabel,
      price: price,
      currency: currency,
      qty: asInt(map['qty'] ?? map['quantity']) ?? fallback?.qty ?? 1,
      requestedOn:
          formatTimestamp(
            asString(
                  map['requested_on'] ??
                      map['submitted_at'] ??
                      map['created_at'],
                ) ??
                fallback?.requestedOn ??
                '',
          ) ??
          "",
      provider: provider,
      notes: asString(map['note'] ?? map['notes']) ?? fallback?.notes ?? '',
      feedback: asString(map['feedback']) ?? fallback?.feedback,
      rating: asInt(map['rating']) ?? fallback?.rating,
      slotId: asInt(map['slot_id']) ?? fallback?.slotId,
      bookingDetails: bookingDetails,
      timezone: resolvedTimezone ?? 'UTC',
      categoryInfo: categoryInfo,
    );
  }

  /// The shape written to the device cache.
  ///
  /// Uses the same keys [ServiceRequest.fromJson] reads, so a cached request is
  /// rebuilt with every field the detail screen relies on.
  static List<ServiceAvailableDate> _localAvailableDates(
    Object? availableDatesJson,
    String timezone,
  ) {
    if (availableDatesJson is! List) return const <ServiceAvailableDate>[];
    final grouped = <String, _LocalDateBucket>{};
    for (final entry in availableDatesJson.whereType<Map>()) {
      final dateJson = Map<String, dynamic>.from(entry);
      final sourceDate = dateJson['date']?.toString() ?? '';
      final slotsJson = dateJson['slots'];
      if (slotsJson is! List) continue;
      for (final slotEntry in slotsJson.whereType<Map>()) {
        final slot = ServiceTimeSlot.fromJson(
          Map<String, dynamic>.from(slotEntry),
          date: sourceDate,
          timezone: timezone,
        );
        final localDate = sourceDate.isEmpty
            ? (slot.startTime.isEmpty
                  ? ''
                  : AppTimezone.localDate(
                      date: '1970-01-01',
                      time: slot.startTime,
                      timeZone: timezone,
                    ))
            : AppTimezone.localDate(
                date: sourceDate,
                time: slot.startTime,
                timeZone: timezone,
              );
        final bucket = grouped.putIfAbsent(
          localDate,
          () => _LocalDateBucket(
            sourceDate: sourceDate,
            slots: <ServiceTimeSlot>[],
          ),
        );
        bucket.slots.add(slot);
      }
    }
    return grouped.entries
        .map(
          (entry) => ServiceAvailableDate(
            date: entry.key,
            sourceDate: entry.value.sourceDate,
            slots: entry.value.slots,
            timezone: timezone,
          ),
        )
        .toList();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    if (code.isNotEmpty) 'code': code,
    'service_id': serviceId,
    'service_name': serviceName,
    // No synthesized label fallback; emit API category verbatim (null-safe).
    'category': categoryInfo?.toJson(),
    'date': scheduledDate,
    'scheduled_slot': scheduledSlot,
    'status': status.apiValue,
    if (statusLabel != null) 'status_label': statusLabel,
    'amount': <String, dynamic>{'amount': price, 'currency': currency},
    'qty': qty,
    'requested_on': requestedOn,
    'provider': provider,
    if (notes.isNotEmpty) 'note': notes,
    if (feedback != null) 'feedback': feedback,
    if (rating != null) 'rating': rating,
    if (slotId != null) 'slot_id': slotId,
    'booking_details': bookingDetails,
    'timezone': timezone,
  };

  ServiceRequest copyWith({
    ServiceRequestStatus? status,
    String? statusLabel,
    String? feedback,
    int? rating,
    ServiceRequestCategory? categoryInfo,
  }) {
    return ServiceRequest(
      id: id,
      code: code,
      serviceId: serviceId,
      serviceName: serviceName,
      scheduledDate: scheduledDate,
      scheduledSlot: scheduledSlot,
      status: status ?? this.status,
      statusLabel: statusLabel ?? this.statusLabel,
      price: price,
      currency: currency,
      qty: qty,
      requestedOn: requestedOn,
      provider: provider,
      notes: notes,
      feedback: feedback ?? this.feedback,
      rating: rating ?? this.rating,
      slotId: slotId,
      bookingDetails: bookingDetails,
      timezone: timezone,
      categoryInfo: categoryInfo ?? this.categoryInfo,
    );
  }
}

class ServiceRequestPageResult {
  const ServiceRequestPageResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<ServiceRequest> items;
  final int page;
  final int limit;
  final int total;

  bool get hasMore => page * limit < total;

  static const ServiceRequestPageResult empty = ServiceRequestPageResult(
    items: <ServiceRequest>[],
    page: 1,
    limit: 20,
    total: 0,
  );
}

class _LocalDateBucket {
  _LocalDateBucket({required this.sourceDate, required this.slots});
  final String sourceDate;
  final List<ServiceTimeSlot> slots;
}

/// Trimmed non-empty string, treating `'false'` and non-strings as absent.
String? _nonEmptyString(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  if (text.isEmpty || text == 'false') return null;
  return text;
}
