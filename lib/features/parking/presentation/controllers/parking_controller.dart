import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/parking.dart';
import '../../domain/usecases/parking_usecases.dart';

class ParkingController extends GetxController {
  ParkingController(this.useCases);

  final ParkingUseCases useCases;

  final slots = <ParkingSlot>[].obs;
  final vehicles = <ResidentVehicle>[].obs;
  final requests = <VisitorParkingRequest>[].obs;
  final slotRequests = <ParkingSlotRequest>[].obs;

  final selectedSection = ParkingSection.myParking.obs;
  final requestFilter = ParkingRequestFilter.upcoming.obs;

  final isLoading = false.obs;
  final isSubmitting = false.obs;
  final isSubmittingSlotRequest = false.obs;
  final errorMessage = RxnString();

  @override
  void onInit() {
    super.onInit();
    loadParking();
  }

  int get slotCount => slots.length;

  /// Additional slots management has approved so far.
  ///
  /// Pending and rejected requests deliberately add nothing: the entitlement
  /// only grows after approval.
  int get approvedExtraSlots => slotRequests
      .where((request) => request.status.addsToEntitlement)
      .fold(0, (total, request) => total + request.requestedSlots);

  /// Assigned bays plus approved additional slots.
  int get entitledSlotCount => slots.length + approvedExtraSlots;

  int get activeRequestCount => requests
      .where((request) => request.status == VisitorRequestStatus.active)
      .length;

  List<VisitorParkingRequest> get visibleRequests => requests
      .where((request) => requestFilter.value.matches(request.status))
      .toList();

  List<VisitorParkingRequest> get upcomingRequests => requests
      .where((request) => ParkingRequestFilter.upcoming.matches(request.status))
      .toList();

  /// Latest-first preview lists for the Parking overview.
  ///
  /// They sort a copy and take three, so the full lists keep their existing
  /// order and filtering behavior on the detail pages. No API call is made:
  /// the data is already loaded by [loadParking].
  List<ParkingSlotRequest> get recentSlotRequests => _latestFirst(
    slotRequests,
    (request) => request.requestDate,
  ).take(3).toList();

  List<VisitorParkingRequest> get recentVisitorRequests =>
      _latestFirst(requests, (request) => request.requestedOn).take(3).toList();

  static List<T> _latestFirst<T>(
    Iterable<T> items,
    DateTime Function(T) dateOf,
  ) {
    final indexed = items.indexed.toList()
      ..sort((a, b) {
        final byDate = dateOf(b.$2).compareTo(dateOf(a.$2));
        // Equal dates keep the source order so the preview is deterministic.
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return <T>[for (final entry in indexed) entry.$2];
  }

  /// Resident identity for the slot summary, falling back to demo values when
  /// no session is available (tests, previews).
  String get residentName {
    if (Get.isRegistered<SessionController>()) {
      final name =
          Get.find<SessionController>().currentUser?.displayName.trim() ?? '';
      if (name.isNotEmpty) return name;
    }
    return 'Thant Zin Oo';
  }

  String get unitLabel {
    if (Get.isRegistered<SessionController>()) {
      final unit = Get.find<SessionController>().unitLabel.trim();
      if (unit.isNotEmpty) return unit;
    }
    return 'Unit A-1205';
  }

  void selectSection(ParkingSection section) {
    selectedSection.value = section;
  }

  void selectRequestFilter(ParkingRequestFilter filter) {
    requestFilter.value = filter;
  }

  VisitorParkingRequest? requestById(String id) {
    for (final request in requests) {
      if (request.id == id) return request;
    }
    return null;
  }

  ParkingSlotRequest? slotRequestById(String id) {
    for (final request in slotRequests) {
      if (request.id == id) return request;
    }
    return null;
  }

  Future<void> loadParking() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      slots.assignAll(await useCases.getMySlots());
      vehicles.assignAll(await useCases.getMyVehicles());
      requests.assignAll(await useCases.getVisitorRequests());
      slotRequests.assignAll(await useCases.getSlotRequests());
    } on AppException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = 'Unable to load parking information.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Submits a request for parking beyond the resident's entitlement.
  ///
  /// The request starts pending and is added to the list immediately. It never
  /// changes the assigned slots or the entitled count until management
  /// approves it.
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

  /// Registers a visitor vehicle. The resident never chooses a slot; the
  /// request starts pending and management assigns one later.
  Future<VisitorParkingRequest?> registerVisitorParking({
    required String visitorName,
    required String phone,
    required ResidentVehicleType vehicleType,
    required String brandModel,
    required String color,
    required String licensePlate,
    required DateTime visitDate,
    required String startTime,
    required String endTime,
    String purpose = '',
  }) async {
    if (isSubmitting.value) return null;

    final validation = VisitorParkingRules.validate(
      visitorName: visitorName,
      phone: phone,
      brandModel: brandModel,
      color: color,
      licensePlate: licensePlate,
      visitDate: visitDate,
      startTime: startTime,
      endTime: endTime,
    );
    if (validation != null) {
      errorMessage.value = validation;
      return null;
    }

    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final created = await useCases.registerVisitorParking(
        VisitorParkingRequest(
          id: '',
          visitorName: visitorName.trim(),
          phone: phone.trim(),
          vehicleType: vehicleType,
          brandModel: brandModel.trim(),
          color: color.trim(),
          licensePlate: licensePlate.trim().toUpperCase(),
          visitDate: VisitorParkingRules.dateOnly(visitDate),
          startTime: startTime,
          endTime: endTime,
          purpose: purpose.trim(),
          status: VisitorRequestStatus.pending,
          requestedOn: DateTime.now(),
        ),
      );
      requests.insert(0, created);
      requestFilter.value = ParkingRequestFilter.upcoming;
      selectedSection.value = ParkingSection.requests;
      return created;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to register the guest parking request.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Cancels a pending or approved request in place.
  Future<VisitorParkingRequest?> cancelVisitorParking(
    VisitorParkingRequest request,
  ) async {
    if (isSubmitting.value || !request.status.isCancellable) return null;

    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.cancelVisitorParking(request);
      final index = requests.indexWhere((item) => item.id == updated.id);
      if (index != -1) {
        requests[index] = updated;
      }
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to cancel the parking request.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }
}
