import 'dart:convert';

import '../../../../core/cache/api_cache_store.dart';
import '../../../../core/utils/super_print.dart';
import '../../domain/entities/facility.dart';

/// Account-scoped device cache for Facilities API responses.
///
/// There is no seeded or demo data here. The cache only stores records that
/// actually came back from the Facilities API for the signed-in resident. The
/// shared [ApiCacheStore] row is keyed by the account as well as tagged with
/// the account key, so a previous resident's catalogue or reservations can
/// never be read by the next one.
class FacilityLocalDataSource {
  FacilityLocalDataSource({
    this.cache,
    String? Function()? accountKey,
  }) : _accountKey = accountKey ?? (() => null);

  static const String facilitiesCacheKeyPrefix = 'facilities:catalogue';
  static const String reservationsCacheKeyPrefix = 'facilities:reservations';

  final ApiCacheStore? cache;
  final String? Function() _accountKey;

  String? _keyFor(String prefix) {
    final account = _accountKey()?.trim();
    if (account == null || account.isEmpty) return null;
    return '$prefix:$account';
  }

  /// The cached facility catalogue for this account, or null when there is no
  /// usable snapshot. An empty list is a real API response and stays distinct
  /// from null.
  Future<List<Facility>?> readFacilities() async {
    final key = _keyFor(facilitiesCacheKeyPrefix);
    final account = _accountKey();
    if (key == null) return null;
    final entry = await cache?.read(key);
    if (entry == null || entry.accountKey != account) return null;
    try {
      final decoded = jsonDecode(entry.payloadJson);
      if (decoded is! Map) return await _discard(key);
      final items = decoded['items'];
      if (items is! List) return await _discard(key);
      return items
          .map((item) => Facility.fromJson(item))
          .toList(growable: false);
    } catch (error) {
      superPrint(
        'Discarded unreadable facilities cache: $error',
        title: 'Facilities',
      );
      return _discard(key);
    }
  }

  Future<void> saveFacilities(Iterable<Facility> facilities) async {
    final key = _keyFor(facilitiesCacheKeyPrefix);
    final account = _accountKey();
    if (key == null || account == null) return;
    await cache?.save(
      key: key,
      accountKey: account,
      payload: <String, Object?>{
        'items': facilities.map((facility) => facility.toJson()).toList(),
      },
    );
  }

  /// Reservations received from the API for this account. Null means nothing
  /// has been cached yet; an empty list means every previously known record
  /// was dropped (for example after a 404/403 refresh).
  Future<List<FacilityReservation>?> readReservations() async {
    final key = _keyFor(reservationsCacheKeyPrefix);
    final account = _accountKey();
    if (key == null) return null;
    final entry = await cache?.read(key);
    if (entry == null || entry.accountKey != account) return null;
    try {
      final decoded = jsonDecode(entry.payloadJson);
      if (decoded is! Map) return await _discardReservations(key);
      final items = decoded['items'];
      if (items is! List) return await _discardReservations(key);
      final unique = <String, FacilityReservation>{};
      for (final item in items) {
        final reservation = FacilityReservation.fromJson(item);
        unique[reservation.id] = reservation;
      }
      return unique.values.toList(growable: false);
    } catch (error) {
      superPrint(
        'Discarded unreadable facility reservations cache: $error',
        title: 'Facilities',
      );
      return _discardReservations(key);
    }
  }

  Future<void> saveReservations(Iterable<FacilityReservation> reservations) async {
    final key = _keyFor(reservationsCacheKeyPrefix);
    final account = _accountKey();
    if (key == null || account == null) return;
    await cache?.save(
      key: key,
      accountKey: account,
      payload: <String, Object?>{
        'items': reservations.map((item) => item.toJson()).toList(),
      },
    );
  }

  /// Adds or replaces one reservation without discarding the others.
  Future<void> upsertReservation(FacilityReservation reservation) async {
    if (_keyFor(reservationsCacheKeyPrefix) == null) return;
    final cached = await readReservations() ?? const <FacilityReservation>[];
    final updated = <FacilityReservation>[
      reservation,
      ...cached.where((item) => item.id != reservation.id),
    ];
    await saveReservations(updated);
  }

  Future<void> removeReservation(String id) async {
    if (_keyFor(reservationsCacheKeyPrefix) == null) return;
    final cached = await readReservations();
    if (cached == null) return;
    if (!cached.any((item) => item.id == id)) return;
    await saveReservations(cached.where((item) => item.id != id));
  }

  Future<List<Facility>?> _discard(String key) async {
    await cache?.invalidate(key);
    return null;
  }

  Future<List<FacilityReservation>?> _discardReservations(String key) async {
    await cache?.invalidate(key);
    return null;
  }
}
