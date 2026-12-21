import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/files/pdf_file_saver.dart';
import '../../../../core/files/pdf_validation.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/parking_visitor.dart';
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
    isCancellingVisitor.value = false;
    visitorCancelError.value = null;
    isDownloadingVisitorPass.value = false;
    visitorPassError.value = null;
    lastSavedVisitorPass.value = null;
  }
}
