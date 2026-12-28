import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';
import '../../domain/entities/facility_reservation_status.dart';
import '../../domain/usecases/facility_usecases.dart';

class FacilityController extends GetxController {
  FacilityController(this.useCases);

  final FacilityUseCases useCases;
  final facilities = <Facility>[].obs;
  final reservations = <FacilityReservation>[].obs;
  final selectedFacility = Rxn<Facility>();

  /// Facilities API state for the booking screen. Nothing here is loaded on
  /// app startup: [startBooking] is called only when the booking screen opens.
  final availability = Rxn<FacilityAvailability>();
  final isAvailabilityLoading = false.obs;
  final availabilityError = RxnString();
  final selectedDate = RxnString();
  final selectedGuestCount = RxnInt();
  final selectedStartAt = RxnString();
  final selectedDurationMinutes = RxnInt();

  final isLoading = false.obs;

  /// Tracked separately from [isLoading] so the facilities grid is not blanked
  /// out while My Reservations refreshes.
  final isReservationsLoading = false.obs;
  final isBooking = false.obs;
  final errorMessage = RxnString();
  final reservationsError = RxnString();
  final bookingSuccess = Rxn<FacilityReservation>();

  int _availabilitySequence = 0;
  String? _lastAvailabilityRequestKey;
  String? _reservationIdempotencyKey;
  String? _reservationIdempotencySignature;

  List<String> get availableDates {
    final current = availability.value;
    if (current == null) return const <String>[];
    final dates = current.bookingWindow.dates;
    final selected = selectedDate.value;
    if (dates.isEmpty && selected != null) return <String>[selected];
    return dates;
  }

  int? get minCapacity => availability.value?.minCapacity;
  int? get maxCapacity => availability.value?.maxCapacity;

  FacilityAvailableStartTime? get selectedStartEntry =>
      availability.value?.startTimeAt(selectedStartAt.value);

  /// Only durations valid for the currently selected start time.
  List<int> get selectedStartDurations =>
      selectedStartEntry?.allowedDurationsMinutes ?? const <int>[];

  String get selectedDateLong {
    final parsed = FacilityLocalDate.tryParse(selectedDate.value);
    if (parsed == null) return 'Not selected';
    return AppDates.formatLong(parsed);
  }

  bool get canSubmitReservation {
    final facility = selectedFacility.value;
    final current = availability.value;
    final entry = selectedStartEntry;
    final date = selectedDate.value;
    final guest = selectedGuestCount.value;
    final duration = selectedDurationMinutes.value;
    if (facility == null ||
        current == null ||
        !current.isActive ||
        isAvailabilityLoading.value ||
        availabilityError.value != null ||
        date == null ||
        current.date != date ||
        guest == null ||
        !current.isValidGuestCount(guest) ||
        entry == null ||
        guest > entry.maxAvailableGuests ||
        duration == null) {
      return false;
    }
    return entry.allowedDurationsMinutes.contains(duration);
  }

  String? get submissionHint {
    final current = availability.value;
    if (selectedFacility.value == null) {
      return 'Choose a facility first.';
    }
    if (current == null) {
      return isAvailabilityLoading.value
          ? 'Loading availability...'
          : 'Load availability to continue.';
    }
    if (!current.isActive) {
      return 'This facility is not currently accepting reservations.';
    }
    if (isAvailabilityLoading.value) return 'Checking availability...';
    if (availabilityError.value != null) {
      return 'Availability could not be loaded. Retry to continue.';
    }
    final entry = selectedStartEntry;
    final guest = selectedGuestCount.value;
    if (entry != null && guest != null && guest > entry.maxAvailableGuests) {
      return 'Guest count exceeds capacity for this start time.';
    }
    if (selectedStartAt.value == null) {
      if (current.availableStartTimes.isEmpty) {
        return 'No start times are available for this date and guest count.';
      }
      return 'Select an available start time.';
    }
    if (selectedDurationMinutes.value == null) {
      return 'Select a duration.';
    }
    return null;
  }

  /// Reservations whose start instant is still ahead, soonest first.
  List<FacilityReservation> get upcomingReservations {
    final upcoming = reservations
        .where((reservation) => !isReservationPast(reservation))
        .toList();
    upcoming.sort((a, b) => reservationStart(a).compareTo(reservationStart(b)));
    return upcoming;
  }

