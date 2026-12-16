import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../../domain/entities/parking.dart';
import '../../domain/services/parking_availability_service.dart';

/// In-memory parking records (Odoo would back this with vehicle + space
/// records and the barrier access log).
///
/// NOTE: this data source is a demo/local implementation only. It is not
/// production-safe reservation enforcement; the backend contract is still
/// missing.
class ParkingLocalDataSource {
  /// [spaces], [events], [guestParkingReservations] and [slotRequests] default
  /// to the demo records; tests inject their own seeds. [now] is injectable so
  /// date based rules are deterministic in tests.
  ParkingLocalDataSource({
    List<ParkingSpace>? spaces,
    List<ParkingEvent>? events,
    List<GuestParkingReservation>? guestParkingReservations,
    List<ParkingSlotRequest>? slotRequests,
    DateTime Function()? now,
  }) : _spaces = List.of(spaces ?? _initialSpaces),
       _events = List.of(events ?? _initialEvents),
       _guestParkingReservations = List.of(
         guestParkingReservations ?? _initialGuestParkingReservations,
       ),
       _slotRequests = List.of(slotRequests ?? _initialSlotRequests),
       _now = now ?? DateTime.now;

  final List<ParkingSpace> _spaces;
  final List<ParkingEvent> _events;
  final List<GuestParkingReservation> _guestParkingReservations;
  final List<ParkingSlotRequest> _slotRequests;
  final DateTime Function() _now;

  static const List<ParkingSpace> _initialSpaces = [
    ParkingSpace(
      id: 'space-b2-125',
      slot: 'B2-125',
      level: 'Basement 2',
      type: ParkingSpaceType.allocated,
      status: ParkingStatus.occupied,
      monthlyFee: 45,
      vehicle: 'Toyota Camry',
      licensePlate: 'ABC-1234',
      assignedTo: 'Alex Johnson',
      notes: 'Near the B2 lift lobby.',
    ),
    ParkingSpace(
      id: 'space-b2-126',
      slot: 'B2-126',
      level: 'Basement 2',
      type: ParkingSpaceType.guest,
      status: ParkingStatus.available,
      monthlyFee: 10,
      vehicle: '',
      licensePlate: '',
      assignedTo: 'Guest bay',
      isGuestBookable: true,
    ),
    ParkingSpace(
      id: 'space-b2-127',
      slot: 'B2-127',
      level: 'Basement 2',
      type: ParkingSpaceType.guest,
      status: ParkingStatus.available,
      monthlyFee: 10,
      vehicle: '',
      licensePlate: '',
      assignedTo: 'Guest bay',
      isGuestBookable: true,
    ),
    ParkingSpace(
      id: 'space-b1-041',
      slot: 'B1-041',
      level: 'Basement 1',
      type: ParkingSpaceType.tenant,
      status: ParkingStatus.reserved,
      monthlyFee: 45,
      vehicle: 'Honda Civic',
      licensePlate: 'XYZ-7788',
      assignedTo: 'Jamie Rivera',
    ),
    ParkingSpace(
      id: 'space-b1-042',
      slot: 'B1-042',
      level: 'Basement 1',
      type: ParkingSpaceType.tenant,
      status: ParkingStatus.blocked,
      monthlyFee: 45,
      vehicle: '',
      licensePlate: '',
      assignedTo: 'Maintenance zone',
    ),
  ];

  static const List<ParkingEvent> _initialEvents = [
    ParkingEvent(
      id: 'parking-event-004',
      type: ParkingEventType.entry,
      timestamp: 'Sep 25, 2026 · 8:12 AM',
      plate: 'ABC-1234',
      slot: 'B2-125',
    ),
    ParkingEvent(
      id: 'parking-event-003',
      type: ParkingEventType.exit,
      timestamp: 'Sep 24, 2026 · 7:45 PM',
      plate: 'ABC-1234',
      slot: 'B2-125',
    ),
    ParkingEvent(
      id: 'parking-event-002',
      type: ParkingEventType.entry,
      timestamp: 'Sep 24, 2026 · 9:05 AM',
      plate: 'ABC-1234',
      slot: 'B2-125',
    ),
    ParkingEvent(
      id: 'parking-event-001',
      type: ParkingEventType.exit,
      timestamp: 'Sep 23, 2026 · 6:30 PM',
      plate: 'ABC-1234',
      slot: 'B2-125',
    ),
  ];

