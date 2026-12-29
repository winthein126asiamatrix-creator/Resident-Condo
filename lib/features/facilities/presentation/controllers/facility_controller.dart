import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/network/refresh_registry.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/app_timezone.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';
import '../../domain/entities/facility_reservation_status.dart';
import '../../domain/usecases/facility_usecases.dart';

class FacilityController extends GetxController {
  FacilityController(this.useCases);

  /// The registry key this controller re-fetches the catalogue under.
  static const String screen = 'facilities';

  /// The registry key this controller re-fetches known reservations under.
  static const String reservationsScreen = 'facilities-reservations';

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
  final isShowingCachedData = false.obs;
  final isFacilityDetailLoading = false.obs;
  final facilityDetailError = RxnString();

  /// Tracked separately from [isLoading] so the facilities grid is not blanked
  /// out while My Reservations refreshes.
  final isReservationsLoading = false.obs;
  final isShowingCachedReservations = false.obs;
  final isReservationDetailLoading = false.obs;
  final reservationDetailError = RxnString();
  final isBooking = false.obs;
  final isCancelling = false.obs;
  final cancelError = RxnString();
  final errorMessage = RxnString();
  final reservationsError = RxnString();
  final bookingSuccess = Rxn<FacilityReservation>();

  Worker? _sessionWorker;
  int? _loadedForUserId;
  int _accountGeneration = 0;
  bool _hasFacilitiesData = false;
  bool _hasReservationsData = false;
  Future<void>? _loadFacilitiesInFlight;
  Future<void>? _loadReservationsInFlight;

  int _availabilitySequence = 0;
  String? _lastAvailabilityRequestKey;
  String? _reservationIdempotencyKey;
  String? _reservationIdempotencySignature;

  SessionController? get _session => Get.isRegistered<SessionController>()
      ? Get.find<SessionController>()
      : null;

  RefreshRegistry? get _registry =>
      Get.isRegistered<RefreshRegistry>() ? Get.find<RefreshRegistry>() : null;

  ConnectivityService? get _connectivity => Get.isRegistered<ConnectivityService>()
      ? Get.find<ConnectivityService>()
      : null;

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