  /// Reservations that have already happened, most recent first.
  List<FacilityReservation> get pastReservations {
    final past = reservations
        .where((reservation) => isReservationPast(reservation))
        .toList();
    past.sort((a, b) => reservationStart(b).compareTo(reservationStart(a)));
    return past;
  }

  @override
  void onInit() {
    super.onInit();
    loadFacilities();
  }

  Future<void> loadFacilities() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final loadedFacilities = await useCases.getFacilities();
      final loadedReservations = await useCases.getReservations();
      facilities.assignAll(loadedFacilities);
      reservations.assignAll(loadedReservations);
      final selected = selectedFacility.value;
      if (selected != null) {
        selectedFacility.value = _findFacility(selected.id) ?? selected;
      }
    } on AppException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = 'Unable to load facility information.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Reloads just the reservations, used by My Reservations. The facility list
  /// is left alone so opening the page never blanks the amenities grid.
  Future<void> loadReservations() async {
    isReservationsLoading.value = true;
    reservationsError.value = null;
    try {
      reservations.assignAll(await useCases.getReservations());
    } on AppException catch (error) {
      reservationsError.value = error.message;
    } catch (_) {
      reservationsError.value = 'Unable to load your reservations.';
    } finally {
      isReservationsLoading.value = false;
    }
  }

  void selectFacility(Facility facility) {
    selectedFacility.value = facility;
    _resetAvailability();
    bookingSuccess.value = null;
    errorMessage.value = null;
  }

  /// Opens the booking flow for [facility] without sending any date or guest
  /// count, so the server chooses the initial date.
  Future<void> startBooking({Facility? facility}) async {
    final target = facility ?? selectedFacility.value;
    if (target == null) return;
    selectedFacility.value = target;
    _resetAvailability();
    bookingSuccess.value = null;
    errorMessage.value = null;
    await _loadAvailability(force: true);
  }

  /// Retries the current availability selection (including the first load).
  Future<void> retryAvailability() => _loadAvailability(force: true);

  void selectDate(String date) {
    final current = availability.value;
    if (FacilityLocalDate.tryParse(date) == null) return;
    if (current != null && !current.bookingWindow.contains(date)) return;
    if (selectedDate.value == date) return;
    selectedDate.value = date;
    _clearStartAndDuration();
    errorMessage.value = null;
    _loadAvailability();
  }

  /// Validates [value] against the facility's API-provided capacity range and
  /// requests fresh availability for the new guest count.
  bool setGuestCount(int value) {
    final current = availability.value;
    if (current == null || !current.isValidGuestCount(value)) return false;
    if (selectedGuestCount.value == value) return true;
    selectedGuestCount.value = value;
    _clearStartAndDuration();
    errorMessage.value = null;
    _loadAvailability();
    return true;
  }

  bool incrementGuestCount() {
    final guest = selectedGuestCount.value;
    if (guest == null) return false;
    return setGuestCount(guest + 1);
  }

  bool decrementGuestCount() {
    final guest = selectedGuestCount.value;
    if (guest == null) return false;
    return setGuestCount(guest - 1);
  }

  /// Selects a backend-provided start time. Any previously selected duration
  /// belonged to a different start time and is cleared.
  void selectStartTime(String startAt) {
    if (isAvailabilityLoading.value || availabilityError.value != null) return;
    final current = availability.value;
    final entry = current?.startTimeAt(startAt);
    if (current == null || !current.isActive || entry == null) return;
    final guest = selectedGuestCount.value;
    if (guest != null && guest > entry.maxAvailableGuests) return;
    if (selectedStartAt.value == startAt) return;
    selectedStartAt.value = startAt;
    selectedDurationMinutes.value = null;
    errorMessage.value = null;
  }

  /// Selects a duration only when it belongs to the currently selected start.
  void selectDuration(int minutes) {
    if (isAvailabilityLoading.value || availabilityError.value != null) return;
    final entry = selectedStartEntry;
    if (entry == null || !entry.allowedDurationsMinutes.contains(minutes)) {
      return;
    }
    selectedDurationMinutes.value = minutes;
    errorMessage.value = null;
  }

  /// Submits the selected values to the backend, which revalidates final
  /// availability, capacity and conflicts.
  Future<FacilityReservation?> submitReservation() async {
    if (isBooking.value) return null;
    final facility = selectedFacility.value;
    final entry = selectedStartEntry;
    final date = selectedDate.value;
    final guest = selectedGuestCount.value;
    final duration = selectedDurationMinutes.value;
    if (facility == null ||
        !canSubmitReservation ||
        entry == null ||
        date == null ||
        guest == null ||
        duration == null) {
      errorMessage.value =
          submissionHint ?? 'Complete all reservation selections.';
      return null;
    }

    final request = FacilityReservationRequest(
      facilityId: facility.id,
      date: date,
      startAt: entry.startAt,
      durationMinutes: duration,
      guestCount: guest,
    );
    final signature =
        '${request.facilityId}|${request.date}|${request.startAt}|'
        '${request.durationMinutes}|${request.guestCount}';
    if (_reservationIdempotencyKey == null ||
        _reservationIdempotencySignature != signature) {
      _reservationIdempotencyKey = IdempotencyKey.generate();
      _reservationIdempotencySignature = signature;
    }

    isBooking.value = true;
    errorMessage.value = null;
    try {
      final created = await useCases.createReservation(
        request,
        idempotencyKey: _reservationIdempotencyKey!,
      );
      reservations.insert(0, created);
      bookingSuccess.value = created;
      _reservationIdempotencyKey = null;
      _reservationIdempotencySignature = null;
      return created;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to complete the reservation.';
      return null;
    } finally {
      isBooking.value = false;
    }
  }

  Facility? facilityById(String id) => _findFacility(id);

  Future<void> _loadAvailability({bool force = false}) async {
    final facility = selectedFacility.value;
    if (facility == null) return;
    final date = selectedDate.value;
    final guest = selectedGuestCount.value;
    final requestKey =
        '${facility.id}|${date ?? ''}|${guest?.toString() ?? ''}';
    if (!force && requestKey == _lastAvailabilityRequestKey) return;
    _lastAvailabilityRequestKey = requestKey;

    final sequence = ++_availabilitySequence;
    isAvailabilityLoading.value = true;
    availabilityError.value = null;
    try {
      final response = await useCases.getAvailability(
        facility.id,
        date: date,
        guestCount: guest,
      );
      if (sequence != _availabilitySequence) return;

      availability.value = response;
      // The backend owns the selected date, including the initial request.
      selectedDate.value = response.date;
      final currentGuest = selectedGuestCount.value;
      if (currentGuest == null || !response.isValidGuestCount(currentGuest)) {
        selectedGuestCount.value = response.minCapacity;
      }

      final entry = response.startTimeAt(selectedStartAt.value);
      final activeGuest = selectedGuestCount.value;
      if (entry == null ||
          (activeGuest != null && activeGuest > entry.maxAvailableGuests)) {
        selectedStartAt.value = null;
        selectedDurationMinutes.value = null;
      } else {
        final duration = selectedDurationMinutes.value;
        if (duration != null &&
            !entry.allowedDurationsMinutes.contains(duration)) {
          selectedDurationMinutes.value = null;
        }
      }
    } on AppException catch (error) {
      if (sequence != _availabilitySequence) return;
      availabilityError.value = error.message;
      _clearStartAndDuration();
    } catch (_) {
      if (sequence != _availabilitySequence) return;
      availabilityError.value = 'Unable to load availability.';
      _clearStartAndDuration();
    } finally {
      if (sequence == _availabilitySequence) {
        isAvailabilityLoading.value = false;
      }
    }
  }

  void _resetAvailability() {
    _availabilitySequence++;
    _lastAvailabilityRequestKey = null;
    availability.value = null;
    availabilityError.value = null;
    isAvailabilityLoading.value = false;
    selectedDate.value = null;
    selectedGuestCount.value = null;
    selectedStartAt.value = null;
    selectedDurationMinutes.value = null;
  }

  void _clearStartAndDuration() {
    selectedStartAt.value = null;
    selectedDurationMinutes.value = null;
  }

  Facility? _findFacility(String id) {
    for (final facility in facilities) {
      if (facility.id == id) {
        return facility;
      }
    }
    return null;
  }
}
