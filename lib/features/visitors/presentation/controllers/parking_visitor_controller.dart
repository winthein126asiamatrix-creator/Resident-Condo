import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/files/pdf_file_saver.dart';
import '../../../../core/files/pdf_validation.dart';
import '../../../../core/network/api_exception.dart';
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
  }) : _sessionController = sessionController,
       _pdfFileSaver = pdfFileSaver ?? const PdfFileSaver();

  final ParkingVisitorUseCases useCases;
  final SessionController? _sessionController;
  final PdfFileSaver _pdfFileSaver;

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

  static const int visitorsPageSize = 20;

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

  /// Registers a visitor through `POST /parking/visitors`.
  ///
  /// A vehicle registration may also create an *unassigned* parking request;
  /// the caller must never claim a slot was assigned unless the response says
  /// so. Duplicate submissions are ignored while one is in flight.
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
      return cancelled;
    } on AppException catch (error) {
      visitorCancelError.value = error.message;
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
    isCancellingVisitor.value = false;
    visitorCancelError.value = null;
    isDownloadingVisitorPass.value = false;
    visitorPassError.value = null;
    lastSavedVisitorPass.value = null;
  }
}
