import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/network/refresh_registry.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../domain/entities/complaint.dart';
import '../../domain/usecases/complaint_usecases.dart';

class ComplaintController extends GetxController {
  ComplaintController(this.useCases);

  static const String screen = 'complaints';
  static const String detailScreen = 'complaints:detail';
  static const int pageSize = 20;

  final ComplaintUseCases useCases;

  final complaints = <Complaint>[].obs;
  final categories = <ComplaintCategoryOption>[].obs;
  final summary = Rxn<ComplaintSummary>();
  final selectedComplaint = Rxn<Complaint>();

  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final isLoadingCategories = false.obs;
  final isLoadingDetail = false.obs;
  final isSubmitting = false.obs;
  final isWithdrawing = false.obs;
  final isSendingComment = false.obs;
  final errorMessage = RxnString();
  final categoriesError = RxnString();
  final detailError = RxnString();
  final isShowingCachedData = false.obs;
  final lastUpdatedAt = Rxn<DateTime>();

  final page = 1.obs;
  final limit = pageSize.obs;
  final total = 0.obs;

  Worker? _sessionWorker;
  int? _loadedForUserId;
  bool _hasUsableData = false;
  Future<void>? _loadInFlight;
  Future<void>? _categoriesInFlight;
  Future<void>? _detailInFlight;
  int _requestSeq = 0;
  int _detailSeq = 0;
  int? _activeDetailId;

  String? _createIdempotencyKey;
  String? _createSignature;
  final Map<int, String> _withdrawKeys = <int, String>{};
  final Map<String, String> _commentKeys = <String, String>{};

  SessionController? get _session => Get.isRegistered<SessionController>()
      ? Get.find<SessionController>()
      : null;

  RefreshRegistry? get _registry =>
      Get.isRegistered<RefreshRegistry>() ? Get.find<RefreshRegistry>() : null;

  ConnectivityService? get _connectivity =>
      Get.isRegistered<ConnectivityService>()
      ? Get.find<ConnectivityService>()
      : null;

  int? get _currentUserId {
    final userId = _session?.currentUser?.id;
    return userId != null && userId > 0 ? userId : null;
  }

  String? get _accountKey => _currentUserId?.toString();

  int? get currentUserId => _currentUserId;

  String get currentUnitLabel => _session?.unitLabel ?? '';

  bool get hasMore => page.value * limit.value < total.value;

  int get openCount =>
      summary.value?.openCount ??
      complaints.where((complaint) => complaint.isOpen).length;

  int get closedCount =>
      summary.value?.closedCount ??
      complaints.where((complaint) => complaint.isClosed).length;

  List<Complaint> get openComplaints =>
      complaints.where((complaint) => complaint.isOpen).toList();

  List<Complaint> get closedComplaints =>
      complaints.where((complaint) => complaint.isClosed).toList();

  /// Categories come straight from `GET /complaints/categories` (and its
  /// cache); there is no local fallback list.
  List<ComplaintCategoryOption> get categoryOptions {
    return categories
        .where((category) => category.isActive && category.code.isNotEmpty)
        .toList();
  }

  /// Resolves a complaint's display label from the backend catalog, falling
  /// back only to an API-provided `category_label`. Never invents a name.
  String categoryLabelFor(String code, [String? apiLabel]) {
    for (final option in categories) {
      if (option.code == code) return option.label;
    }
    return apiLabel ?? '';
  }

  @override
  void onInit() {
    super.onInit();
    _registry?.register(screen, loadComplaints);
    _registry?.register(
      detailScreen,
      () => loadSelectedComplaintDetail(forceRefresh: true),
    );

    final session = _session;
    if (session == null) {
      loadCategories();
      return;
    }

    _sessionWorker = ever(session.session, (resident) {
      final userId = resident?.user.id;
      if (userId == null || userId <= 0) {
        _loadedForUserId = null;
        _resetForAccount();
        return;
      }
      if (_loadedForUserId == userId) return;
      final switchingAccount =
          _loadedForUserId != null && _loadedForUserId != userId;
      _loadedForUserId = userId;
      if (switchingAccount) _resetForAccount();
      loadComplaints();
      loadCategories();
    });

    final userId = session.currentUser?.id;
    if (userId != null && userId > 0) {
      _loadedForUserId = userId;
      loadComplaints();
    }
    loadCategories();
  }

