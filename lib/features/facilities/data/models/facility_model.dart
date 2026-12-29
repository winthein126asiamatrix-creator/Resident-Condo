import '../../domain/entities/facility.dart';

/// Data-layer alias for a [Facility] as returned by the Facilities API.
class FacilityModel extends Facility {
  const FacilityModel({
    required super.id,
    required super.name,
    super.imageUrl,
    required super.location,
    required super.description,
    required super.rules,
    required super.openingHoursDisplay,
    super.openingHoursTimezone,
    required super.minCapacity,
    required super.maxCapacity,
    required super.status,
    super.reservationCount,
  });

  factory FacilityModel.fromJson(Object? json) =>
      FacilityModel._fromFacility(Facility.fromJson(json));

  FacilityModel._fromFacility(Facility facility)
    : super(
        id: facility.id,
        name: facility.name,
        imageUrl: facility.imageUrl,
        location: facility.location,
        description: facility.description,
        rules: facility.rules,
        openingHoursDisplay: facility.openingHoursDisplay,
        openingHoursTimezone: facility.openingHoursTimezone,
        minCapacity: facility.minCapacity,
        maxCapacity: facility.maxCapacity,
        status: facility.status,
        reservationCount: facility.reservationCount,
      );
}

/// Data-layer alias for a [FacilityReservation] returned by the API.
class FacilityReservationModel extends FacilityReservation {
  const FacilityReservationModel({
    required super.id,
    super.reference,
    required super.facilityId,
    required super.facilityName,
    super.facilityImageUrl,
    super.facilityLocation,
    super.facilityOpeningHours,
    super.facilityMinCapacity,
    super.facilityMaxCapacity,
    required super.date,
    required super.startAt,
    required super.endAt,
    required super.durationMinutes,
    required super.guestCount,
    required super.timezone,
    required super.status,
    super.rejectionReason,
    required super.createdAt,
    super.canCancel,
    super.cancelledAt,
  });

  factory FacilityReservationModel.fromJson(Object? json) =>
      FacilityReservationModel._fromReservation(
        FacilityReservation.fromJson(json),
      );

  FacilityReservationModel._fromReservation(FacilityReservation reservation)
    : super(
        id: reservation.id,
        reference: reservation.reference,
        facilityId: reservation.facilityId,
        facilityName: reservation.facilityName,
        facilityImageUrl: reservation.facilityImageUrl,
        facilityLocation: reservation.facilityLocation,
        facilityOpeningHours: reservation.facilityOpeningHours,
        facilityMinCapacity: reservation.facilityMinCapacity,
        facilityMaxCapacity: reservation.facilityMaxCapacity,
        date: reservation.date,
        startAt: reservation.startAt,
        endAt: reservation.endAt,
        durationMinutes: reservation.durationMinutes,
        guestCount: reservation.guestCount,
        timezone: reservation.timezone,
        status: reservation.status,
        rejectionReason: reservation.rejectionReason,
        createdAt: reservation.createdAt,
        canCancel: reservation.canCancel,
        cancelledAt: reservation.cancelledAt,
      );
}
