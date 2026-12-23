import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/files/pdf_file_saver.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../../../core/services/app_data_invalidation.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../data/datasources/my_parking_local_data_source.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../../../core/files/pdf_validation.dart';
import '../../domain/usecases/parking_usecases.dart';

class ParkingController extends GetxController {
  ParkingController(
    this.useCases, {
    MyParkingLocalDataSource? myParkingCache,
    SessionController? sessionController,
    PdfFileSaver? pdfFileSaver,
  }) : _myParkingCache = myParkingCache,
       _sessionController = sessionController,
       _pdfFileSaver = pdfFileSaver ?? const PdfFileSaver();

  final ParkingUseCases useCases;
  final MyParkingLocalDataSource? _myParkingCache;
  final SessionController? _sessionController;
  final PdfFileSaver _pdfFileSaver;

  final spaces = <ParkingSpace>[].obs;
  final events = <ParkingEvent>[].obs;
  final guestParkingReservations = <GuestParkingReservation>[].obs;

  /// Additional Parking Requests (management approval workflow).
  final slotRequests = <ParkingSlotRequest>[].obs;

  /// The resident's monthly rental requests from `GET /parking/rentals`.
  ///
  /// Kept separate from [slotRequests], which is the local additional-slot
  /// workflow. A submitted rental has no slot yet, so the list is also the
  /// only place its nullable `slotId`/`slotName` are shown.
  final rentalRequests = <ParkingSlotRequest>[].obs;
  final isRentalRequestsLoading = false.obs;
  final rentalRequestsError = RxnString();

  /// The resident's parking allocations from `GET /parking/my`.
  final myParking = Rxn<MyParkingResponse>();
  final isMyParkingLoading = false.obs;
  final myParkingError = RxnString();

  /// Guest parking requests from `GET /parking/requests`.
  ///
  /// Kept separate from [guestParkingReservations], which still backs the
  /// registration form's local create/cancel flow.
  final guestParkingRequests = <GuestParkingRequestSummary>[].obs;
  final guestParkingRequestsTotal = 0.obs;
  final guestParkingRequestsPage = 0.obs;
  final isGuestParkingRequestsLoading = false.obs;
  final isGuestParkingRequestsLoadingMore = false.obs;
  final guestParkingRequestsError = RxnString();

  /// Details from `GET /parking/requests/{id}`.
  final guestParkingRequestDetails = Rxn<GuestParkingRequestDetails>();
  final isGuestParkingRequestDetailsLoading = false.obs;
  final guestParkingRequestDetailsError = RxnString();

  /// Visitor registration (`POST /parking/visitors`).
  final isRegisteringVisitor = false.obs;
  final visitorRegistrationError = RxnString();
  final lastVisitorRegistration = Rxn<VisitorRegistrationResponse>();

  /// True when the last registration failed because its chosen slot was no
  /// longer available/eligible (the backend rolled the registration back).
  final visitorRegistrationSlotConflict = false.obs;

  /// Available slots for the pending request (`GET /parking/available-slots`).
  final availableSlots = <ParkingSlot>[].obs;
  final availableSlotsRequestId = RxnInt();
  final availableSlotsPage = 0.obs;
  final availableSlotsTotal = 0.obs;
  final isAvailableSlotsLoading = false.obs;
  final availableSlotsError = RxnString();

  final isCancellingRequest = false.obs;
  final requestCancelError = RxnString();
  final isDownloadingReceipt = false.obs;
  final receiptError = RxnString();
  final lastSavedReceipt = Rxn<PdfSaveResult>();

  /// Availability entries for the range currently selected in the guest
  /// vehicle parking form.
  final parkingAvailability = <ParkingAvailabilityEntry>[].obs;

  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final isSubmittingSlotRequest = false.obs;
  final errorMessage = RxnString();

  Future<MyParkingResponse?>? _myParkingInFlight;
  int _myParkingSeq = 0;

  Future<void>? _guestRequestsInFlight;
  Future<void>? _guestRequestsMoreInFlight;
  Future<GuestParkingRequestDetails?>? _guestDetailsInFlight;
  int? _guestDetailsInFlightId;
  int _guestRequestsSeq = 0;

  Future<void>? _slotsInFlight;
  SlotQuery? _slotsQuery;
  int _slotsSeq = 0;

  Future<void>? _rentalRequestsInFlight;
  int _rentalRequestsSeq = 0;

