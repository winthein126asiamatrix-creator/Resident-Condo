import 'dart:async';

import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/files/pdf_file_saver.dart';
import '../../../../core/files/pdf_validation.dart';
import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/services/app_data_invalidation.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/visitor_registration.dart';
import '../../domain/usecases/parking_visitor_usecases.dart';

/// Visitor record state: list, detail, cancellation and pass download.
///
/// Every call here uses a **Visitor ID**; the linked parking Request ID is
/// only displayed. State is account-scoped: [clear] runs on sign-out.
class ParkingVisitorController extends GetxController {
  ParkingVisitorController(
    this.useCases, {
    SessionController? sessionController,
    PdfFileSaver? pdfFileSaver,
    Set<String> slotConflictCodes = const <String>{},
  }) : _sessionController = sessionController,
       _pdfFileSaver = pdfFileSaver ?? const PdfFileSaver(),
       _slotConflictCodes = slotConflictCodes;

  final ParkingVisitorUseCases useCases;
  final SessionController? _sessionController;
  final PdfFileSaver _pdfFileSaver;

  /// Backend error codes that are *verified* to mean the chosen slot was lost.
  ///
  /// Empty by default: until the Visitor registration contract documents a
  /// code, no HTTP status is treated as a slot conflict. The mechanism is
  /// testable by injecting the confirmed codes.
  final Set<String> _slotConflictCodes;

  final visitors = <VisitorSummary>[].obs;
  final visitorsTotal = 0.obs;
  final visitorsPage = 0.obs;
  final isVisitorsLoading = false.obs;
  final isVisitorsLoadingMore = false.obs;
  final visitorsError = RxnString();

  final visitorDetails = Rxn<VisitorDetail>();
  final isVisitorDetailLoading = false.obs;
  final visitorDetailError = RxnString();

  /// Visitor registration (`POST /parking/visitors`).
  final isRegisteringVisitor = false.obs;
  final visitorRegistrationError = RxnString();
  final lastVisitorRegistration = Rxn<VisitorRegistrationResponse>();

  /// Available visitor slots for the registration form
  /// (`GET /parking/available-slots`).
  final availableSlots = <ParkingSlot>[].obs;
  final availableSlotsPage = 0.obs;
  final availableSlotsTotal = 0.obs;
  final isAvailableSlotsLoading = false.obs;
  final isAvailableSlotsLoadingMore = false.obs;
  final availableSlotsError = RxnString();
  final selectedSlotId = RxnInt();

  final isCancellingVisitor = false.obs;
  final visitorCancelError = RxnString();
  final isDownloadingVisitorPass = false.obs;
  final visitorPassError = RxnString();
  final lastSavedVisitorPass = Rxn<PdfSaveResult>();

  Future<void>? _visitorsInFlight;
  Future<void>? _visitorsMoreInFlight;
  Future<VisitorDetail?>? _visitorDetailInFlight;
  int? _visitorDetailInFlightId;
  int _visitorsSeq = 0;

  Future<void>? _slotsInFlight;
  SlotQuery? _slotsQuery;
  int _slotsSeq = 0;

  AppDataInvalidation? _invalidation;
  Worker? _invalidationWorker;

  static const int visitorsPageSize = 20;
  static const int slotsPageSize = 20;

  @override
  void onInit() {
    super.onInit();
    final source = Get.isRegistered<AppDataInvalidation>()
        ? Get.find<AppDataInvalidation>()
        : null;
    _invalidation = source;
    _invalidationWorker = source == null
        ? null
        : ever(source.parkingRevision, (_) {
            unawaited(_refreshAfterParkingChange());
          });
  }

  @override
  void onClose() {
    _invalidationWorker?.dispose();
    super.onClose();
  }

  /// Parking changed (for example a Visitor cancellation released its request).
  /// Refresh only data this feature actually holds.
  Future<void> _refreshAfterParkingChange() async {
    await loadVisitors();
    final detailId = visitorDetails.value?.id;
    if (detailId != null) {
      await loadVisitorDetails(detailId, force: true);
    }
    if (_slotsQuery != null) {
      await refreshAvailableSlots();
    }
  }

  SessionController? get _session =>
      _sessionController ??
      (Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null);

  int? get _currentUserId => _session?.currentUser?.id;

  bool get hasMoreVisitors => visitors.length < visitorsTotal.value;

  /// Total reported by the list API for the resident's unit.
  int get totalVisitors => visitorsTotal.value;

  /// Upcoming visits among the records currently loaded.
  ///
  /// The list API has no summary endpoint and no filter, so this can never be
  /// claimed as exact for the whole account until every page is loaded.
  int get upcomingVisits =>
      visitors.where((item) => item.isUpcomingAt(DateTime.now())).length;