  @override
  void onClose() {
    _sessionWorker?.dispose();
    _registry?.unregister(screen);
    _registry?.unregister(detailScreen);
    super.onClose();
  }

  Future<void> loadCategories({bool forceRefresh = false}) {
    final inFlight = _categoriesInFlight;
    if (inFlight != null) return inFlight;
    final future = _loadCategories(forceRefresh: forceRefresh);
    _categoriesInFlight = future;
    future.whenComplete(() {
      if (identical(_categoriesInFlight, future)) {
        _categoriesInFlight = null;
      }
    });
    return future;
  }

  Future<void> _loadCategories({required bool forceRefresh}) async {
    isLoadingCategories.value = true;
    categoriesError.value = null;
    try {
      final loaded = await useCases.getCategories(forceRefresh: forceRefresh);
      if (loaded.isNotEmpty) {
        categories.assignAll(loaded);
      } else if (categories.isEmpty) {
        final cached = await useCases.getCachedCategories();
        if (cached != null) categories.assignAll(cached);
      }
    } on AppException catch (error) {
      categoriesError.value = error.message;
    } catch (_) {
      categoriesError.value = 'Unable to load complaint categories.';
    } finally {
      isLoadingCategories.value = false;
    }
  }

  Future<void> loadComplaints() => _loadAll(forceRefresh: false);

  Future<void> refreshComplaints() => _loadAll(forceRefresh: true);

  Future<void> _loadAll({required bool forceRefresh}) {
    final existing = _loadInFlight;
    if (existing != null) return existing;
    final future = _loadAllInternal(forceRefresh: forceRefresh);
    _loadInFlight = future;
    return future.whenComplete(() {
      if (identical(_loadInFlight, future)) _loadInFlight = null;
    });
  }

  Future<void> _loadAllInternal({required bool forceRefresh}) async {
    final accountKey = _accountKey;
    if (accountKey == null) return;

    isLoading.value = true;
    errorMessage.value = null;

    if (!_hasUsableData && !forceRefresh) {
      await _hydrateFromCache(accountKey);
    }

    if (_connectivity?.isOnline.value == false && _hasUsableData) {
      isShowingCachedData.value = true;
      _registry?.markStale(screen);
      isLoading.value = false;
      return;
    }

    final seq = ++_requestSeq;
    try {
      final result = await useCases.getComplaints(
        accountKey: accountKey,
        page: 1,
        limit: limit.value,
        forceRefresh: true,
      );
      if (seq != _requestSeq || accountKey != _accountKey) return;
      complaints.assignAll(result.items);
      page.value = result.page;
      limit.value = result.limit;
      total.value = result.total;
      summary.value = result.summary;
      _hasUsableData = true;
      isShowingCachedData.value = false;
      lastUpdatedAt.value = DateTime.now();
      _registry?.markFresh(screen);
      _refreshSelection();
    } on AppException catch (error) {
      _handleLoadFailure(error);
    } catch (_) {
      _handleLoadFailure(null);
    } finally {
      if (seq == _requestSeq) isLoading.value = false;
    }
  }

  Future<void> loadMore() async {
    final accountKey = _accountKey;
    if (accountKey == null ||
        isLoading.value ||
        isLoadingMore.value ||
        !hasMore) {
      return;
    }
    if (_connectivity?.isOnline.value == false) {
      isShowingCachedData.value = true;
      _registry?.markStale(screen);
      return;
    }

    isLoadingMore.value = true;
    final seq = _requestSeq;
    try {
      final result = await useCases.getComplaints(
        accountKey: accountKey,
        page: page.value + 1,
        limit: limit.value,
        forceRefresh: true,
      );
      if (seq != _requestSeq || accountKey != _accountKey) return;
      final knownIds = complaints.map((item) => item.id).toSet();
      complaints.addAll(
        result.items.where((item) => !knownIds.contains(item.id)),
      );
      page.value = result.page;
      limit.value = result.limit;
      total.value = result.total;
      summary.value = result.summary;
      _hasUsableData = true;
      isShowingCachedData.value = false;
      _registry?.markFresh(screen);
      _refreshSelection();
    } on AppException catch (error) {
      if (_hasUsableData) {
        isShowingCachedData.value = true;
      } else {
        errorMessage.value = error.message;
      }
    } catch (_) {
      if (_hasUsableData) {
        isShowingCachedData.value = true;
      } else {
        errorMessage.value = 'Unable to load more complaints.';
      }
    } finally {
      isLoadingMore.value = false;
    }
  }