  /// Sum of the `reservation_count` values reported by the Facilities API.
  int get totalReservationCount => facilities.fold<int>(
    0,
    (total, facility) => total + (facility.reservationCount ?? 0),
  );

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
    _registry?.register(screen, loadFacilities);
    _registry?.register(reservationsScreen, loadReservations);
    final session = _session;
    if (session == null) {
      // No session graph (e.g. a unit test): keep the eager behaviour.
      loadFacilities();
      return;
    }
    // Wait for `/me` to publish the authenticated user before calling the
    // Facilities API. Loading from onInit would run at app start, before the
    // session is restored, and the request would be rejected with a 401.
    _sessionWorker = ever(session.session, (resident) {
      final userId = resident?.user.id;
      if (userId == null) {
        _loadedForUserId = null;
        _resetForAccount();
        return;
      }
      if (_loadedForUserId == userId) return;
      final switchingAccount =
          _loadedForUserId != null && _loadedForUserId != userId;
      _loadedForUserId = userId;
      if (switchingAccount) {
        _resetForAccount();
      }
      loadFacilities();
    });
    final userId = session.currentUser?.id;
    if (userId != null) {
      _loadedForUserId = userId;
      loadFacilities();
    }
  }

  @override
  void onClose() {
    _sessionWorker?.dispose();
    _registry?.unregister(screen);
    _registry?.unregister(reservationsScreen);
    super.onClose();
  }

  Future<void> loadFacilities() {
    final existing = _loadFacilitiesInFlight;
    if (existing != null) return existing;
    final future = _loadFacilities();
    _loadFacilitiesInFlight = future;
    return future.whenComplete(() {
      if (identical(_loadFacilitiesInFlight, future)) {
        _loadFacilitiesInFlight = null;
      }
    });
  }

  Future<void> _loadFacilities() async {
    final generation = _accountGeneration;
    isLoading.value = true;
    errorMessage.value = null;

    if (!_hasFacilitiesData) {
      await _hydrateFacilitiesFromCache();
      if (generation != _accountGeneration) return;
    }

    // With a cached snapshot and a radio that is already offline, keep what is
    // on screen and let the reconnect worker refresh it later.
    if (_connectivity?.isOnline.value == false && _hasFacilitiesData) {
      isShowingCachedData.value = true;
      _registry?.markStale(screen);
      isLoading.value = false;
      return;
    }

    try {
      final loaded = await useCases.getFacilities();
      if (generation != _accountGeneration) return;
      facilities.assignAll(loaded);
      _hasFacilitiesData = true;
      isShowingCachedData.value = false;
      _refreshSelectedFacility();
      _registry?.markFresh(screen);
    } on AppException catch (error) {
      if (generation != _accountGeneration) return;
      _handleFacilitiesFailure(error);
    } catch (_) {
      if (generation != _accountGeneration) return;
      _handleFacilitiesFailure(
        null,
        fallback: 'Unable to load facility information.',
      );
    } finally {
      if (generation == _accountGeneration) {
        isLoading.value = false;
      }
    }
  }

  Future<void> _hydrateFacilitiesFromCache() async {
    try {
      final cached = await useCases.getCachedFacilities();
      if (cached == null) return;
      facilities.assignAll(cached);
      _hasFacilitiesData = true;
      _refreshSelectedFacility();
    } catch (_) {
      // The cache is only a head start; a broken row must not stop the request.
    }
  }

  void _handleFacilitiesFailure(Object? error, {String? fallback}) {
    if (_hasFacilitiesData) {
      isShowingCachedData.value = true;
    } else {
      errorMessage.value = error is AppException
          ? error.message
          : (fallback ?? 'Unable to load facility information.');
    }
    if (error is ApiException && error.isRetryable) {
      _registry?.markStale(screen);
    }
  }

  /// Loads the authoritative facility record through the detail endpoint.
  Future<Facility?> loadFacilityDetail(String id) async {
    final generation = _accountGeneration;
    isFacilityDetailLoading.value = true;
    facilityDetailError.value = null;
    try {
      final loaded = await useCases.getFacility(id);
      if (generation != _accountGeneration) return null;
      final index = facilities.indexWhere((item) => item.id == loaded.id);
      if (index >= 0) {
        facilities[index] = loaded;
      }
      final selected = selectedFacility.value;
      if (selected != null && selected.id == loaded.id) {
        selectedFacility.value = loaded;
      }
      return loaded;
    } on AppException catch (error) {
      if (generation != _accountGeneration) return null;
      facilityDetailError.value = error.message;
      return null;
    } catch (_) {
      if (generation != _accountGeneration) return null;
      facilityDetailError.value = 'Unable to load facility details.';
      return null;
    } finally {
      if (generation == _accountGeneration) {
        isFacilityDetailLoading.value = false;
      }
    }
  }

  /// Refreshes the account's known reservations through the detail endpoint.
  ///
  /// There is no reservation list endpoint, so this only re-fetches ids this
  /// app already received from the API. Cached copies stay visible, with the
  /// cached-data notice, when the network request fails.
  Future<void> loadReservations() {
    final existing = _loadReservationsInFlight;
    if (existing != null) return existing;
    final future = _loadReservations();
    _loadReservationsInFlight = future;
    return future.whenComplete(() {
      if (identical(_loadReservationsInFlight, future)) {
        _loadReservationsInFlight = null;
      }
    });
  }

  Future<void> _loadReservations() async {
    final generation = _accountGeneration;
    isReservationsLoading.value = true;
    reservationsError.value = null;
    try {
      final cached = await useCases.getCachedReservations();
      if (generation != _accountGeneration) return;
      if (cached != null) {
        reservations.assignAll(cached);
        _hasReservationsData = true;
      }

      if (_connectivity?.isOnline.value == false && _hasReservationsData) {
        isShowingCachedReservations.value = true;
        _registry?.markStale(reservationsScreen);
        return;
      }

      final result = await useCases.refreshReservations();
      if (generation != _accountGeneration) return;
      reservations.assignAll(result.reservations);
      _hasReservationsData = true;
      isShowingCachedReservations.value = result.warning != null;
      if (result.warning != null) {
        _registry?.markStale(reservationsScreen);
      } else {
        _registry?.markFresh(reservationsScreen);
      }
    } on AppException catch (error) {
      if (generation != _accountGeneration) return;
      _handleReservationsFailure(error);
    } catch (_) {
      if (generation != _accountGeneration) return;
      _handleReservationsFailure(null);
    } finally {
      if (generation == _accountGeneration) {
        isReservationsLoading.value = false;
      }
    }
  }

  void _handleReservationsFailure(Object? error, {String? fallback}) {
    final message = error is AppException
        ? error.message
        : (fallback ?? 'Unable to load your reservations.');
    if (_hasReservationsData || reservations.isNotEmpty) {
      isShowingCachedReservations.value = true;
    } else {
      reservationsError.value = message;
    }
    if (error is ApiException && error.isRetryable) {
      _registry?.markStale(reservationsScreen);
    }
  }

  /// Loads one reservation through `GET /facility-reservations/{id}`.
  Future<FacilityReservation?> loadReservationDetail(String id) async {
    final generation = _accountGeneration;
    isReservationDetailLoading.value = true;
    reservationDetailError.value = null;
    try {
      final loaded = await useCases.getReservation(id);
      if (generation != _accountGeneration) return null;
      _upsertReservationInList(loaded);
      return loaded;
    } on AppException catch (error) {
      if (generation != _accountGeneration) return null;
      reservationDetailError.value = error.message;
      return null;
    } catch (_) {
      if (generation != _accountGeneration) return null;
      reservationDetailError.value = 'Unable to load reservation details.';
      return null;
    } finally {
      if (generation == _accountGeneration) {
        isReservationDetailLoading.value = false;
      }
    }
  }

  /// Cancels through the API and merges the partial response with the known
  /// reservation. State only changes after the backend confirms the cancel.
  Future<FacilityReservation?> cancelReservation(
    FacilityReservation reservation,
  ) async {
    if (isCancelling.value) return null;
    final generation = _accountGeneration;
    isCancelling.value = true;
    cancelError.value = null;
    try {
      final updated = await useCases.cancelReservation(reservation);
      if (generation != _accountGeneration) return null;
      _upsertReservationInList(updated);
      return updated;
    } on AppException catch (error) {
      if (generation != _accountGeneration) return null;
      cancelError.value = error.message;
      if (error is ApiException &&
          (error.isNotCancellable || error.statusCode == 409)) {
        await _refreshReservationQuietly(reservation.id);
      }
      return null;
    } catch (_) {
      if (generation != _accountGeneration) return null;
      cancelError.value = 'Unable to cancel the reservation.';
      return null;
    } finally {
      if (generation == _accountGeneration) {
        isCancelling.value = false;
      }
    }
  }

  FacilityReservation? reservationById(String id) {
    for (final reservation in reservations) {
      if (reservation.id == id) return reservation;
    }
    return null;
  }

  Future<void> _refreshReservationQuietly(String id) async {
    try {
      final loaded = await useCases.getReservation(id);
      _upsertReservationInList(loaded);
    } catch (_) {
      // Keep the existing record; the cancel error is already surfaced.
    }
  }

  void _upsertReservationInList(FacilityReservation reservation) {
    final index = reservations.indexWhere(
      (item) => item.id == reservation.id,
    );
    if (index >= 0) {
      reservations[index] = reservation;
    } else {
      reservations.insert(0, reservation);
    }
  }

  void selectFacility(Facility facility) {
    selectedFacility.value = facility;
    _resetAvailability();
    bookingSuccess.value = null;
    errorMessage.value = null;
  }

  /// Opens the booking flow for [facility]. The first availability request
  /// sends today's date in the facility timezone and the minimum guest count.
  Future<void> startBooking({Facility? facility}) async {
    final target = facility ?? selectedFacility.value;
    if (target == null) return;
    selectedFacility.value = target;
    _resetAvailability();
    bookingSuccess.value = null;
    errorMessage.value = null;
    selectedDate.value = AppTimezone.todayDateInZone(target.timeZone);
    selectedGuestCount.value = _defaultGuestCount(target);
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

  /// Revalidates availability immediately before submitting, then sends the
  /// booking request with an idempotency key tied to the exact payload.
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

    isBooking.value = true;
    errorMessage.value = null;
    try {
      // Never trust a widget-captured slot: revalidate availability first.
      await _loadAvailability(force: true);
      // Preserve the resident's selected date and guest count across the
      // revalidation check.
      selectedDate.value = date;
      selectedGuestCount.value = guest;

      if (availabilityError.value != null) {
        errorMessage.value = availabilityError.value;
        _clearStartAndDuration();
        return null;
      }
      final stillValid =
          canSubmitReservation &&
          selectedDate.value == request.date &&
          selectedStartAt.value == request.startAt &&
          selectedDurationMinutes.value == request.durationMinutes &&
          selectedGuestCount.value == request.guestCount;
      if (!stillValid) {
        errorMessage.value =
            'That start time or duration is no longer available. Choose another.';
        _clearStartAndDuration();
        return null;
      }

      final signature =
          '${request.facilityId}|${request.date}|${request.startAt}|'
          '${request.durationMinutes}|${request.guestCount}';
      if (_reservationIdempotencyKey == null ||
          _reservationIdempotencySignature != signature) {
        _reservationIdempotencyKey = IdempotencyKey.generate();
        _reservationIdempotencySignature = signature;
      }

      final created = await useCases.createReservation(
        request,
        idempotencyKey: _reservationIdempotencyKey!,
      );
      _upsertReservationInList(created);
      bookingSuccess.value = created;
      _reservationIdempotencyKey = null;
      _reservationIdempotencySignature = null;
      return created;
    } on ApiException catch (error) {
      errorMessage.value = error.message;
      if (error.statusCode == 409 || error.statusCode == 422) {
        // Keep the selected date and guest count; only the now-invalid start
        // time and duration are cleared while availability is refreshed.
        await _refreshAfterBookingConflict();
        errorMessage.value = error.message;
      }
      return null;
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

  Future<void> _refreshAfterBookingConflict() async {
    final keepDate = selectedDate.value;
    final keepGuest = selectedGuestCount.value;
    _clearStartAndDuration();
    await _loadAvailability(force: true);
    if (keepDate != null) selectedDate.value = keepDate;
    if (keepGuest != null) selectedGuestCount.value = keepGuest;
    _clearStartAndDuration();
  }

  Facility? facilityById(String id) => _findFacility(id);

  Future<void> _loadAvailability({bool force = false}) async {
    final facility = selectedFacility.value;
    if (facility == null) return;
    final date =
        selectedDate.value ?? AppTimezone.todayDateInZone(facility.timeZone);
    final guest = selectedGuestCount.value ?? _defaultGuestCount(facility);
    selectedDate.value = date;
    selectedGuestCount.value = guest;
    final requestKey = '${facility.id}|$date|$guest';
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

  static int _defaultGuestCount(Facility facility) {
    final max = facility.maxCapacity < 1 ? 1 : facility.maxCapacity;
    final min = facility.minCapacity < 1 ? 1 : facility.minCapacity;
    return min > max ? max : min;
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
      if (facility.id == id) return facility;
    }
    return null;
  }

  void _refreshSelectedFacility() {
    final selected = selectedFacility.value;
    if (selected == null) return;
    selectedFacility.value = _findFacility(selected.id) ?? selected;
  }

  /// Clears everything that belonged to the previous resident.
  void _resetForAccount() {
    _accountGeneration++;
    _loadFacilitiesInFlight = null;
    _loadReservationsInFlight = null;
    facilities.clear();
    reservations.clear();
    selectedFacility.value = null;
    bookingSuccess.value = null;
    _hasFacilitiesData = false;
    _hasReservationsData = false;
    isShowingCachedData.value = false;
    isShowingCachedReservations.value = false;
    isFacilityDetailLoading.value = false;
    isReservationDetailLoading.value = false;
    facilityDetailError.value = null;
    reservationDetailError.value = null;
    cancelError.value = null;
    errorMessage.value = null;
    reservationsError.value = null;
    _reservationIdempotencyKey = null;
    _reservationIdempotencySignature = null;
    _resetAvailability();
  }
}