  static final List<GuestParkingReservation> _initialGuestParkingReservations =
      <GuestParkingReservation>[
        GuestParkingReservation(
          id: 'guest-parking-reservation-001',
          visitorName: 'Demo Visitor',
          phone: '+1 555 0100',
          vehicleMake: 'Demo Car',
          vehicleColour: 'White',
          licensePlate: 'DEMO-0001',
          spotId: 'space-b2-126',
          spotLabel: 'B2-126',
          arrivalAt: DateTime.utc(2026, 9, 25, 9, 0),
          expectedDepartureAt: DateTime.utc(2026, 9, 25, 10, 0),
          status: GuestParkingReservationStatus.checkedOut,
          checkedInAt: DateTime.utc(2026, 9, 25, 9, 0),
          checkedOutAt: DateTime.utc(2026, 9, 25, 10, 0),
          createdAt: DateTime.utc(2026, 9, 25, 8, 55),
        ),
        GuestParkingReservation(
          id: 'guest-parking-reservation-002',
          visitorName: 'Future Guest',
          phone: '+1 555 0101',
          vehicleMake: 'Future Car',
          vehicleColour: 'Black',
          licensePlate: 'DEMO-0002',
          spotId: 'space-b2-126',
          spotLabel: 'B2-126',
          arrivalAt: DateTime.utc(2026, 10, 1, 9, 0),
          expectedDepartureAt: DateTime.utc(2026, 10, 1, 12, 0),
          status: GuestParkingReservationStatus.reserved,
          createdAt: DateTime.utc(2026, 9, 30, 8, 0),
        ),
        GuestParkingReservation(
          id: 'guest-parking-reservation-003',
          visitorName: 'Overstay Guest',
          phone: '+1 555 0102',
          vehicleMake: 'Overstay Car',
          licensePlate: 'DEMO-0003',
          spotId: 'space-b2-127',
          spotLabel: 'B2-127',
          arrivalAt: DateTime.utc(2026, 9, 25, 9, 0),
          expectedDepartureAt: DateTime.utc(2026, 9, 25, 12, 0),
          status: GuestParkingReservationStatus.checkedIn,
          checkedInAt: DateTime.utc(2026, 9, 25, 9, 30),
          createdAt: DateTime.utc(2026, 9, 25, 9, 30),
        ),
      ];

  Future<List<ParkingSpace>> getSpaces() async => List.unmodifiable(_spaces);

  static final List<ParkingSlotRequest> _initialSlotRequests = [
    ParkingSlotRequest(
      id: 'PSR-001',
      requestedSlots: 1,
      requestDate: DateTime.utc(2026, 9, 20),
      preferredStartDate: DateTime.utc(2026, 10, 1),
      reason: 'A second car for the family.',
      parkingType: ParkingType.assigned,
      status: ParkingSlotRequestStatus.pending,
    ),
    ParkingSlotRequest(
      id: 'PSR-002',
      requestedSlots: 2,
      requestDate: DateTime.utc(2026, 9, 14),
      preferredStartDate: DateTime.utc(2026, 9, 22),
      reason: 'Visitors staying over the holidays.',
      notes: 'Two covered bays if possible.',
      parkingType: ParkingType.covered,
      status: ParkingSlotRequestStatus.approved,
    ),
    ParkingSlotRequest(
      id: 'PSR-003',
      requestedSlots: 1,
      requestDate: DateTime.utc(2026, 9, 7),
      preferredStartDate: DateTime.utc(2026, 9, 10),
      reason: 'Temporary slot while my car was repaired.',
      parkingType: ParkingType.openAir,
      status: ParkingSlotRequestStatus.rejected,
    ),
  ];

  Future<ParkingSpace?> getMySpace() async {
    for (final space in _spaces) {
      if (space.type == ParkingSpaceType.allocated) {
        return space;
      }
    }
    return null;
  }

  Future<List<ParkingEvent>> getEvents() async => List.unmodifiable(_events);

  Future<List<GuestParkingReservation>> getGuestParkingReservations() async =>
      List.unmodifiable(_guestParkingReservations);

  Future<List<ParkingSlotRequest>> getSlotRequests() async =>
      List.unmodifiable(_slotRequests);

  /// Creates a pending additional-slot request.
  ///
  /// The entitlement never changes here: only management can approve a
  /// request, and only an approved request adds slots to the resident.
  Future<ParkingSlotRequest> submitSlotRequest(
    ParkingSlotRequest request,
  ) async {
    final now = _now();
    final validation = SlotRequestRules.validate(
      requestedSlots: request.requestedSlots,
      preferredStartDate: request.preferredStartDate,
      now: now,
    );
    if (validation != null) {
      throw AppException(validation);
    }
    final created = ParkingSlotRequest(
      id: _nextSlotRequestId(),
      requestedSlots: request.requestedSlots,
      requestDate: SlotRequestRules.dateOnly(now),
      preferredStartDate: SlotRequestRules.dateOnly(request.preferredStartDate),
      reason: request.reason.trim(),
      notes: request.notes.trim(),
      parkingType: request.parkingType,
      status: ParkingSlotRequestStatus.pending,
    );
    _slotRequests.insert(0, created);
    return created;
  }