  AppDataInvalidation? _invalidation;
  Worker? _invalidationWorker;

  /// True once the Guest Parking request list has been requested. Keeps a
  /// Visitor invalidation from waking this feature before it was ever opened.
  bool _hasLoadedGuestRequests = false;

  static const int guestParkingRequestsPageSize = 20;
  static const int slotsPageSize = 20;

  SessionController? get _session =>
      _sessionController ??
      (Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null);

  int? get _currentUserId => _session?.currentUser?.id;

  @override
  void onInit() {
    super.onInit();
    final source = Get.isRegistered<AppDataInvalidation>()
        ? Get.find<AppDataInvalidation>()
        : null;
    _invalidation = source;
    _invalidationWorker = source == null
        ? null
        : ever(source.visitorsRevision, (_) {
            unawaited(_refreshAfterVisitorChange());
          });
    // Data loads lazily from the Parking page lifecycle, like Visitors.
  }

  @override
  void onClose() {
    _invalidationWorker?.dispose();
    super.onClose();
  }

  /// Visitors changed (for example a Visitor cancellation). Refresh only the
  /// Parking state that can be affected, never release a slot locally.
  Future<void> _refreshAfterVisitorChange() async {
    if (_hasLoadedGuestRequests) {
      await loadGuestParkingRequests();
    }
    final detailId = guestParkingRequestDetails.value?.id;
    if (detailId != null) {
      await loadGuestParkingRequestDetails(detailId, force: true);
    }
    final query = _slotsQuery;
    if (query != null) {
      await loadAvailableSlots(query, force: true);
    }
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

  /// Reloads the parking data that may have been requested before the
  /// session was restored.
  ///
  /// The initial loads run from [onInit] while the splash screen is still
  /// restoring the session, so their responses are discarded by the
  /// account-ownership guards (the request started with no user id). Any
  /// request still in flight is invalidated here and loaded again, so the
  /// guards stay intact while the resident's own data is not lost.
  Future<void> onSessionReady() async {
    if (_currentUserId == null) return;
    _myParkingSeq++;
    _myParkingInFlight = null;
    _guestRequestsSeq++;
    _guestRequestsInFlight = null;
    await loadMyParking(force: true);
    await loadGuestParkingRequests();
  }

  /// Reloads everything the Parking page shows, including the sections that
  /// [loadParking] does not cover.
  Future<void> refreshParkingPage() async {
    await Future.wait([
      loadParking(),
      loadMyParking(force: true),
      loadGuestParkingRequests(),
      loadRentalRequests(),
    ]);
  }

  /// First load when the Parking page opens.
  ///
  /// Non-forced my-parking keeps the existing cache-then-API behavior, and
  /// every loader keeps its in-flight deduplication.
  Future<void> ensureLoaded() async {
    await Future.wait([
      loadParking(),
      loadMyParking(),
      loadGuestParkingRequests(),
      loadRentalRequests(),
    ]);
  }

  /// Loads `/parking/my` only when it is not already in memory.
  ///
  /// Used by Parking subpages that need `maxVisitHours` when opened directly.
  Future<void> ensureMyParkingLoaded() async {
    if (myParking.value != null) return;
    await loadMyParking();
  }

  /// Populates the More Services badge from the account-scoped cache without
  /// making any network request.
  Future<void> hydrateMyParkingFromCache() async {
    if (myParking.value != null) return;
    final userId = _currentUserId;
    // Never read account data without an owning account.
    if (userId == null) return;
    final cached = await _myParkingCache?.read(userId);
    if (cached == null) return;
    // A different account may have signed in while the cache was read.
    if (userId != _currentUserId || myParking.value != null) return;
    myParking.value = cached;
  }

  /// Drops the in-memory allocations (and their cache) on sign-out.
  void clear() {
    _myParkingSeq++;
    _myParkingInFlight = null;
    myParking.value = null;
    myParkingError.value = null;
    isMyParkingLoading.value = false;
    _myParkingCache?.clear();

    _guestRequestsSeq++;
    _guestRequestsInFlight = null;
    _guestRequestsMoreInFlight = null;
    _guestDetailsInFlight = null;
    _guestDetailsInFlightId = null;
    guestParkingRequests.clear();
    guestParkingRequestsTotal.value = 0;
    guestParkingRequestsPage.value = 0;
    isGuestParkingRequestsLoading.value = false;
    isGuestParkingRequestsLoadingMore.value = false;
    guestParkingRequestsError.value = null;
    guestParkingRequestDetails.value = null;
    isGuestParkingRequestDetailsLoading.value = false;
    guestParkingRequestDetailsError.value = null;
    isRegisteringVisitor.value = false;
    visitorRegistrationError.value = null;
    lastVisitorRegistration.value = null;
    visitorRegistrationSlotConflict.value = false;

    _rentalRequestsSeq++;
    _rentalRequestsInFlight = null;
    rentalRequests.clear();
    isRentalRequestsLoading.value = false;
    rentalRequestsError.value = null;

    _slotsInFlight = null;
    _slotsQuery = null;
    _slotsSeq++;
    availableSlots.clear();
    availableSlotsRequestId.value = null;
    availableSlotsPage.value = 0;
    availableSlotsTotal.value = 0;
    isAvailableSlotsLoading.value = false;
    availableSlotsError.value = null;
    isCancellingRequest.value = false;
    requestCancelError.value = null;
    isDownloadingReceipt.value = false;
    receiptError.value = null;
    lastSavedReceipt.value = null;
  }

  /// True while the backend reports more requests than are loaded.
  bool get hasMoreGuestParkingRequests =>
      guestParkingRequests.length < guestParkingRequestsTotal.value;

  /// First three loaded requests for the Parking page preview.
  ///
  /// Keeps the server order: the list API's ordering is not re-sorted on the
  /// client, since the summary carries no `created_at` to sort by.
  List<GuestParkingRequestSummary> get recentGuestParkingRequests =>
      guestParkingRequests.take(3).toList();

  /// Loads the first page of guest parking requests.
  ///
  /// Reuses an in-flight request, keeps previously loaded items while
  /// refreshing, and keeps API errors distinct from an empty list.
  Future<void> loadGuestParkingRequests() async {
    _hasLoadedGuestRequests = true;
    final existing = _guestRequestsInFlight;
    if (existing != null) return existing;
    final future = _runGuestRequests();
    _guestRequestsInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_guestRequestsInFlight, future)) {
        _guestRequestsInFlight = null;
      }
    }
  }

  Future<void> _runGuestRequests() async {
    final seq = ++_guestRequestsSeq;
    final userId = _currentUserId;
    isGuestParkingRequestsLoading.value = true;
    guestParkingRequestsError.value = null;
    try {
      final response = await useCases.getGuestParkingRequests(
        page: 1,
        limit: guestParkingRequestsPageSize,
      );
      if (seq != _guestRequestsSeq || userId != _currentUserId) return;
      guestParkingRequests.assignAll(response.items);
      guestParkingRequestsTotal.value = response.total;
      guestParkingRequestsPage.value = response.page;
    } on AppException catch (error) {
      if (seq == _guestRequestsSeq) {
        guestParkingRequestsError.value = error.message;
      }
    } catch (_) {
      if (seq == _guestRequestsSeq) {
        guestParkingRequestsError.value =
            'Unable to load guest parking requests.';
      }
    } finally {
      if (seq == _guestRequestsSeq) {
        isGuestParkingRequestsLoading.value = false;
      }
    }
  }

  /// Loads the next page, if any, without duplicating requests or items.
  Future<void> loadMoreGuestParkingRequests() async {
    final existing = _guestRequestsMoreInFlight;
    if (existing != null) return existing;
    if (isGuestParkingRequestsLoading.value ||
        isGuestParkingRequestsLoadingMore.value ||
        !hasMoreGuestParkingRequests) {
      return;
    }
    final future = _runMoreGuestRequests();
    _guestRequestsMoreInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_guestRequestsMoreInFlight, future)) {
        _guestRequestsMoreInFlight = null;
      }
    }
  }

  Future<void> _runMoreGuestRequests() async {
    final seq = _guestRequestsSeq;
    final userId = _currentUserId;
    final nextPage = guestParkingRequestsPage.value + 1;
    isGuestParkingRequestsLoadingMore.value = true;
    try {
      final response = await useCases.getGuestParkingRequests(
        page: nextPage,
        limit: guestParkingRequestsPageSize,
      );
      if (seq != _guestRequestsSeq || userId != _currentUserId) return;
      final loadedIds = guestParkingRequests.map((item) => item.id).toSet();
      guestParkingRequests.addAll(
        response.items.where((item) => !loadedIds.contains(item.id)),
      );
      guestParkingRequestsTotal.value = response.total;
      guestParkingRequestsPage.value = response.page;
    } on AppException catch (error) {
      if (seq == _guestRequestsSeq) {
        guestParkingRequestsError.value = error.message;
      }
    } catch (_) {
      if (seq == _guestRequestsSeq) {
        guestParkingRequestsError.value =
            'Unable to load more guest parking requests.';
      }
    } finally {
      if (seq == _guestRequestsSeq) {
        isGuestParkingRequestsLoadingMore.value = false;
      }
    }
  }

  /// Loads one request's details, reusing an in-flight request and skipping a
  /// request whose details are already loaded.
  Future<GuestParkingRequestDetails?> loadGuestParkingRequestDetails(
    int id, {
    bool force = false,
  }) async {
    final existing = _guestDetailsInFlight;
    if (existing != null && _guestDetailsInFlightId == id) return existing;
    final loaded = guestParkingRequestDetails.value;
    if (!force && loaded != null && loaded.id == id) return loaded;

    final future = _runGuestDetails(id);
    _guestDetailsInFlight = future;
    _guestDetailsInFlightId = id;
    try {
      return await future;
    } finally {
      if (identical(_guestDetailsInFlight, future)) {
        _guestDetailsInFlight = null;
        _guestDetailsInFlightId = null;
      }
    }
  }

  Future<GuestParkingRequestDetails?> _runGuestDetails(int id) async {
    final userId = _currentUserId;
    if (guestParkingRequestDetails.value?.id != id) {
      guestParkingRequestDetails.value = null;
    }
    isGuestParkingRequestDetailsLoading.value = true;
    guestParkingRequestDetailsError.value = null;
    try {
      final details = await useCases.getGuestParkingRequestDetails(id);
      if (userId != _currentUserId) return null;
      guestParkingRequestDetails.value = details;
      return details;
    } on AppException catch (error) {
      if (userId == _currentUserId) {
        guestParkingRequestDetailsError.value = error.message;
      }
      return null;
    } catch (_) {
      if (userId == _currentUserId) {
        guestParkingRequestDetailsError.value =
            'Unable to load the parking request details.';
      }
      return null;
    } finally {
      if (userId == _currentUserId) {
        isGuestParkingRequestDetailsLoading.value = false;
      }
    }
  }

  /// Registers a visitor through `POST /parking/visitors`.
  ///
  /// A vehicle registration also creates an *unassigned* parking request on
  /// the backend; the success UI must never claim a slot was assigned.
  /// Duplicate submissions are ignored while one is in flight.
  Future<VisitorRegistrationResponse?> registerVisitor(
    VisitorRegistrationRequest request,
  ) async {
    if (isRegisteringVisitor.value) return null;

    final validation = request.validate(maxVisitHours: maxVisitHours);
    if (validation != null) {
      visitorRegistrationError.value = validation;
      return null;
    }

    isRegisteringVisitor.value = true;
    visitorRegistrationError.value = null;
    visitorRegistrationSlotConflict.value = false;
    try {
      final response = await useCases.registerVisitor(
        request,
        // One key per user action: a retry of the same payload reuses it.
        idempotencyKey: IdempotencyKey.generate(),
      );
      lastVisitorRegistration.value = response;
      // A vehicle creates a new request: refresh the API list.
      await loadGuestParkingRequests();
      return response;
    } on AppException catch (error) {
      if (error is ApiException &&
          (error.statusCode == 409 || error.statusCode == 422) &&
          request.slotId != null) {
        // The chosen slot was taken or not eligible: the backend rolled the
        // whole registration back, so the selection must be refreshed.
        visitorRegistrationSlotConflict.value = true;
      }
      visitorRegistrationError.value = _visitorRegistrationErrorMessage(error);
      return null;
    } catch (_) {
      visitorRegistrationError.value = 'Unable to register the visitor.';
      return null;
    } finally {
      isRegisteringVisitor.value = false;
    }
  }

  String _visitorRegistrationErrorMessage(AppException error) {
    if (error is ApiException) {
      switch (error.statusCode) {
        case 403:
          return 'You are not allowed to register visitors.';
        case 404:
          return 'Your unit could not be found.';
        case 409:
          // DUPLICATE_ACTIVE_REQUEST / OVERDUE_INVOICES_BLOCK / idempotency.
          return error.message;
        case 422:
          return error.message;
        case 503:
          return 'Visitor parking is not available right now.';
      }
      if (error.isRetryable) {
        return 'No connection. Check your network and try again.';
      }
    }
    return error.message;
  }

  // ------------------------------------------------ available slots / slot

  bool get hasMoreAvailableSlots =>
      availableSlots.length < availableSlotsTotal.value;

  /// Loads available visitor slots for [query].
  ///
  /// Request mode uses the request's visit window; dates mode sends the UTC
  /// window explicitly. A newer query invalidates an older in-flight response.
  Future<void> loadAvailableSlots(SlotQuery query, {bool force = false}) async {
    final sameQuery = _slotsQuery == query;
    final existing = _slotsInFlight;
    if (existing != null && sameQuery) return existing;
    if (!force && sameQuery && availableSlots.isNotEmpty) return;
    if (!sameQuery) {
      // A response for the previous window must not overwrite this one.
      _slotsSeq++;
      _slotsInFlight = null;
    }
    final future = _runAvailableSlots(query);
    _slotsInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_slotsInFlight, future)) _slotsInFlight = null;
    }
  }

  Future<void> _runAvailableSlots(SlotQuery query) async {
    final seq = ++_slotsSeq;
    _slotsQuery = query;
    isAvailableSlotsLoading.value = true;
    availableSlotsError.value = null;
    try {
      final response = await useCases.getAvailableSlots(
        page: 1,
        limit: slotsPageSize,
        query: query,
      );
      if (seq != _slotsSeq) return;
      availableSlots.assignAll(response.items);
      availableSlotsRequestId.value = response.requestId;
      availableSlotsPage.value = response.page;
      availableSlotsTotal.value = response.total;
    } on AppException catch (error) {
      if (seq == _slotsSeq) availableSlotsError.value = error.message;
    } catch (_) {
      if (seq == _slotsSeq) {
        availableSlotsError.value = 'Unable to load available slots.';
      }
    } finally {
      if (seq == _slotsSeq) isAvailableSlotsLoading.value = false;
    }
  }

  /// Loads the next page for the exact query that produced the current list.
  Future<void> loadMoreAvailableSlots() async {
    final query = _slotsQuery;
    if (query == null) return;
    if (isAvailableSlotsLoading.value || !hasMoreAvailableSlots) return;
    final seq = _slotsSeq;
    isAvailableSlotsLoading.value = true;
    try {
      final response = await useCases.getAvailableSlots(
        page: availableSlotsPage.value + 1,
        limit: slotsPageSize,
        query: query,
      );
      if (seq != _slotsSeq) return;
      final loaded = availableSlots.map((item) => item.id).toSet();
      availableSlots.addAll(
        response.items.where((item) => !loaded.contains(item.id)),
      );
      availableSlotsPage.value = response.page;
      availableSlotsTotal.value = response.total;
    } on AppException catch (error) {
      if (seq == _slotsSeq) availableSlotsError.value = error.message;
    } catch (_) {
      if (seq == _slotsSeq) {
        availableSlotsError.value = 'Unable to load more slots.';
      }
    } finally {
      if (seq == _slotsSeq) isAvailableSlotsLoading.value = false;
    }
  }

  /// Cancels a parking request by **Request ID**.
  Future<GuestParkingRequestSummary?> cancelParkingRequest(
    int requestId, {
    String? reason,
  }) async {
    if (isCancellingRequest.value) return null;
    isCancellingRequest.value = true;
    requestCancelError.value = null;
    try {
      final updated = await useCases.cancelParkingRequest(
        requestId,
        reason: reason,
      );
      await loadGuestParkingRequests();
      await loadGuestParkingRequestDetails(requestId, force: true);
      _invalidation?.invalidateVisitors();
      final query = _slotsQuery;
      if (query != null) {
        await loadAvailableSlots(query, force: true);
      }
      return updated;
    } on AppException catch (error) {
      if (error is ApiException && error.isNotCancellable) {
        requestCancelError.value =
            'This parking request can no longer be cancelled.';
        await loadGuestParkingRequests();
        await loadGuestParkingRequestDetails(requestId, force: true);
      } else {
        requestCancelError.value = error.message;
      }
      return null;
    } catch (_) {
      requestCancelError.value = 'Unable to cancel the parking request.';
      return null;
    } finally {
      isCancellingRequest.value = false;
    }
  }

  /// Downloads the fee receipt by **Request ID** and saves the PDF.
  Future<PdfSaveResult?> downloadParkingReceipt(int requestId) async {
    if (isDownloadingReceipt.value) return null;
    isDownloadingReceipt.value = true;
    receiptError.value = null;
    try {
      final response = await useCases.getParkingReceipt(requestId);
      return await _savePdf(
        response,
        fallbackBase: 'Parking-Receipt-$requestId',
        errorSink: receiptError,
        resultSink: lastSavedReceipt,
      );
    } on AppException catch (error) {
      receiptError.value = error.message;
      return null;
    } catch (_) {
      receiptError.value = 'Unable to download the receipt.';
      return null;
    } finally {
      isDownloadingReceipt.value = false;
    }
  }

  /// Validates and saves a downloaded PDF, keeping the server file name.
  Future<PdfSaveResult?> _savePdf(
    ApiBinaryResponse response, {
    required String fallbackBase,
    required Rx<String?> errorSink,
    required Rx<PdfSaveResult?> resultSink,
  }) async {
    if (!PdfValidation.isValid(
      contentType: response.contentType,
      bytes: response.bytes,
    )) {
      errorSink.value = 'The downloaded file is not a valid PDF.';
      return null;
    }
    final fileName = PdfValidation.fileNameFromContentDisposition(
      response.contentDisposition,
      fallbackBase: fallbackBase,
    );
    try {
      final result = await _pdfFileSaver.save(
        bytes: response.bytes,
        fileName: fileName,
      );
      resultSink.value = result;
      return result;
    } catch (_) {
      errorSink.value = 'Unable to save the PDF. Please try again.';
      return null;
    }
  }

  int get availableCount =>
      spaces.where((space) => space.status == ParkingStatus.available).length;

  List<ParkingSlotRequest> get recentSlotRequests {
    final indexed = slotRequests.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.requestedDate.compareTo(a.$2.requestedDate);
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

  // ------------------------------------------------------- monthly rentals

  /// Loads the resident's monthly rental requests from `GET /parking/rentals`.
  ///
  /// Reuses an in-flight request, keeps the previous list when a refresh
  /// fails, and treats an empty response as a valid empty state rather than an
  /// error. No other parking data is reloaded.
  Future<void> loadRentalRequests() async {
    final existing = _rentalRequestsInFlight;
    if (existing != null) return existing;
    final future = _runRentalRequests();
    _rentalRequestsInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_rentalRequestsInFlight, future)) {
        _rentalRequestsInFlight = null;
      }
    }
  }

  Future<void> _runRentalRequests() async {
    final seq = ++_rentalRequestsSeq;
    final userId = _currentUserId;
    isRentalRequestsLoading.value = true;
    rentalRequestsError.value = null;
    try {
      final response = await useCases.getRentalParking();
      // A response for a previous account (or a superseded refresh) must not
      // overwrite the current list.
      if (seq != _rentalRequestsSeq || userId != _currentUserId) return;
      rentalRequests.assignAll(response.requests);
    } on AppException catch (error) {
      if (seq == _rentalRequestsSeq && userId == _currentUserId) {
        // Keep the previously loaded list on screen; only report the error.
        rentalRequestsError.value = error.message;
      }
    } catch (_) {
      if (seq == _rentalRequestsSeq && userId == _currentUserId) {
        rentalRequestsError.value = 'Unable to load your rental requests.';
      }
    } finally {
      if (seq == _rentalRequestsSeq) {
        isRentalRequestsLoading.value = false;
      }
    }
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
    required int durationInMonths,
    required DateTime preferredStartDate,
    String notes = '',
  }) async {
    if (isSubmittingSlotRequest.value) return null;

    final validation = SlotRequestRules.validate(
      durationMonths: durationInMonths,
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
          id: 0,
          durationMonths: durationInMonths,
          status: ParkingSlotRequestStatus.pending,
          name: '',
          slotId: 0,
          slotName: '',
          startDate: preferredStartDate,
          endDate: .now(),
          monthlyFee: 0,
          requestedDate: .now(),
        ),
      );
      slotRequests.insert(0, created);
      // The POST creates a rental request: refresh only that list so the
      // server's state (submitted, possibly no slot yet) is what is shown.
      await loadRentalRequests();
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
