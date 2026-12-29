import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/super_print.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';
import '../../domain/repositories/facility_repository.dart';
import '../datasources/facility_local_data_source.dart';
import '../datasources/facility_remote_data_source.dart';

class FacilityRepositoryImpl implements FacilityRepository {
  const FacilityRepositoryImpl(this.localDataSource, this.remoteDataSource);

  final FacilityLocalDataSource localDataSource;
  final FacilityRemoteDataSource remoteDataSource;

  @override
  Future<List<Facility>> getFacilities() async {
    final facilities = await remoteDataSource.getFacilities();
    // The cache is only written after a successful API response, so a failed
    // request leaves the last real snapshot available offline.
    try {
      await localDataSource.saveFacilities(facilities);
    } catch (error) {
      superPrint(
        'Facilities loaded but the cache was not updated: $error',
        title: 'Facilities',
      );
    }
    return facilities;
  }

  @override
  Future<List<Facility>?> getCachedFacilities() {
    return localDataSource.readFacilities();
  }

  @override
  Future<Facility> getFacility(String id) {
    return remoteDataSource.getFacility(id);
  }

  @override
  Future<List<FacilityReservation>> getReservations() async {
    final cached = await localDataSource.readReservations();
    return List<FacilityReservation>.of(cached ?? const <FacilityReservation>[]);
  }

  @override
  Future<List<FacilityReservation>?> getCachedReservations() {
    return localDataSource.readReservations();
  }

  @override
  Future<FacilityReservationRefreshResult> refreshReservations() async {
    final cached = await localDataSource.readReservations();
    if (cached == null || cached.isEmpty) {
      return FacilityReservationRefreshResult(
        reservations: cached ?? const <FacilityReservation>[],
      );
    }

    final refreshed = <FacilityReservation>[];
    String? warning;
    for (final reservation in cached) {
      try {
        final fresh = await remoteDataSource.getReservation(reservation.id);
        refreshed.add(fresh);
      } on ApiException catch (error) {
        if (_isGone(error)) {
          // The backend no longer exposes this reservation to this resident.
          continue;
        }
        warning ??= error.message;
        refreshed.add(reservation);
      } catch (_) {
        warning ??= 'Unable to refresh reservation details.';
        refreshed.add(reservation);
      }
    }

    try {
      await localDataSource.saveReservations(refreshed);
    } catch (error) {
      superPrint(
        'Reservations refreshed but the cache was not updated: $error',
        title: 'Facilities',
      );
    }
    return FacilityReservationRefreshResult(
      reservations: refreshed,
      warning: warning,
    );
  }

  @override
  Future<FacilityReservation> getReservation(String id) async {
    try {
      final reservation = await remoteDataSource.getReservation(id);
      try {
        await localDataSource.upsertReservation(reservation);
      } catch (error) {
        superPrint(
          'Reservation loaded but the cache was not updated: $error',
          title: 'Facilities',
        );
      }
      return reservation;
    } on ApiException catch (error) {
      if (_isGone(error)) {
        try {
          await localDataSource.removeReservation(id);
        } catch (_) {
          // A stale cache row is harmless; the API answer still wins.
        }
      }
      rethrow;
    }
  }

  @override
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    required String date,
    required int guestCount,
  }) {
    return remoteDataSource.getAvailability(
      facilityId,
      date: date,
      guestCount: guestCount,
    );
  }

  @override
  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  }) async {
    final created = await remoteDataSource.createReservation(
      request,
      idempotencyKey: idempotencyKey,
    );
    try {
      await localDataSource.upsertReservation(created);
    } catch (error) {
      // The booking is already confirmed by the backend; a cache write failure
      // must never turn that into a failed booking.
      superPrint(
        'Reservation created but the cache was not updated: $error',
        title: 'Facilities',
      );
    }
    return created;
  }

  @override
  Future<FacilityReservation> cancelReservation(
    FacilityReservation reservation,
  ) async {
    final cancellation = await remoteDataSource.cancelReservation(
      reservation.id,
    );

    // The cancel endpoint only returns id, status and cancelled_at. Merge those
    // fields into the known record instead of replacing it with a partial one.
    FacilityReservation existing = reservation;
    try {
      final cached = await localDataSource.readReservations();
      if (cached != null) {
        for (final item in cached) {
          if (item.id == reservation.id) {
            existing = item;
            break;
          }
        }
      }
    } catch (_) {
      // Fall back to the record the caller already has.
    }
    var updated = existing.copyWith(
      status: cancellation.status,
      cancelledAt: cancellation.cancelledAt,
      canCancel: false,
    );

    // Try to replace it with the full, authoritative record. If that follow-up
    // fails the cancellation itself still succeeded, so keep the merged copy.
    try {
      updated = await remoteDataSource.getReservation(reservation.id);
    } catch (_) {
      // Keep the merged partial response.
    }

    try {
      await localDataSource.upsertReservation(updated);
    } catch (error) {
      superPrint(
        'Cancellation confirmed but the cache was not updated: $error',
        title: 'Facilities',
      );
    }
    return updated;
  }

  static bool _isGone(ApiException error) =>
      error.kind == ApiFailureKind.notFound ||
      error.kind == ApiFailureKind.forbidden ||
      error.statusCode == 404 ||
      error.statusCode == 403;
}
