import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../data/datasources/my_parking_local_data_source.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking.dart';
import '../../domain/usecases/parking_usecases.dart';

class ParkingController extends GetxController {
  ParkingController(
    this.useCases, {
    MyParkingLocalDataSource? myParkingCache,
    SessionController? sessionController,
  }) : _myParkingCache = myParkingCache,
       _sessionController = sessionController;

  final ParkingUseCases useCases;
  final MyParkingLocalDataSource? _myParkingCache;
  final SessionController? _sessionController;

  final spaces = <ParkingSpace>[].obs;
  final events = <ParkingEvent>[].obs;
  final guestParkingReservations = <GuestParkingReservation>[].obs;

  /// Additional Parking Requests (management approval workflow).
  final slotRequests = <ParkingSlotRequest>[].obs;

  /// The resident's parking allocations from `GET /parking/my`.
  final myParking = Rxn<MyParkingResponse>();
  final isMyParkingLoading = false.obs;
  final myParkingError = RxnString();

  /// Availability entries for the range currently selected in the guest
  /// vehicle parking form.
  final parkingAvailability = <ParkingAvailabilityEntry>[].obs;

  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final isSubmittingSlotRequest = false.obs;
  final errorMessage = RxnString();

  Future<MyParkingResponse?>? _myParkingInFlight;
  int _myParkingSeq = 0;

  SessionController? get _session =>
      _sessionController ??
      (Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null);

  int? get _currentUserId => _session?.currentUser?.id;

  @override
  void onInit() {
    super.onInit();
    loadParking();
    loadMyParking();
  }

  /// Number of allocated parking spaces for the resident.
  int get assignedParkingCount => myParking.value?.allocations.length ?? 0;

  /// Maximum visit duration reported by the backend.
  ///
  /// Not used for validation: how `max_visit_hours` applies to Guest Parking
  /// reservations still needs a confirmed product/backend rule.
  int? get maxVisitHours => myParking.value?.maxVisitHours;