  bool get hasMoreAvailableSlots =>
      availableSlots.length < availableSlotsTotal.value;

  ParkingSlot? get selectedSlot {
    final id = selectedSlotId.value;
    if (id == null) return null;
    for (final slot in availableSlots) {
      if (slot.id == id) return slot;
    }
    return null;
  }

  /// True only while the selected id is still in the loaded availability list.
  bool get hasSelectedSlot => selectedSlot != null;

  /// Loads the first page of visitors.
  Future<void> loadVisitors() async {
    final existing = _visitorsInFlight;
    if (existing != null) return existing;
    final future = _runVisitors();
    _visitorsInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_visitorsInFlight, future)) _visitorsInFlight = null;
    }
  }

  Future<void> _runVisitors() async {
    final seq = ++_visitorsSeq;
    final userId = _currentUserId;
    isVisitorsLoading.value = true;
    visitorsError.value = null;
    try {
      final response = await useCases.getVisitors(
        page: 1,
        limit: visitorsPageSize,
      );
      if (seq != _visitorsSeq || userId != _currentUserId) return;
      visitors.assignAll(response.items);
      visitorsTotal.value = response.total;
      visitorsPage.value = response.page;
    } on AppException catch (error) {
      if (seq == _visitorsSeq) visitorsError.value = error.message;
    } catch (_) {
      if (seq == _visitorsSeq) visitorsError.value = 'Unable to load visitors.';
    } finally {
      if (seq == _visitorsSeq) isVisitorsLoading.value = false;
    }
  }

  /// Loads the next visitor page without duplicating requests or records.
  Future<void> loadMoreVisitors() async {
    final existing = _visitorsMoreInFlight;
    if (existing != null) return existing;
    if (isVisitorsLoading.value || isVisitorsLoadingMore.value) return;
    if (!hasMoreVisitors) return;
    final future = _runMoreVisitors();
    _visitorsMoreInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_visitorsMoreInFlight, future)) {
        _visitorsMoreInFlight = null;
      }
    }
  }

  Future<void> _runMoreVisitors() async {
    final seq = _visitorsSeq;
    final userId = _currentUserId;
    final nextPage = visitorsPage.value + 1;
    isVisitorsLoadingMore.value = true;
    try {
      final response = await useCases.getVisitors(
        page: nextPage,
        limit: visitorsPageSize,
      );
      if (seq != _visitorsSeq || userId != _currentUserId) return;
      final loaded = visitors.map((item) => item.id).toSet();
      visitors.addAll(
        response.items.where((item) => !loaded.contains(item.id)),
      );
      visitorsTotal.value = response.total;
      visitorsPage.value = response.page;
    } on AppException catch (error) {
      if (seq == _visitorsSeq) visitorsError.value = error.message;
    } catch (_) {
      if (seq == _visitorsSeq) {
        visitorsError.value = 'Unable to load more visitors.';
      }
    } finally {
      if (seq == _visitorsSeq) isVisitorsLoadingMore.value = false;
    }
  }

  /// Loads one visitor by Visitor ID.
  Future<VisitorDetail?> loadVisitorDetails(
    int id, {
    bool force = false,
  }) async {
    final existing = _visitorDetailInFlight;
    if (existing != null && _visitorDetailInFlightId == id) return existing;
    final loaded = visitorDetails.value;
    if (!force && loaded != null && loaded.id == id) return loaded;

    final future = _runVisitorDetails(id);
    _visitorDetailInFlight = future;
    _visitorDetailInFlightId = id;
    try {
      return await future;
    } finally {
      if (identical(_visitorDetailInFlight, future)) {
        _visitorDetailInFlight = null;
        _visitorDetailInFlightId = null;
      }
    }
  }

  Future<VisitorDetail?> _runVisitorDetails(int id) async {
    final userId = _currentUserId;
    if (visitorDetails.value?.id != id) visitorDetails.value = null;
    isVisitorDetailLoading.value = true;
    visitorDetailError.value = null;
    try {
      final details = await useCases.getVisitor(id);
      if (userId != _currentUserId) return null;
      visitorDetails.value = details;
      return details;
    } on AppException catch (error) {
      if (userId == _currentUserId) visitorDetailError.value = error.message;
      return null;
    } catch (_) {
      if (userId == _currentUserId) {
        visitorDetailError.value = 'Unable to load the visitor details.';
      }
      return null;
    } finally {
      if (userId == _currentUserId) isVisitorDetailLoading.value = false;
    }
  }

  // ------------------------------------------------- available slots / slot

  /// Loads available visitor slots for [query].
  ///
  /// A new query clears the selection and invalidates an older in-flight
  /// response. A refresh of the same query keeps the selection only if the
  /// refreshed list still contains it.
  Future<void> loadAvailableSlots(
    SlotQuery query, {
    bool force = false,
  }) async {
    final sameQuery = _slotsQuery == query;
    final existing = _slotsInFlight;
    if (existing != null && sameQuery) return existing;
    if (!force && sameQuery && availableSlots.isNotEmpty) return;
    if (!sameQuery) {
      // A response for the previous window must not overwrite this one.
      _slotsSeq++;
      _slotsInFlight = null;
      selectedSlotId.value = null;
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
      availableSlotsPage.value = response.page;
      availableSlotsTotal.value = response.total;
      _discardSelectionIfGone();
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

  /// Loads the next availability page for the exact query currently shown.
  Future<void> loadMoreAvailableSlots() async {
    final query = _slotsQuery;
    if (query == null) return;
    if (isAvailableSlotsLoading.value ||
        isAvailableSlotsLoadingMore.value ||
        !hasMoreAvailableSlots) {
      return;
    }
    final seq = _slotsSeq;
    isAvailableSlotsLoadingMore.value = true;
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
      _discardSelectionIfGone();
    } on AppException catch (error) {
      if (seq == _slotsSeq) availableSlotsError.value = error.message;
    } catch (_) {
      if (seq == _slotsSeq) {
        availableSlotsError.value = 'Unable to load more slots.';
      }
    } finally {
      if (seq == _slotsSeq) isAvailableSlotsLoadingMore.value = false;
    }
  }

  /// Selects a slot that is present in the current availability list.
  ///
  /// Passing null clears the selection. An id that is no longer listed is
  /// ignored, so a stale tile cannot re-select a gone slot.
  void selectSlot(int? id) {
    if (id == null) {
      selectedSlotId.value = null;
      return;
    }
    if (!availableSlots.any((slot) => slot.id == id)) return;
    selectedSlotId.value = id;
  }

  /// Refreshes availability for the current query, keeping the selection only
  /// when the refreshed list still contains it.
  Future<void> refreshAvailableSlots() async {
    final query = _slotsQuery;
    if (query == null) return;
    await loadAvailableSlots(query, force: true);
  }

  /// Drops the slot list and selection, e.g. when the schedule is no longer
  /// valid or the visitor stops bringing a vehicle.
  void clearAvailableSlots() {
    _slotsSeq++;
    _slotsInFlight = null;
    _slotsQuery = null;
    availableSlots.clear();
    availableSlotsPage.value = 0;
    availableSlotsTotal.value = 0;
    isAvailableSlotsLoading.value = false;
    isAvailableSlotsLoadingMore.value = false;
    availableSlotsError.value = null;
    selectedSlotId.value = null;
  }

  void _discardSelectionIfGone() {
    final id = selectedSlotId.value;
    if (id == null) return;
    if (availableSlots.any((slot) => slot.id == id)) return;
    selectedSlotId.value = null;
  }

  bool _isVerifiedSlotConflict(ApiException error, int? slotId) {
    if (slotId == null) return false;
    final code = error.code?.trim().toUpperCase() ?? '';
    if (code.isEmpty) return false;
    return _slotConflictCodes
        .map((item) => item.trim().toUpperCase())
        .contains(code);
  }

  /// Registers a visitor through `POST /parking/visitors`.
  ///
  /// The Visitor Request and its parking assignment are sent together through
  /// `slot_id`; no separate slot-confirmation call is made here. The caller
  /// must never claim a slot was assigned unless the response contains one.
  /// Duplicate submissions are ignored while one is in flight.
  Future<VisitorRegistrationResponse?> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) async {
    if (isRegisteringVisitor.value) return null;

    final validation = request.validate();
    if (validation != null) {
      visitorRegistrationError.value = validation;
      return null;
    }
    if (request.hasVehicle && request.slotId == null) {
      visitorRegistrationError.value =
          'Select a parking slot for this visit.';
      return null;
    }
    if (request.slotId != null &&
        !availableSlots.any((slot) => slot.id == request.slotId)) {
      selectedSlotId.value = null;
      visitorRegistrationError.value =
          'The selected parking slot is no longer available.';
      return null;
    }

    final userId = _currentUserId;
    isRegisteringVisitor.value = true;
    visitorRegistrationError.value = null;
    try {
      final response = await useCases.registerVisitor(
        request,
        idempotencyKey: idempotencyKey,
      );
      // A response for a previous account must never be adopted.
      if (userId != _currentUserId) return null;
      lastVisitorRegistration.value = response;
      await loadVisitors();
      return response;
    } on AppException catch (error) {
      if (userId == _currentUserId) {
        visitorRegistrationError.value = _registrationErrorMessage(error);
        // Only a verified slot-unavailable code clears the choice. A generic
        // 409/422 keeps the resident's selection and its validation message.
        if (error is ApiException &&
            _isVerifiedSlotConflict(error, request.slotId)) {
          selectedSlotId.value = null;
          await refreshAvailableSlots();
        }
      }
      return null;
    } catch (_) {
      if (userId == _currentUserId) {
        visitorRegistrationError.value = 'Unable to register the visitor.';
      }
      return null;
    } finally {
      isRegisteringVisitor.value = false;
    }
  }

  String _registrationErrorMessage(AppException error) {
    if (error is ApiException) {
      switch (error.statusCode) {
        case 403:
          return 'You are not allowed to register visitors.';
        case 404:
          return 'Your unit could not be found.';
        case 409:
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

  /// Cancels a visitor by **Visitor ID**, then refreshes the visitor views.
  Future<VisitorSummary?> cancelVisitor(int id) async {
    if (isCancellingVisitor.value) return null;
    isCancellingVisitor.value = true;
    visitorCancelError.value = null;
    try {
      final cancelled = await useCases.cancelVisitor(id);
      await loadVisitors();
      await loadVisitorDetails(id, force: true);
      // The linked parking request and its slot may have changed on the
      // backend; tell Parking without importing it.
      _invalidation?.invalidateParking();
      return cancelled;
    } on AppException catch (error) {
      if (error is ApiException && error.isNotCancellable) {
        visitorCancelError.value =
            'This visitor can no longer be cancelled.';
        await loadVisitors();
        await loadVisitorDetails(id, force: true);
      } else {
        visitorCancelError.value = error.message;
      }
      return null;
    } catch (_) {
      visitorCancelError.value = 'Unable to cancel the visitor.';
      return null;
    } finally {
      isCancellingVisitor.value = false;
    }
  }

  /// Downloads the visitor pass by **Visitor ID** and saves the PDF.
  Future<PdfSaveResult?> downloadVisitorPass(int id) async {
    if (isDownloadingVisitorPass.value) return null;
    isDownloadingVisitorPass.value = true;
    visitorPassError.value = null;
    try {
      final response = await useCases.getVisitorPass(id);
      if (!PdfValidation.isValid(
        contentType: response.contentType,
        bytes: response.bytes,
      )) {
        visitorPassError.value = 'The downloaded file is not a valid PDF.';
        return null;
      }
      final fileName = PdfValidation.fileNameFromContentDisposition(
        response.contentDisposition,
        fallbackBase: 'Visitor-Pass-$id',
      );
      final saved = await _pdfFileSaver.save(
        bytes: response.bytes,
        fileName: fileName,
      );
      lastSavedVisitorPass.value = saved;
      return saved;
    } on AppException catch (error) {
      visitorPassError.value = error.message;
      return null;
    } catch (_) {
      visitorPassError.value = 'Unable to download the visitor pass.';
      return null;
    } finally {
      isDownloadingVisitorPass.value = false;
    }
  }

  /// Drops the previous resident's visitor data on sign-out.
  void clear() {
    _visitorsSeq++;
    _visitorsInFlight = null;
    _visitorsMoreInFlight = null;
    _visitorDetailInFlight = null;
    _visitorDetailInFlightId = null;
    visitors.clear();
    visitorsTotal.value = 0;
    visitorsPage.value = 0;
    isVisitorsLoading.value = false;
    isVisitorsLoadingMore.value = false;
    visitorsError.value = null;
    visitorDetails.value = null;
    isVisitorDetailLoading.value = false;
    visitorDetailError.value = null;
    isRegisteringVisitor.value = false;
    visitorRegistrationError.value = null;
    lastVisitorRegistration.value = null;
    _slotsInFlight = null;
    _slotsQuery = null;
    _slotsSeq++;
    availableSlots.clear();
    availableSlotsPage.value = 0;
    availableSlotsTotal.value = 0;
    isAvailableSlotsLoading.value = false;
    isAvailableSlotsLoadingMore.value = false;
    availableSlotsError.value = null;
    selectedSlotId.value = null;
    isCancellingVisitor.value = false;
    visitorCancelError.value = null;
    isDownloadingVisitorPass.value = false;
    visitorPassError.value = null;
    lastSavedVisitorPass.value = null;
  }
}