  /// Sequential `PSR-###` id, so a new request never repeats an existing one.
  String _nextSlotRequestId() {
    var highest = 0;
    for (final request in _slotRequests) {
      final suffix = int.tryParse(request.id.split('-').last) ?? 0;
      if (suffix > highest) highest = suffix;
    }
    return 'PSR-${(highest + 1).toString().padLeft(3, '0')}';
  }

  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  }) async {
    final service = const ParkingAvailabilityService();
    return service.checkAvailability(
      spaces: _spaces,
      reservations: _guestParkingReservations,
      start: start,
      end: end,
    );
  }

  Future<GuestParkingReservation> createGuestParkingReservation(
    GuestParkingReservation request,
  ) async {
    if (request.visitorName.trim().isEmpty) {
      throw const AppException('Visitor name is required.');
    }
    if (request.phone.trim().isEmpty) {
      throw const AppException('Phone number is required.');
    }
    if (request.vehicleMake.trim().isEmpty) {
      throw const AppException('Vehicle make is required.');
    }
    if (request.licensePlate.trim().isEmpty) {
      throw const AppException('License plate is required.');
    }
    if (!request.arrivalAt.isBefore(request.expectedDepartureAt)) {
      throw const AppException('Expected departure must be after arrival.');
    }
    final space = _findSpace(request.spotId);
    if (space == null) {
      throw const AppException('Parking space could not be found.');
    }
    if (!space.isGuestBookable || !space.isActive) {
      throw const AppException(
        'That parking spot cannot be selected for a guest reservation.',
      );
    }
    if (space.status == ParkingStatus.blocked) {
      throw const AppException('That parking spot is blocked.');
    }
    for (final existing in _guestParkingReservations) {
      if (existing.isResolved) continue;
      if (existing.visitorName == request.visitorName.trim() &&
          existing.licensePlate == request.licensePlate.trim().toUpperCase() &&
          existing.arrivalAt == request.arrivalAt &&
          existing.expectedDepartureAt == request.expectedDepartureAt) {
        throw const AppException(
          'This guest parking reservation already exists.',
        );
      }
    }
    final service = const ParkingAvailabilityService();
    if (!service.isSpotAvailableForRange(
      space: space,
      reservations: _guestParkingReservations,
      start: request.arrivalAt,
      end: request.expectedDepartureAt,
    )) {
      throw const AppException(
        'That parking spot is not available for the selected time.',
      );
    }
    final created = GuestParkingReservation(
      id: 'guest-parking-reservation-${DateTime.now().microsecondsSinceEpoch}',
      visitorName: request.visitorName.trim(),
      phone: request.phone.trim(),
      vehicleMake: request.vehicleMake.trim(),
      vehicleColour: request.vehicleColour,
      licensePlate: request.licensePlate.trim().toUpperCase(),
      spotId: space.id,
      spotLabel: space.slot,
      arrivalAt: request.arrivalAt,
      expectedDepartureAt: request.expectedDepartureAt,
      status: GuestParkingReservationStatus.reserved,
      createdAt: DateTime.now(),
    );
    _guestParkingReservations.add(created);
    return created;
  }

  Future<GuestParkingReservation?> cancelGuestParkingReservation(
    String id,
  ) async {
    final index = _guestParkingReservations.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw const AppException('Guest parking reservation could not be found.');
    }
    final current = _guestParkingReservations[index];
    if (current.status != GuestParkingReservationStatus.reserved) {
      throw const AppException(
        'Only a reservation that has not been checked in can be cancelled.',
      );
    }
    final updated = GuestParkingReservation(
      id: current.id,
      visitorName: current.visitorName,
      phone: current.phone,
      vehicleMake: current.vehicleMake,
      vehicleColour: current.vehicleColour,
      licensePlate: current.licensePlate,
      spotId: current.spotId,
      spotLabel: current.spotLabel,
      arrivalAt: current.arrivalAt,
      expectedDepartureAt: current.expectedDepartureAt,
      status: GuestParkingReservationStatus.cancelled,
      checkedInAt: current.checkedInAt,
      checkedOutAt: current.checkedOutAt,
      cancelledAt: DateTime.now(),
      noShowAt: current.noShowAt,
      createdAt: current.createdAt,
    );
    _guestParkingReservations[index] = updated;
    return updated;
  }

  Future<ParkingSpace> updateVehicle(
    ParkingSpace space,
    String vehicle,
    String plate,
  ) async {
    if (vehicle.trim().isEmpty || plate.trim().isEmpty) {
      throw const AppException('Vehicle model and plate are required.');
    }
    for (final other in _spaces) {
      if (other.id != space.id && other.licensePlate == plate.trim()) {
        throw const AppException(
          'That plate is already registered in the building.',
        );
      }
    }
    final index = _spaces.indexWhere((item) => item.id == space.id);
    if (index == -1) {
      throw const AppException('Parking space could not be found.');
    }
    final updated = _spaces[index].copyWith(
      vehicle: vehicle.trim(),
      licensePlate: plate.trim().toUpperCase(),
      status: ParkingStatus.occupied,
    );
    _spaces[index] = updated;
    return updated;
  }

  ParkingSpace? _findSpace(String id) {
    for (final space in _spaces) {
      if (space.id == id) {
        return space;
      }
    }
    return null;
  }
}
