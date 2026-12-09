import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/api_exception.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/network/refresh_registry.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/super_print.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/condo_service.dart';
import '../../domain/services/service_scheduling.dart';
import '../../domain/usecases/condo_service_usecases.dart';

enum ServicesTab { catalogue, requests }

extension ServicesTabIndex on ServicesTab {
  /// Position in the tab strip, used to drive the highlighted segment.
  int get index => ServicesTab.values.indexOf(this);
}

class CondoServiceController extends GetxController {
  CondoServiceController(this.useCases);

  static const _activeStatus = 'active';
  static const _historyStatus = 'history';

  /// The registry key this controller re-fetches under.
  static const String screen = 'services';

  final CondoServiceUseCases useCases;
  final services = <CondoService>[].obs;
  final activeRequests = <ServiceRequest>[].obs;
  final historyRequests = <ServiceRequest>[].obs;
  final selectedService = Rxn<CondoService>();
  final selectedRequest = Rxn<ServiceRequest>();
  final tab = ServicesTab.catalogue.obs;
  final isLoading = false.obs;
  final isLoadingDetail = false.obs;
  final isLoadingMoreHistory = false.obs;
  final isSubmitting = false.obs;
  final isCancelling = false.obs;
  final errorMessage = RxnString();

  /// True while what is on screen came from the device rather than the API.
  final isShowingCachedData = false.obs;

  final historyPage = 1.obs;
  final historyLimit = 20.obs;
  final historyTotal = 0.obs;

  Worker? _sessionWorker;
  int? _loadedForUserId;

  /// Whether a cache snapshot or a server response exists for this account,
  /// even when that snapshot happens to be empty.
  bool _hasUsableData = false;

  Future<void>? _loadAllInFlight;

  List<ServiceRequest> get requests => <ServiceRequest>[
    ...activeRequests,
    ...historyRequests,
  ];

  bool get hasMoreHistory =>
      historyPage.value * historyLimit.value < historyTotal.value;

  SessionController? get _session => Get.isRegistered<SessionController>()
      ? Get.find<SessionController>()
      : null;

  /// The connectivity layer's registry, when it is registered.
  ///
  /// Nullable so the controller still works in a test that pumps services
  /// without the full app graph.
  RefreshRegistry? get _registry =>
      Get.isRegistered<RefreshRegistry>() ? Get.find<RefreshRegistry>() : null;

  ConnectivityService? get _connectivity =>
      Get.isRegistered<ConnectivityService>()
      ? Get.find<ConnectivityService>()
      : null;

  @override
  void onInit() {
    super.onInit();
    _registry?.register(screen, loadAll);
    final session = _session;
    if (session == null) {
      // No session graph (e.g. a unit test): keep the previous eager behaviour.
      loadAll();
      return;
    }
    // Wait for `/me` to publish the authenticated user before calling the
    // services API. Loading from this controller's onInit would run at app
    // start, before the session is restored, and the request would be rejected
    // with a 401.
    _sessionWorker = ever(session.session, (resident) {
      final userId = resident?.user.id;
      if (userId == null) {
        _loadedForUserId = null;
        _resetForAccount();
        return;
      }
      if (_loadedForUserId == userId) {
        return;
      }
      final switchingAccount =
          _loadedForUserId != null && _loadedForUserId != userId;
      _loadedForUserId = userId;
      if (switchingAccount) {
        _resetForAccount();
      }
      loadAll();
    });
    final userId = session.currentUser?.id;
    if (userId != null) {
      _loadedForUserId = userId;
      loadAll();
    }
  }

  @override
  void onClose() {
    _sessionWorker?.dispose();
    _registry?.unregister(screen);
    super.onClose();
  }

  int get openRequestCount => activeRequests.length;

  List<ServiceRequest> get pastRequests => historyRequests;

  double get pendingServiceFees => requests
      .where((request) => request.status != ServiceRequestStatus.cancelled)
      .fold(0, (total, request) => total + request.price);

