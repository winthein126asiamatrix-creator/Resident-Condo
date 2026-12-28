import '../../domain/entities/facility.dart';

class FacilityModel extends Facility {
  const FacilityModel({
    required super.id,
    required super.name,
    required super.imagePath,
    required super.location,
    required super.description,
    required super.rules,
    required super.openingHours,
    required super.capacity,
  });
}

class FacilityReservationModel extends FacilityReservation {
  const FacilityReservationModel({
    required super.id,
    super.reference,
    required super.facilityId,
    required super.facilityName,
    super.facilityImagePath,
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
  });
}
