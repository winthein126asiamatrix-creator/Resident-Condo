import 'dart:convert';

import '../../../../core/cache/api_cache_store.dart';
import '../../../../core/utils/super_print.dart';
import '../../domain/entities/my_parking.dart';

/// Account-scoped cache for `GET /parking/my`.
///
/// Mirrors the existing `UnitLocalDataSource` convention: the shared
/// [ApiCacheStore] is keyed by a stable cache key and tagged with the account
/// id, so a previous resident's allocations can never be read by the next one.
/// Sign-out also clears all account-keyed entries.
class MyParkingLocalDataSource {
  MyParkingLocalDataSource({this.cache, String? Function()? accountKey})
    : _accountKey = accountKey ?? (() => null);

  static const String cacheKey = 'my_parking';

  final ApiCacheStore? cache;
  final String? Function() _accountKey;

  Future<MyParkingResponse?> read(int? userId) async {
    final entry = await cache?.read(cacheKey);
    if (entry == null) return null;
    final expected = userId?.toString() ?? _accountKey();
    if (expected != null &&
        entry.accountKey != null &&
        entry.accountKey != expected) {
      return null;
    }
    try {
      final json = jsonDecode(entry.payloadJson);
      if (json is! Map) {
        await cache?.invalidate(cacheKey);
        return null;
      }
      return MyParkingResponse.fromJson(Map<String, dynamic>.from(json));
    } catch (error) {
      superPrint(
        'Discarded unreadable my-parking cache: $error',
        title: 'Parking',
      );
      await cache?.invalidate(cacheKey);
      return null;
    }
  }

  Future<void> save(int? userId, MyParkingResponse data) async {
    await cache?.save(
      key: cacheKey,
      accountKey: userId?.toString(),
      payload: data.toJson(),
    );
  }

  Future<void> clear() async {
    await cache?.invalidate(cacheKey);
  }
}