  void selectTab(ServicesTab value) {
    tab.value = value;
  }

  void selectService(CondoService service) {
    selectedService.value = service;
    errorMessage.value = null;
    initSchedulingForService(service);
  }

  /// Loads API-driven unavailable periods for the already-selected service.
  ///
  /// The service itself is NOT re-fetched (`GET /services/{id}` removed); the
  /// previous page already provided `selectedService`. Reuses
  /// `GET /services/{id}/unavailable-periods`. Coalesces concurrent calls and
  /// discards stale responses; on error keeps already-loaded data.
  Future<void> loadUnavailablePeriods(String serviceId) async {
    await refreshAvailability(serviceId: serviceId);
  }

  void selectRequest(ServiceRequest request) {
    selectedRequest.value = request;
  }

  /// Loads both lists, cache first, then the API.
  ///
  /// Concurrent callers share the request already in flight so a reconnect and
  /// a pull-to-refresh cannot issue the same three GETs twice.
  Future<void> loadAll() {
    final existing = _loadAllInFlight;
    if (existing != null) {
      return existing;
    }
    final future = _loadAll();
    _loadAllInFlight = future;
    return future.whenComplete(() {
      if (identical(_loadAllInFlight, future)) {
        _loadAllInFlight = null;
      }
    });
  }