  void selectComplaint(Complaint complaint) {
    selectedComplaint.value = complaint;
    _activeDetailId = complaint.id;
    detailError.value = null;
  }

  Future<void> loadComplaintDetail(int id, {bool forceRefresh = false}) async {
    if (id <= 0) {
      _activeDetailId = null;
      selectedComplaint.value = null;
      detailError.value = 'Complaint details are unavailable.';
      return;
    }
    _activeDetailId = id;
    final existing = _currentComplaint(id);
    if (existing != null) {
      selectedComplaint.value = existing;
    } else if (selectedComplaint.value?.id != id) {
      selectedComplaint.value = null;
    }
    detailError.value = null;
    return loadSelectedComplaintDetail(forceRefresh: forceRefresh);
  }

  Future<void> loadSelectedComplaintDetail({bool forceRefresh = false}) async {
    final id = _activeDetailId ?? selectedComplaint.value?.id;
    if (id == null || id <= 0) return;
    final accountKey = _accountKey;
    if (accountKey == null) {
      detailError.value = 'Sign in again to view this complaint.';
      return;
    }
    final existing = _detailInFlight;
    if (existing != null && !forceRefresh) return existing;

    final future = _loadDetail(id, accountKey, forceRefresh);
    _detailInFlight = future;
    return future.whenComplete(() {
      if (identical(_detailInFlight, future)) _detailInFlight = null;
    });
  }

  Future<void> _loadDetail(int id, String accountKey, bool forceRefresh) async {
    isLoadingDetail.value = true;
    detailError.value = null;
    final seq = ++_detailSeq;
    try {
      final loaded = await useCases.getComplaint(
        accountKey,
        id,
        forceRefresh: forceRefresh,
      );
      if (seq != _detailSeq || accountKey != _accountKey) return;
      final merged = _mergeListSnapshot(loaded, _currentComplaint(id));
      selectedComplaint.value = merged;
      _activeDetailId = merged.id;
      _replace(merged);
      _registry?.markFresh(detailScreen);
    } on AppException catch (error) {
      detailError.value = error.message;
      if (error is ApiException && error.isRetryable) {
        _registry?.markStale(detailScreen);
      }
    } catch (_) {
      detailError.value = 'Unable to load complaint details.';
      _registry?.markStale(detailScreen);
    } finally {
      if (seq == _detailSeq) isLoadingDetail.value = false;
    }
  }