  /// Loads `GET /parking/my`, reusing an in-flight request and the
  /// account-scoped cache.
  ///
  /// Previously loaded data is kept on failure, so a refresh error never
  /// turns into an empty allocation list.
  Future<MyParkingResponse?> loadMyParking({bool force = false}) async {
    final existing = _myParkingInFlight;
    if (existing != null) return existing;
    final userId = _currentUserId;
    final seq = ++_myParkingSeq;
    final future = _runMyParking(seq, userId, force);
    _myParkingInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_myParkingInFlight, future)) _myParkingInFlight = null;
    }
  }

  Future<MyParkingResponse?> _runMyParking(
    int seq,
    int? userId,
    bool force,
  ) async {
    try {
      if (!force && myParking.value == null) {
        final cached = await _myParkingCache?.read(userId);
        if (cached != null && seq == _myParkingSeq) {
          myParking.value = cached;
        }
      }
      if (seq != _myParkingSeq) return myParking.value;
      isMyParkingLoading.value = true;
      myParkingError.value = null;

      final data = await useCases.getMyParking();
      if (seq != _myParkingSeq) return myParking.value;
      // A response for a previous account must never be adopted.
      if (userId != _currentUserId) return myParking.value;
      myParking.value = data;
      await _myParkingCache?.save(userId, data);
      return data;
    } on AppException catch (error) {
      if (seq == _myParkingSeq && userId == _currentUserId) {
        myParkingError.value = error.message;
      }
      return myParking.value;
    } catch (_) {
      if (seq == _myParkingSeq && userId == _currentUserId) {
        myParkingError.value = 'Unable to load your parking spaces.';
      }
      return myParking.value;
    } finally {
      if (seq == _myParkingSeq) {
        isMyParkingLoading.value = false;
      }
    }
  }

  /// Drops the in-memory allocations (and their cache) on sign-out.
  void clear() {
    _myParkingSeq++;
    _myParkingInFlight = null;
    myParking.value = null;
    myParkingError.value = null;
    isMyParkingLoading.value = false;
    _myParkingCache?.clear();
  }

  int get availableCount =>
      spaces.where((space) => space.status == ParkingStatus.available).length;

  int get activeGuestParkingReservations => guestParkingReservations
      .where((reservation) => !reservation.isResolved)
      .length;

  /// Additional slots management has approved so far.
  ///
  /// Pending and rejected requests deliberately add nothing: the entitlement
  /// only grows after approval.
  int get approvedExtraSlots => slotRequests
      .where((request) => request.status.addsToEntitlement)
      .fold(0, (total, request) => total + request.requestedSlots);

  /// Latest-first preview for the Parking page, capped at three.
  ///
  /// Sorts a copy, so the full list keeps its source order on the detail page.
  /// No API call is made: the requests are already loaded.
  List<ParkingSlotRequest> get recentSlotRequests {
    final indexed = slotRequests.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.requestDate.compareTo(a.$2.requestDate);
        // Equal dates keep the source order so the preview is deterministic.
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return <ParkingSlotRequest>[for (final entry in indexed) entry.$2]
        .take(3)
        .toList();
  }

  ParkingSlotRequest? slotRequestById(String id) {
    for (final request in slotRequests) {
      if (request.id == id) return request;
    }
    return null;
  }

  /// Latest-first guest reservation preview for the Parking page, capped at
  /// three. The full list stays available on the reservations page.
  List<GuestParkingReservation> get recentGuestParkingReservations {
    final indexed = guestParkingReservations.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.createdAt.compareTo(a.$2.createdAt);
        // Equal dates keep the source order so the preview is deterministic.
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return <GuestParkingReservation>[for (final entry in indexed) entry.$2]
        .take(3)
        .toList();
  }

  Future<void> loadParking() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      spaces.assignAll(await useCases.getSpaces());
      events.assignAll(await useCases.getEvents());
      guestParkingReservations.assignAll(
        await useCases.getGuestParkingReservations(),
      );
      slotRequests.assignAll(await useCases.getSlotRequests());
    } on AppException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = 'Unable to load parking information.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshParkingAvailability({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      parkingAvailability.assignAll(
        await useCases.getAvailabilityForRange(start: start, end: end),
      );
    } on AppException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = 'Unable to read parking availability.';
    }
  }

  Future<GuestParkingReservation?> createGuestParkingReservation({
    required String visitorName,
    required String phone,
    required String vehicleMake,
    required String? vehicleColour,
    required String licensePlate,
    required String spotId,
    required DateTime arrivalAt,
    required DateTime expectedDepartureAt,
  }) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final reservation = await useCases.createGuestParkingReservation(
        GuestParkingReservation(
          id: 'pending',
          visitorName: visitorName,
          phone: phone,
          vehicleMake: vehicleMake,
          vehicleColour: vehicleColour,
          licensePlate: licensePlate,
          spotId: spotId,
          spotLabel: spotId,
          arrivalAt: arrivalAt,
          expectedDepartureAt: expectedDepartureAt,
          status: GuestParkingReservationStatus.reserved,
          createdAt: DateTime.now(),
        ),
      );
      guestParkingReservations.insert(0, reservation);
      return reservation;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to create the guest parking reservation.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<GuestParkingReservation?> cancelGuestParkingReservation(
    String id,
  ) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.cancelGuestParkingReservation(id);
      if (updated != null) {
        final index = guestParkingReservations.indexWhere(
          (item) => item.id == updated.id,
        );
        if (index != -1) {
          guestParkingReservations[index] = updated;
        }
      }
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to cancel the reservation.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<ParkingSlotRequest?> submitSlotRequest({
    required int requestedSlots,
    required DateTime preferredStartDate,
    String notes = '',
  }) async {
    if (isSubmittingSlotRequest.value) return null;

    final validation = SlotRequestRules.validate(
      requestedSlots: requestedSlots,
      preferredStartDate: preferredStartDate,
    );
    if (validation != null) {
      errorMessage.value = validation;
      return null;
    }

    isSubmittingSlotRequest.value = true;
    errorMessage.value = null;
    try {
      final created = await useCases.submitSlotRequest(
        ParkingSlotRequest(
          id: '',
          requestedSlots: requestedSlots,
          requestDate: DateTime.now(),
          preferredStartDate: preferredStartDate,
          reason: '',
          notes: notes.trim(),
          parkingType: ParkingType.assigned,
          status: ParkingSlotRequestStatus.pending,
        ),
      );
      slotRequests.insert(0, created);
      return created;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to submit the slot request.';
      return null;
    } finally {
      isSubmittingSlotRequest.value = false;
    }
  }
}
