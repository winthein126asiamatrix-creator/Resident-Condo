import '../../domain/entities/facility_availability.dart';
import '../models/facility_model.dart';

class FacilityLocalDataSource {
  FacilityLocalDataSource()
    : _facilities = List<FacilityModel>.of(_initialFacilities),
      _reservations = List<FacilityReservationModel>.of(_seedReservations());

  final List<FacilityModel> _facilities;
  final List<FacilityReservationModel> _reservations;

  static final List<FacilityModel> _initialFacilities = [
    const FacilityModel(
      id: 'facility-gym',
      name: 'Fitness Centre',
      imagePath: 'assets/images/amenities/gym.jpg',
      location: 'Level 3 · Tower A',
      description: 'A bright, fully equipped fitness centre with cardio, strength and functional training zones.',
      rules: 'Please wear indoor shoes and wipe down equipment after use.',
      openingHours: '6:00 AM – 10:00 PM',
      capacity: 24,
    ),
    const FacilityModel(
      id: 'facility-pool',
      name: 'Swimming Pool',
      imagePath: 'assets/images/amenities/swimming_pool.jpg',
      location: 'Rooftop · Tower A',
      description: 'A temperature-controlled pool with a quiet lounge and sunset views over the city.',
      rules: 'Children must be accompanied by an adult. No glass containers.',
      openingHours: '7:00 AM – 9:00 PM',
      capacity: 18,
    ),
    const FacilityModel(
      id: 'facility-function',
      name: 'Function Room',
      imagePath: 'assets/images/amenities/function_room.jpg',
      location: 'Level 1 · Clubhouse',
      description: 'A flexible event space for private celebrations and community gatherings.',
      rules:
          'Bookings are limited to four hours. Leave the room clean after use.',
      openingHours: '9:00 AM – 11:00 PM',
      capacity: 60,
    ),
    const FacilityModel(
      id: 'facility-meeting',
      name: 'Meeting Room',
      imagePath: 'assets/images/amenities/meeting_room.jpg',
      location: 'Level 2 · Tower A',
      description: 'A quiet, professional room for resident meetings and small working groups.',
      rules: 'Please keep the room tidy and avoid bookings over three hours.',
      openingHours: '8:00 AM – 9:00 PM',
      capacity: 12,
    ),
    const FacilityModel(
      id: 'facility-bbq',
      name: 'Rooftop BBQ',
      imagePath: 'assets/images/amenities/bbq_area.jpg',
      location: 'Rooftop · Tower B',
      description: 'A communal terrace with grills and covered seating for relaxed gatherings.',
      rules: 'One grill per group. Please clean your area after use.',
      openingHours: '11:00 AM – 11:00 PM',
      capacity: 20,
    ),
    const FacilityModel(
      id: 'facility-tennis',
      name: 'Tennis Court',
      imagePath: 'assets/images/amenities/tennis_court.jpg',
      location: 'Garden Level · Tower B',
      description: 'A reservable outdoor court for singles or doubles matches.',
      rules: 'Court use is limited to 60 minutes. Proper tennis shoes are required.',
      openingHours: '7:00 AM – 9:00 PM',
      capacity: 4,
    ),
  ];

  /// Seeded relative to today so the list has upcoming and past records.
  static List<FacilityReservationModel> _seedReservations() {
    final now = DateTime.now();
    String dateAt(int offset) => FacilityLocalDate.format(
      DateTime.utc(now.year, now.month, now.day + offset),
    );
    String instantAt(int offset, int hour, int minute) =>
        '${dateAt(offset)}T${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}:00+06:30';
    final created = '${dateAt(-1)}T09:00:00+06:30';

    return [
      FacilityReservationModel(
        id: 'RES-001',
        reference: 'RES-001',
        facilityId: 'facility-gym',
        facilityName: 'Fitness Centre',
        date: dateAt(-4),
        startAt: instantAt(-4, 18, 0),
        endAt: instantAt(-4, 19, 0),
        durationMinutes: 60,
        guestCount: 1,
        timezone: 'Asia/Yangon',
        status: 'completed',
        createdAt: created,
      ),
      FacilityReservationModel(
        id: 'RES-002',
        reference: 'RES-002',
        facilityId: 'facility-bbq',
        facilityName: 'Rooftop BBQ',
        date: dateAt(3),
        startAt: instantAt(3, 17, 0),
        endAt: instantAt(3, 19, 0),
        durationMinutes: 120,
        guestCount: 6,
        timezone: 'Asia/Yangon',
        status: 'pending',
        createdAt: created,
      ),
    ];
  }

  Future<List<FacilityModel>> getFacilities() async {
    return List<FacilityModel>.unmodifiable(_facilities);
  }

  Future<FacilityModel?> getFacility(String id) async {
    for (final facility in _facilities) {
      if (facility.id == id) {
        return facility;
      }
    }
    return null;
  }

  Future<List<FacilityReservationModel>> getReservations() async {
    return List<FacilityReservationModel>.unmodifiable(_reservations);
  }
}