  Future<Complaint?> fileComplaint({
    required String categoryCode,
    required String subject,
    required String description,
    String? location,
  }) async {
    final validCategory = categories.any(
      (option) => option.isActive && option.code == categoryCode,
    );
    if (!validCategory) {
      errorMessage.value = 'Select a valid category before submitting.';
      return null;
    }
    final trimmedSubject = subject.trim();
    final trimmedDescription = description.trim();
    final trimmedLocation = location?.trim();
    if (trimmedSubject.length < 4 || trimmedSubject.length > 120) {
      errorMessage.value = 'Subject must be between 4 and 120 characters.';
      return null;
    }
    if (trimmedDescription.length < 10 || trimmedDescription.length > 2000) {
      errorMessage.value =
          'Description must be between 10 and 2000 characters.';
      return null;
    }
    if ((trimmedLocation ?? '').length > 120) {
      errorMessage.value = 'Location must be 120 characters or fewer.';
      return null;
    }
    final accountKey = _accountKey;
    if (accountKey == null) {
      errorMessage.value = 'Sign in again to submit a complaint.';
      return null;
    }

    final signature =
        '$categoryCode|$trimmedSubject|$trimmedDescription|'
        '${trimmedLocation ?? ''}';
    if (_createIdempotencyKey == null || _createSignature != signature) {
      _createIdempotencyKey = IdempotencyKey.generate();
      _createSignature = signature;
    }

    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final complaint = await useCases.createComplaint(
        accountKey: accountKey,
        categoryCode: categoryCode,
        subject: trimmedSubject,
        description: trimmedDescription,
        location: trimmedLocation,
        idempotencyKey: _createIdempotencyKey!,
      );
      _createIdempotencyKey = null;
      _createSignature = null;
      final previousSummary = summary.value;
      final previousOpen =
          previousSummary?.openCount ??
          complaints.where((item) => item.isOpen).length;
      final previousClosed =
          previousSummary?.closedCount ??
          complaints.where((item) => item.isClosed).length;
      final replacingExisting = complaints.any(
        (item) => item.id == complaint.id,
      );
      complaints.removeWhere((item) => item.id == complaint.id);
      complaints.insert(0, complaint);
      if (!replacingExisting) {
        total.value = total.value + 1;
        summary.value = ComplaintSummary(
          openCount: previousOpen + (complaint.isOpen ? 1 : 0),
          closedCount: previousClosed + (complaint.isClosed ? 1 : 0),
        );
      } else {
        summary.value = ComplaintSummary(
          openCount: previousOpen,
          closedCount: previousClosed,
        );
      }
      selectedComplaint.value = complaint;
      lastUpdatedAt.value = DateTime.now();
      _hasUsableData = true;
      return complaint;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to file the complaint.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<Complaint?> withdraw(Complaint complaint) async {
    if (!complaint.canWithdraw ||
        complaint.status != ComplaintStatus.submitted) {
      errorMessage.value = 'This complaint can no longer be withdrawn.';
      return null;
    }
    final accountKey = _accountKey;
    if (accountKey == null) {
      errorMessage.value = 'Sign in again to withdraw this complaint.';
      return null;
    }

    final key = _withdrawKeys.putIfAbsent(
      complaint.id,
      IdempotencyKey.generate,
    );
    isWithdrawing.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.withdrawComplaint(
        accountKey: accountKey,
        id: complaint.id,
        idempotencyKey: key,
      );
      _withdrawKeys.remove(complaint.id);
      final wasOpen = complaint.isOpen;
      final previousSummary = summary.value;
      final previousOpen =
          previousSummary?.openCount ??
          complaints.where((item) => item.isOpen).length;
      final previousClosed =
          previousSummary?.closedCount ??
          complaints.where((item) => item.isClosed).length;
      _apply(updated);
      if (wasOpen && updated.isClosed) {
        summary.value = ComplaintSummary(
          openCount: previousOpen > 0 ? previousOpen - 1 : 0,
          closedCount: previousClosed + 1,
        );
      }
      lastUpdatedAt.value = DateTime.now();
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to withdraw the complaint.';
      return null;
    } finally {
      isWithdrawing.value = false;
    }
  }

  Future<Complaint?> addComment(Complaint complaint, String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      errorMessage.value = 'Write a message before sending.';
      return null;
    }
    if (trimmed.length > 1000) {
      errorMessage.value = 'Messages must be 1000 characters or fewer.';
      return null;
    }
    if (!complaint.canComment) {
      errorMessage.value = 'This complaint is closed.';
      return null;
    }
    final accountKey = _accountKey;
    if (accountKey == null) {
      errorMessage.value = 'Sign in again to reply.';
      return null;
    }

