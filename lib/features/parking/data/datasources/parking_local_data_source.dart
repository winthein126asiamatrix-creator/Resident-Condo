import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/parking.dart';

/// In-memory demo parking data for the resident-facing Parking feature.
///
/// This is the only place demo records live: Odoo responses can replace these
/// methods later without touching the controller or the UI.
class ParkingLocalDataSource {
  ParkingLocalDataSource({DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _slots = List.of(_demoSlots),
      _vehicles = List.of(_demoVehicles),
      _requests = List.of(_demoRequests((now ?? DateTime.now)()));

  final DateTime Function() _now;
  final List<ParkingSlot> _slots;
  final List<ResidentVehicle> _vehicles;
  final List<VisitorParkingRequest> _requests;

  static const List<ParkingSlot> _demoSlots = <ParkingSlot>[
    ParkingSlot(
      id: 'slot-p01',
      number: 'P-01',
      location: 'Basement 1 · Zone A',
      status: ParkingSlotStatus.occupied,
      note: 'Near the B1 lift lobby.',
    ),
    ParkingSlot(
      id: 'slot-p02',
      number: 'P-02',
      location: 'Basement 1 · Zone A',
      status: ParkingSlotStatus.available,
    ),
    ParkingSlot(
      id: 'slot-p03',
      number: 'P-03',
      location: 'Basement 2 · Zone C',
      status: ParkingSlotStatus.available,
    ),
  ];

  static const List<ResidentVehicle> _demoVehicles = <ResidentVehicle>[
    ResidentVehicle(
      id: 'vehicle-1',
      type: ResidentVehicleType.car,
      brand: 'Toyota',
      model: 'Camry',
      color: 'Pearl White',
      licensePlate: 'YGN 1A-1234',
      year: '2022',
      isPrimary: true,
    ),
    ResidentVehicle(
      id: 'vehicle-2',
      type: ResidentVehicleType.car,
      brand: 'Honda',
      model: 'Civic',
      color: 'Midnight Blue',
      licensePlate: 'YGN 2B-5678',
      year: '2020',
    ),
  ];

  static List<VisitorParkingRequest> _demoRequests(DateTime now) {
    final today = VisitorParkingRules.dateOnly(now);
    DateTime day(int offset) => today.add(Duration(days: offset));
    return <VisitorParkingRequest>[
      VisitorParkingRequest(
        id: 'visitor-parking-001',
        visitorName: 'Aung Min Thu',
        phone: '09 421 556 789',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Suzuki Swift',
        color: 'Red',
        licensePlate: 'YGN 3C-4412',
        visitDate: day(1),
        startTime: '10:00',
        endTime: '14:00',
        purpose: 'Family visit',
        status: VisitorRequestStatus.pending,
        requestedOn: day(-1),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-002',
        visitorName: 'Su Myat Noe',
        phone: '09 778 120 334',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Mazda 3',
        color: 'Grey',
        licensePlate: 'YGN 5D-9021',
        visitDate: day(3),
        startTime: '18:00',
        endTime: '21:00',
        purpose: 'Dinner with family',
        status: VisitorRequestStatus.approved,
        assignedSlot: 'V-07',
        requestedOn: day(-2),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-003',
        visitorName: 'Kyaw Htet',
        phone: '09 555 002 118',
        vehicleType: ResidentVehicleType.van,
        brandModel: 'Toyota Hiace',
        color: 'White',
        licensePlate: 'YGN 6G-7788',
        visitDate: day(0),
        startTime: '09:00',
        endTime: '18:00',
        purpose: 'Moving furniture',
        status: VisitorRequestStatus.active,
        assignedSlot: 'V-01',
        requestedOn: day(-1),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-004',
        visitorName: 'Ko Zaw Lin',
        phone: '09 255 671 002',
        vehicleType: ResidentVehicleType.motorcycle,
        brandModel: 'Honda Wave',
        color: 'Black',
        licensePlate: 'YGN 8E-1150',
        visitDate: day(-7),
        startTime: '09:00',
        endTime: '11:00',
        status: VisitorRequestStatus.completed,
        assignedSlot: 'V-02',
        requestedOn: day(-8),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-005',
        visitorName: 'Hnin Wai',
        phone: '09 300 418 776',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Toyota Vitz',
        color: 'Silver',
        licensePlate: 'YGN 4F-3307',
        visitDate: day(-3),
        startTime: '13:00',
        endTime: '16:00',
        status: VisitorRequestStatus.cancelled,
        requestedOn: day(-4),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-006',
        visitorName: 'Nyi Nyi',
        phone: '09 111 222 333',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Kia Morning',
        color: 'Blue',
        licensePlate: 'YGN 9H-2210',
        visitDate: day(-10),
        startTime: '08:00',
        endTime: '10:00',
        status: VisitorRequestStatus.rejected,
        requestedOn: day(-11),
      ),
      VisitorParkingRequest(
        id: 'visitor-parking-007',
        visitorName: 'Mya Mya',
        phone: '09 444 555 666',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Nissan Leaf',
        color: 'Green',
        licensePlate: 'YGN 7K-1188',
        visitDate: day(-14),
        startTime: '15:00',
        endTime: '17:00',
        status: VisitorRequestStatus.expired,
        assignedSlot: 'V-05',
        requestedOn: day(-15),
      ),
    ];
  }

  Future<List<ParkingSlot>> getMySlots() async => List.unmodifiable(_slots);

  Future<List<ResidentVehicle>> getMyVehicles() async =>
      List.unmodifiable(_vehicles);

  Future<List<VisitorParkingRequest>> getVisitorRequests() async =>
      List.unmodifiable(_requests);

  /// Creates a pending request. No slot is assigned here: management does that
  /// after approval, and residents never choose one.
  Future<VisitorParkingRequest> registerVisitorParking(
    VisitorParkingRequest request,
  ) async {
    final validation = VisitorParkingRules.validate(
      visitorName: request.visitorName,
      phone: request.phone,
      brandModel: request.brandModel,
      color: request.color,
      licensePlate: request.licensePlate,
      visitDate: request.visitDate,
      startTime: request.startTime,
      endTime: request.endTime,
      now: _now(),
    );
    if (validation != null) {
      throw AppException(validation);
    }

    final created = VisitorParkingRequest(
      id: 'visitor-parking-${_now().microsecondsSinceEpoch}',
      visitorName: request.visitorName.trim(),
      phone: request.phone.trim(),
      vehicleType: request.vehicleType,
      brandModel: request.brandModel.trim(),
      color: request.color.trim(),
      licensePlate: request.licensePlate.trim().toUpperCase(),
      visitDate: VisitorParkingRules.dateOnly(request.visitDate),
      startTime: request.startTime,
      endTime: request.endTime,
      purpose: request.purpose.trim(),
      status: VisitorRequestStatus.pending,
      requestedOn: _now(),
    );
    _requests.insert(0, created);
    return created;
  }

  /// Cancels an existing request in place, never creating a duplicate.
  Future<VisitorParkingRequest> cancelVisitorParking(
    VisitorParkingRequest request,
  ) async {
    final index = _requests.indexWhere((item) => item.id == request.id);
    if (index == -1) {
      throw const AppException('Parking request could not be found.');
    }
    if (!_requests[index].status.isCancellable) {
      throw const AppException(
        'Only pending or approved requests can be cancelled.',
      );
    }
    final updated = _requests[index].copyWith(
      status: VisitorRequestStatus.cancelled,
    );
    _requests[index] = updated;
    return updated;
  }
}