  Future<void> _loadAll() async {
    isLoading.value = true;
    errorMessage.value = null;

    if (!_hasUsableData) {
      await _hydrateFromCache();
    }

    // The radio can already say the device is offline. With a cached snapshot
    // there is nothing useful to ask the API, so keep what is on screen and
    // let the reconnect worker refresh it later.
    if (_connectivity?.isOnline.value == false && _hasUsableData) {
      isShowingCachedData.value = true;
      _registry?.markStale(screen);
      isLoading.value = false;
      return;
    }

    try {
      final results = await Future.wait<Object>([
        useCases.getServices(page: 1),
        useCases.getRequests(status: _activeStatus),
        useCases.getRequests(status: _historyStatus),
      ]);
      final loadedServices = results[0] as List<CondoService>;
      final active = results[1] as ServiceRequestPageResult;
      final history = results[2] as ServiceRequestPageResult;

      services.assignAll(loadedServices);
      activeRequests.assignAll(_sortActive(active.items));
      historyRequests.assignAll(_sortHistory(history.items));
      historyPage.value = history.page;
      historyLimit.value = history.limit;
      historyTotal.value = history.total;
      _hasUsableData = true;
      isShowingCachedData.value = false;
      _registry?.markFresh(screen);
      _refreshSelection();
    } on AppException catch (error) {
      _handleLoadFailure(error);
    } catch (_) {
      _handleLoadFailure(null, fallback: 'Unable to load condo services.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadMoreHistory() async {
    if (isLoading.value || isLoadingMoreHistory.value || !hasMoreHistory) {
      return;
    }

    if (_connectivity?.isOnline.value == false && _hasUsableData) {
      isShowingCachedData.value = true;
      _registry?.markStale(screen);
      return;
    }

    isLoadingMoreHistory.value = true;
    errorMessage.value = null;
    try {
      final nextPage = historyPage.value + 1;
      final history = await useCases.getRequests(
        status: _historyStatus,
        page: nextPage,
      );
      final knownIds = historyRequests.map((request) => request.id).toSet();
      historyRequests.addAll(
        history.items.where((request) => !knownIds.contains(request.id)),
      );
      historyRequests.assignAll(_sortHistory(historyRequests));
      historyPage.value = history.page;
      historyLimit.value = history.limit;
      historyTotal.value = history.total;
      _hasUsableData = true;
      isShowingCachedData.value = false;
      _registry?.markFresh(screen);
    } on AppException catch (error) {
      _handleLoadFailure(
        error,
        fallback: 'Unable to load older service requests.',
      );
    } catch (_) {
      _handleLoadFailure(
        null,
        fallback: 'Unable to load older service requests.',
      );
    } finally {
      isLoadingMoreHistory.value = false;
    }
  }

  Future<ServiceRequest?> bookService({
    required CondoService service,
    required String date,
    required String slot,
    int? slotId,
    Map<String, dynamic> bookingDetails = const <String, dynamic>{},
    String notes = '',
  }) async {
    // Guard against duplicate submissions when Confirm is tapped rapidly.
    if (isSubmitting.value) return null;

    // Never trust a widget-captured slot. Re-read availability immediately
    // before constructing the booking, and verify the supplied payload matches.
    final currentSlot = selectedSlot;
    final currentPeriods = schedulingUnavailablePeriods;
    final currentDate = selectedDate.value;
    final expectedDate = scheduledDateForBooking;
    final expectedSlot = bookingSlotValue;
    final expectedSlotId = schedulingUnavailablePeriods != null
        ? null
        : selectedSlotId.value;
    if (!canConfirm ||
        currentSlot == null ||
        currentPeriods == null ||
        currentDate == null ||
        currentSlot.id != selectedSlotId.value ||
        date != expectedDate ||
        slot != expectedSlot ||
        slotId != expectedSlotId ||
        !ServiceScheduling.isSlotStillAvailable(
          service,
          currentDate,
          currentSlot.id,
          unavailablePeriods: currentPeriods,
          timezone: schedulingTimezone,
        )) {
      errorMessage.value =
          'That time slot is no longer available. Pick another.';
      return null;
    }

    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final request = await useCases.createRequest(
        ServiceRequest(
          id: 'local-service-request',
          serviceId: service.id,
          serviceName: service.name,
          // API-driven category; carry id/code/label through, null-safe.
          categoryInfo: ServiceRequestCategory(
            id: service.categoryId ?? 0,
            code: service.categoryCode,
            label: service.categoryLabel ?? '',
          ),
          scheduledDate: date,
          scheduledSlot: slot,
          // Service zone for the payload's one-time UTC conversion.
          timezone: schedulingTimezone,
          status: ServiceRequestStatus.requested,
          price: service.price,
          requestedOn: 'Sep 25, 2026',
          provider: service.provider,
          notes: notes,
          slotId: slotId,
          bookingDetails: bookingDetails,
        ),
      );
      _replaceRequest(request);
      selectedRequest.value = request;
      return request;
    } on ApiException catch (error) {
      if (_isSlotConflict(error)) {
        selectedSlotId.value = null;
        await refreshAvailability(serviceId: service.id);
        errorMessage.value =
            'That time slot is no longer available. Pick another.';
      } else {
        errorMessage.value = error.message;
      }
      return null;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to book this service.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  static bool _isSlotConflict(ApiException error) {
    if (error.statusCode == 409) return true;
    final code = error.code?.trim().toLowerCase();
    return code == 'slot_conflict' ||
        code == 'slot_unavailable' ||
        code == 'slot_not_available' ||
        code == 'unavailable_slot';
  }

  Future<ServiceRequest?> advanceRequest(ServiceRequest request) async {
    final next = request.status.next;
    if (next == null) {
      return request;
    }
    return _run(request, () => useCases.updateStatus(request, next));
  }

  Future<ServiceRequest?> cancelRequest(ServiceRequest request) async {
    if (isCancelling.value) {
      return null;
    }
    if (request.status != ServiceRequestStatus.requested) {
      errorMessage.value = 'Only requested service requests can be cancelled.';
      return null;
    }
    isCancelling.value = true;
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.cancelRequest(request);
      _replaceRequest(updated);
      selectedRequest.value = updated;
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to cancel the service request.';
      return null;
    } finally {
      isCancelling.value = false;
      isSubmitting.value = false;
    }
  }

  Future<ServiceRequest?> rateRequest(
    ServiceRequest request,
    int rating,
    String feedback,
  ) {
    return _run(request, () => useCases.rateRequest(request, rating, feedback));
  }

  Future<ServiceRequest?> _run(
    ServiceRequest request,
    Future<ServiceRequest> Function() action,
  ) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await action();
      _replaceRequest(updated);
      selectedRequest.value = updated;
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to update the service request.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Puts the device's copy on screen before the API answers.
  Future<void> _hydrateFromCache() async {
    try {
      final cachedServices = await useCases.getCachedServices();
      final active = await useCases.getCachedRequests(status: _activeStatus);
      final history = await useCases.getCachedRequests(status: _historyStatus);

      if (cachedServices != null) {
        services.assignAll(cachedServices);
        _hasUsableData = true;
      }
      if (active != null) {
        activeRequests.assignAll(_sortActive(active.items));
        _hasUsableData = true;
      }
      if (history != null) {
        historyRequests.assignAll(_sortHistory(history.items));
        historyPage.value = history.page;
        historyLimit.value = history.limit;
        historyTotal.value = history.total;
        _hasUsableData = true;
      }
      _refreshSelection();
    } catch (_) {
      // The cache is only a head start; a broken row must not stop the request.
    }
  }

  void _handleLoadFailure(Object? error, {String? fallback}) {
    if (_hasUsableData) {
      // Older data is better than an error screen, and the notice on the page
      // says where it came from.
      isShowingCachedData.value = true;
    } else {
      errorMessage.value = error is AppException
          ? error.message
          : (fallback ?? 'Unable to load condo services.');
    }
    if (error is ApiException && error.isRetryable) {
      _registry?.markStale(screen);
    }
  }

  /// Clears everything that belonged to the previous resident.
  void _resetForAccount() {
    services.clear();
    activeRequests.clear();
    historyRequests.clear();
    selectedService.value = null;
    selectedRequest.value = null;
    historyPage.value = 1;
    historyLimit.value = 20;
    historyTotal.value = 0;
    _hasUsableData = false;
    isShowingCachedData.value = false;
    errorMessage.value = null;
    clearScheduling();
  }

  void _refreshSelection() {
    final service = selectedService.value;
    if (service != null) {
      selectedService.value = _findService(service.id) ?? service;
      initSchedulingForService(selectedService.value!);
    }
    final request = selectedRequest.value;
    if (request != null) {
      selectedRequest.value = _findRequest(request.id) ?? request;
    }
  }

  void _replaceRequest(ServiceRequest updated) {
    final wasHistory = historyRequests.any((item) => item.id == updated.id);
    activeRequests.removeWhere((item) => item.id == updated.id);
    historyRequests.removeWhere((item) => item.id == updated.id);

    if (updated.status.isHistory) {
      historyRequests.add(updated);
      historyRequests.assignAll(_sortHistory(historyRequests));
      if (!wasHistory) {
        historyTotal.value = historyTotal.value + 1;
      }
      return;
    }

    activeRequests.add(updated);
    activeRequests.assignAll(_sortActive(activeRequests));
    if (wasHistory && historyTotal.value > 0) {
      historyTotal.value = historyTotal.value - 1;
    }
  }

  List<ServiceRequest> _sortActive(Iterable<ServiceRequest> items) =>
      items.toList()..sort((a, b) => _startOf(a).compareTo(_startOf(b)));

  List<ServiceRequest> _sortHistory(Iterable<ServiceRequest> items) =>
      items.toList()..sort((a, b) => _startOf(b).compareTo(_startOf(a)));

  DateTime _startOf(ServiceRequest request) {
    final date = AppDates.parse(request.scheduledDate);
    final start = request.scheduledSlot
        .split(RegExp(r'\s*[-ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã…â€œ]\s*'))
        .first
        .trim();
    final parts = start.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts.first) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  // ---------------------------------------------------------------------------
  // Service request scheduling (date & time selection)
  //
  // Reactive state lives here on the existing controller; pure calendar/slot
  // maths lives in `ServiceScheduling`. Unavailable periods are loaded once
  // through `loadUnavailablePeriods` (`GET /services/{id}/unavailable-periods`);
  // slots are generated from the service's `booking_time_settings` (working
  // hours + duration) and disabled on half-open overlap.
  // Selecting a date recomputes slots in memory (no per-date call); refresh
  // re-uses `getUnavailablePeriods` with in-flight de-duplication. No duplicate
  // controllers, API calls, or models.
  // ---------------------------------------------------------------------------

  /// Currently selected booking date (local, date-only).
  final selectedDate = Rxn<DateTime>();

  /// `yyyy-MM-dd` key of [selectedDate], matching `ServiceAvailableDate.date`.
  final RxnString selectedDateKey = RxnString();

  /// Original API date (`ServiceAvailableDate.sourceDate`) for the booking
  /// payload; falls back to [selectedDateKey].
  final RxnString selectedSourceDate = RxnString();

  /// Currently selected available time slot id.
  final Rxn<int> selectedSlotId = Rxn<int>();

  /// The calendar month currently shown (first-of-month).
  ///
  /// `late` so the initial value can use [schedulingTimezone] (the service
  /// timezone) instead of hardcoding UTC or the device timezone.
  late final Rx<DateTime> visibleMonth = ServiceScheduling.firstOfMonth(
    ServiceScheduling.todayInTimezone(schedulingTimezone),
  ).obs;

  /// Active Morning/Afternoon tab. Never loses the selected date.
  final Rx<ServiceTimePeriod> selectedTimePeriod =
      ServiceTimePeriod.morning.obs;

  /// Availability refresh state (`GET /services/{id}/unavailable-periods`).
  final isAvailabilityLoading = false.obs;

  /// API-driven unavailable periods + preserved timezone for the loaded service.
  /// Null means not loaded; an explicitly empty period list means no blockers.
  final unavailablePeriods = Rxn<ServiceUnavailablePeriods>();

  /// Unavailable periods list, or null when not loaded. Null is never `[]`.
  List<UnavailablePeriod>? get schedulingUnavailablePeriods =>
      unavailablePeriods.value?.periods;

  /// Explicit documented fallback when no valid service timezone is configured.
  /// The API `unavailablePeriods.timezone` and the device timezone are NOT
  /// used as scheduling fallbacks.
  static const String defaultSchedulingTimezone = 'Asia/Yangon';

  static final Set<String> _warnedUnknownTimezones = <String>{};

  /// Single authoritative effective timezone for slot generation, overlap,
  /// `past`, calendar, and display.
  ///
  /// Uses the configured `service.timezone` (e.g. `Asia/Yangon`, UTC+6:30).
  /// The API `unavailablePeriods.timezone` does NOT override it; unavailable
  /// timestamps are parsed as absolute instants separately. Never inferred
  /// from device local time. A missing/blank configured timezone uses
  /// [defaultSchedulingTimezone]; an unknown non-empty one falls back to it
  /// with a warning. Unavailable-period timestamps remain absolute UTC
  /// instants and are compared against generated slot instants in this one
  /// timezone.
  String get schedulingTimezone {
    final configured = selectedService.value?.timezone.trim() ?? '';
    if (configured.isEmpty) return defaultSchedulingTimezone;
    if (ServiceScheduling.isSupportedTimezone(configured)) return configured;
    if (_warnedUnknownTimezones.add(configured)) {
      superPrint(
        'Unknown service timezone "$configured"; '
        'falling back to $defaultSchedulingTimezone.',
        title: 'Services',
      );
    }
    return defaultSchedulingTimezone;
  }
  final RxnString availabilityError = RxnString();

  String _schedulingServiceId = "";
  Future<void>? _availabilityRefreshInFlight;
  int _availabilityRefreshSeq = 0;

  /// Availability can be confirmed only after a successful, complete load.
  bool get isAvailabilityReady =>
      !isAvailabilityLoading.value &&
      availabilityError.value == null &&
      unavailablePeriods.value != null;

  /// The selected available slot, re-read from current availability so a slot
  /// that has since become unavailable is never treated as selected.
  ServiceTimeSlot? get selectedSlot {
    final service = selectedService.value;
    final date = selectedDate.value;
    final periods = schedulingUnavailablePeriods;
    if (!isAvailabilityReady ||
        service == null ||
        date == null ||
        periods == null) {
      return null;
    }
    final slot = ServiceScheduling.slotById(
      service,
      date,
      selectedSlotId.value,
      unavailablePeriods: periods,
      timezone: schedulingTimezone,
    );
    if (slot == null || !ServiceScheduling.slotIsSelectable(slot)) return null;
    return slot;
  }

  /// `scheduledDate` value for the booking payload: original API date when
  /// known, else the local `yyyy-MM-dd` key. Always matches [selectedDate].
  String? get scheduledDateForBooking {
    final source = selectedSourceDate.value?.trim();
    if (source != null && source.isNotEmpty) return source;
    return selectedDateKey.value;
  }

  /// `scheduledSlot` value for the booking payload (original API times).
  String? get bookingSlotValue {
    final slot = selectedSlot;
    if (slot == null) return null;
    return ServiceScheduling.bookingSlotValue(slot);
  }

  /// Source-date + slot combination used for Confirm gating.
  bool get canConfirm {
    if (isSubmitting.value || !isAvailabilityReady) return false;
    final service = selectedService.value;
    if (service == null || !service.isActive) return false;
    final date = selectedDate.value;
    if (date == null || selectedDateKey.value == null) return false;
    if (ServiceScheduling.isPastInTimezone(date, schedulingTimezone)) {
      return false;
    }
    final slot = selectedSlot;
    return slot != null && ServiceScheduling.slotIsSelectable(slot);
  }

  /// All slots for the selected date (available + booked), time-ordered.
  List<ServiceTimeSlot> get selectedDateSlots {
    final service = selectedService.value;
    final date = selectedDate.value;
    final periods = schedulingUnavailablePeriods;
    if (!isAvailabilityReady ||
        service == null ||
        date == null ||
        periods == null) {
      return const <ServiceTimeSlot>[];
    }
    return ServiceScheduling.slotsForDate(
      service,
      date,
      unavailablePeriods: periods,
      timezone: schedulingTimezone,
    );
  }

  /// Total available (non-booked) slots on the selected date.
  int get selectedDateAvailableCount =>
      ServiceScheduling.availableSlotCount(selectedDateSlots);

  /// Available count for a period on the selected date.
  int availableCountForPeriod(ServiceTimePeriod period) =>
      ServiceScheduling.availableCountForPeriod(selectedDateSlots, period);

  /// Slots shown for the active period; underlying availability is unchanged.
  List<ServiceTimeSlot> get visibleSlots => ServiceScheduling.slotsForPeriod(
    selectedDateSlots,
    selectedTimePeriod.value,
  );

  /// Human label for the selected visit, e.g. `Dec 1, 2026 ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· 9:00 AM ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã…â€œ 11:00 AM`.
  String? get selectedVisitLabel {
    final slot = selectedSlot;
    final date = selectedDate.value;
    if (slot == null || date == null) return null;
    return '${ServiceScheduling.formatDate(date)} · '
        '${ServiceScheduling.slotLabel(slot)}';
  }

  /// Time-slot header right side: selected date + available count.
  String? get timeSlotHeaderLabel {
    final date = selectedDate.value;
    if (date == null) return null;
    return ServiceScheduling.formatDate(date);
  }

  // --- Scheduling actions --------------------------------------------------

  /// (Re)builds scheduling state for a freshly loaded [service].
  /// Keeps the current selection only when it is still valid.
  void initSchedulingForService(CondoService service) {
    final sameService = _schedulingServiceId == service.id;
    _schedulingServiceId = service.id;
    selectedService.value = service;

    if (!sameService) {
      // Never carry availability, selection, or in-flight results across services.
      _availabilityRefreshSeq++;
      _availabilityRefreshInFlight = null;
      unavailablePeriods.value = null;
      availabilityError.value = null;
      isAvailabilityLoading.value = false;
      selectedDate.value = null;
      selectedDateKey.value = null;
      selectedSourceDate.value = null;
      selectedSlotId.value = null;
      selectedTimePeriod.value = ServiceTimePeriod.morning;
      visibleMonth.value = ServiceScheduling.firstOfMonth(
        ServiceScheduling.todayInTimezone(schedulingTimezone),
      );
    }

    // Do not infer booking slots from `available_dates`, and do not auto-select
    // until unavailable periods have been loaded successfully.
    if (unavailablePeriods.value != null && availabilityError.value == null) {
      _applyAvailability(service);
    }
  }

  /// Clears all scheduling state (e.g. on account reset).
  void clearScheduling() {
    _schedulingServiceId = "";
    selectedDate.value = null;
    selectedDateKey.value = null;
    selectedSourceDate.value = null;
    selectedSlotId.value = null;
    selectedTimePeriod.value = ServiceTimePeriod.morning;
    availabilityError.value = null;
    isAvailabilityLoading.value = false;
    unavailablePeriods.value = null;
    _availabilityRefreshInFlight = null;
    _availabilityRefreshSeq++;
    visibleMonth.value = ServiceScheduling.firstOfMonth(
      ServiceScheduling.todayInTimezone(schedulingTimezone),
    );
  }

  /// Selects any non-past calendar date, including dates with no available slots.
  /// Availability is recomputed in memory; no per-date network call is made.
  void onDateSelected(DateTime date) {
    final service = selectedService.value;
    final day = ServiceScheduling.dateOnly(date);
    if (service == null || !isAvailabilityReady) return;
    if (!ServiceScheduling.isDateSelectable(
      service,
      day,
      timezone: schedulingTimezone,
    )) {
      return;
    }
    final key = ServiceScheduling.dateKey(day);
    selectedDate.value = day;
    selectedDateKey.value = key;
    selectedSourceDate.value = key;
    // Slot ids repeat on every date; never carry a selection across dates.
    selectedSlotId.value = null;
    _revalidateSelectedSlot(service);
  }

  /// Month navigation; never clears the selected date.
  void goToPreviousMonth() {
    visibleMonth.value = ServiceScheduling.addMonths(visibleMonth.value, -1);
  }

  void goToNextMonth() {
    visibleMonth.value = ServiceScheduling.addMonths(visibleMonth.value, 1);
  }

  void setTimePeriod(ServiceTimePeriod period) {
    selectedTimePeriod.value = period; // selected date is untouched
  }

  /// Selects an available slot. Booked/unavailable slots are ignored, and the
  /// slot must still exist in current availability.
  void selectSlot(ServiceTimeSlot slot) {
    final service = selectedService.value;
    final date = selectedDate.value;
    final periods = schedulingUnavailablePeriods;
    if (!isAvailabilityReady ||
        service == null ||
        date == null ||
        periods == null ||
        !ServiceScheduling.slotIsSelectable(slot)) {
      return;
    }
    if (!ServiceScheduling.isSlotStillAvailable(
      service,
      date,
      slot.id,
      unavailablePeriods: periods,
      timezone: schedulingTimezone,
    )) {
      return;
    }
    selectedSlotId.value = slot.id;
  }

  /// Refreshes availability through `GET /services/{id}/unavailable-periods`.
  ///
  /// Concurrent callers share one future. Stale responses are discarded.
  /// A failed refresh is not readiness; last-good data is retained only for
  /// display and can never be used to confirm booking.
  Future<void> refreshAvailability({String? serviceId}) {
    final existing = _availabilityRefreshInFlight;
    if (existing != null) return existing;

    final service = selectedService.value;
    if (service == null) return Future<void>.value();

    final future = _refreshAvailability(service, serviceId ?? service.id);
    late final Future<void> completion;
    completion = future.whenComplete(() {
      if (identical(_availabilityRefreshInFlight, completion)) {
        _availabilityRefreshInFlight = null;
      }
    });
    _availabilityRefreshInFlight = completion;
    return completion;
  }

  Future<void> _refreshAvailability(
    CondoService service,
    String resolvedServiceId,
  ) async {
    isAvailabilityLoading.value = true;
    availabilityError.value = null;
    final seq = ++_availabilityRefreshSeq;

    try {
      final loaded = await useCases.getUnavailablePeriods(resolvedServiceId);
      if (seq != _availabilityRefreshSeq) return;
      if (selectedService.value?.id != service.id) return;

      unavailablePeriods.value = loaded;
      _applyAvailability(service);
    } on AppException catch (error) {
      if (seq == _availabilityRefreshSeq) {
        availabilityError.value = error.message;
        selectedSlotId.value = null;
      }
    } on FormatException {
      if (seq == _availabilityRefreshSeq) {
        availabilityError.value = 'Unable to read service availability.';
        selectedSlotId.value = null;
      }
    } catch (_) {
      if (seq == _availabilityRefreshSeq) {
        availabilityError.value = 'Unable to refresh availability.';
        selectedSlotId.value = null;
      }
    } finally {
      if (seq == _availabilityRefreshSeq) {
        isAvailabilityLoading.value = false;
      }
    }
  }

  void _syncSourceDate(CondoService service) {
    final date = selectedDate.value;
    selectedSourceDate.value = date == null
        ? null
        : (selectedDateKey.value ?? ServiceScheduling.dateKey(date));
  }

  /// Applies the successfully loaded availability snapshot.
  void _applyAvailability(CondoService service) {
    final periods = unavailablePeriods.value?.periods;
    if (periods == null) return;
    final zone = schedulingTimezone;

    final current = selectedDate.value;
    final currentIsValid =
        current != null && !ServiceScheduling.isPastInTimezone(current, zone);
    if (!currentIsValid) {
      // Initialization chooses first-available; it does not require manual
      // dates with no available slots to remain selectable afterward.
      final first = ServiceScheduling.firstSelectableDate(
        service,
        unavailablePeriods: periods,
        timezone: zone,
      );
      selectedDate.value = first;
      selectedDateKey.value = first == null
          ? null
          : ServiceScheduling.dateKey(first);
      if (first != null) {
        visibleMonth.value = ServiceScheduling.firstOfMonth(first);
      }
    }
    _syncSourceDate(service);
    _revalidateSelectedSlot(service);
  }

  /// Clears invalid slots without moving a valid manually selected date.
  void _revalidateSelectedSlot(CondoService service) {
    final date = selectedDate.value;
    final periods = unavailablePeriods.value?.periods;
    final slotId = selectedSlotId.value;
    if (slotId == null) return;
    final stillValid =
        date != null &&
        periods != null &&
        ServiceScheduling.isSlotStillAvailable(
          service,
          date,
          slotId,
          unavailablePeriods: periods,
          timezone: schedulingTimezone,
        );
    if (!stillValid) {
      selectedSlotId.value = null;
    }
  }

  CondoService? _findService(String id) {
    for (final service in services) {
      if (service.id == id) {
        return service;
      }
    }
    return null;
  }

  ServiceRequest? _findRequest(String id) {
    for (final request in requests) {
      if (request.id == id) {
        return request;
      }
    }
    return null;
  }
}