    final signature = '${complaint.id}|$trimmed';
    final key = _commentKeys.putIfAbsent(signature, IdempotencyKey.generate);
    isSendingComment.value = true;
    errorMessage.value = null;
    try {
      final result = await useCases.addComment(
        accountKey: accountKey,
        id: complaint.id,
        message: trimmed,
        idempotencyKey: key,
      );
      _commentKeys.remove(signature);

      final current = _currentComplaint(complaint.id) ?? complaint;
      final alreadyPresent = current.comments.any(
        (item) => item.id == result.comment.id && item.id != 0,
      );
      final updated = current.copyWith(
        updatedAt: result.complaintUpdatedAt,
        comments: alreadyPresent
            ? current.comments
            : <ComplaintComment>[...current.comments, result.comment],
      );
      _apply(updated);
      lastUpdatedAt.value = DateTime.now();
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to send the message.';
      return null;
    } finally {
      isSendingComment.value = false;
    }
  }

  Future<void> _hydrateFromCache(String accountKey) async {
    try {
      final cachedComplaints = await useCases.getCachedComplaints(accountKey);
      if (cachedComplaints != null) {
        complaints.assignAll(cachedComplaints.items);
        page.value = cachedComplaints.page;
        limit.value = cachedComplaints.limit;
        total.value = cachedComplaints.total;
        summary.value = cachedComplaints.summary;
        _hasUsableData = true;
      }
      if (categories.isEmpty) {
        final cachedCategories = await useCases.getCachedCategories();
        if (cachedCategories != null && cachedCategories.isNotEmpty) {
          categories.assignAll(cachedCategories);
        }
      }
      if (_hasUsableData) {
        isShowingCachedData.value = true;
        _refreshSelection();
      }
    } catch (_) {}
  }

  void _handleLoadFailure(AppException? error) {
    if (_hasUsableData) {
      isShowingCachedData.value = true;
    } else {
      errorMessage.value = error?.message ?? 'Unable to load your complaints.';
    }
    if (error is ApiException && error.isRetryable) {
      _registry?.markStale(screen);
    }
  }

  Complaint _mergeListSnapshot(Complaint detail, Complaint? fallback) {
    var list = fallback;
    for (final item in complaints) {
      if (item.id == detail.id) {
        list = item;
        break;
      }
    }
    if (list == null) return detail;
    return detail.copyWith(
      assignedTo: detail.assignedTo ?? list.assignedTo,
      resolution: detail.resolution ?? list.resolution,
      createdAt: detail.createdAt.trim().isEmpty
          ? list.createdAt
          : detail.createdAt,
      updatedAt: detail.updatedAt.trim().isEmpty
          ? list.updatedAt
          : detail.updatedAt,
      location: detail.location.trim().isEmpty
          ? list.location
          : detail.location,
      categoryLabel: detail.categoryLabel.trim().isEmpty
          ? list.categoryLabel
          : detail.categoryLabel,
      comments: detail.comments.isEmpty ? list.comments : detail.comments,
      statusHistory: detail.statusHistory.isEmpty
          ? list.statusHistory
          : detail.statusHistory,
    );
  }

  Complaint? _currentComplaint(int id) {
    final selected = selectedComplaint.value;
    if (selected != null && selected.id == id) return selected;
    for (final item in complaints) {
      if (item.id == id) return item;
    }
    return null;
  }

  void _apply(Complaint updated) {
    _replace(updated);
    if (_activeDetailId == null || _activeDetailId == updated.id) {
      _activeDetailId = updated.id;
      selectedComplaint.value = updated;
    } else if (selectedComplaint.value?.id == updated.id) {
      selectedComplaint.value = updated;
    }
  }

  void _replace(Complaint updated) {
    final index = complaints.indexWhere((item) => item.id == updated.id);
    if (index != -1) {
      complaints[index] = updated;
    } else if (_hasUsableData) {
      complaints.insert(0, updated);
    }
  }

  void _refreshSelection() {
    final selected = selectedComplaint.value;
    if (selected == null) return;
    final index = complaints.indexWhere((item) => item.id == selected.id);
    if (index != -1) selectedComplaint.value = complaints[index];
  }

  void _resetForAccount() {
    complaints.clear();
    categories.clear();
    summary.value = null;
    selectedComplaint.value = null;
    _activeDetailId = null;
    page.value = 1;
    limit.value = pageSize;
    total.value = 0;
    _hasUsableData = false;
    isShowingCachedData.value = false;
    errorMessage.value = null;
    categoriesError.value = null;
    detailError.value = null;
    lastUpdatedAt.value = null;
    _createIdempotencyKey = null;
    _createSignature = null;
    _withdrawKeys.clear();
    _commentKeys.clear();
    _requestSeq++;
    _detailSeq++;
    _loadInFlight = null;
    _categoriesInFlight = null;
    _detailInFlight = null;
  }
}
