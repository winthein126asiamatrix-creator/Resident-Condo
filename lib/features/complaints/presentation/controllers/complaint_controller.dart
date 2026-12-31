import 'package:get/get.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/complaint.dart';
import '../../domain/usecases/complaint_usecases.dart';

class ComplaintController extends GetxController {
  ComplaintController(this.useCases);

  final ComplaintUseCases useCases;
  final complaints = <Complaint>[].obs;
  final categories = <ComplaintCategoryOption>[].obs;
  final selectedComplaint = Rxn<Complaint>();
  final isLoading = false.obs;
  final isLoadingCategories = false.obs;
  final isSubmitting = false.obs;
  final errorMessage = RxnString();
  final categoriesError = RxnString();

  Future<void>? _categoriesInFlight;

  @override
  void onInit() {
    super.onInit();
    loadComplaints();
    loadCategories();
  }

  int get openCount => complaints.where((complaint) => complaint.isOpen).length;

  List<Complaint> get openComplaints =>
      complaints.where((complaint) => complaint.isOpen).toList();

  List<Complaint> get closedComplaints =>
      complaints.where((complaint) => !complaint.isOpen).toList();

  /// Resolves a complaint's display label from the backend catalog, falling
  /// back only to an API-provided `category_label`. Never invents a name.
  String categoryLabelFor(String code, [String? apiLabel]) {
    for (final option in categories) {
      if (option.code == code) return option.label;
    }
    return apiLabel ?? '';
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
      categories.assignAll(loaded);
    } on AppException catch (error) {
      categoriesError.value = error.message;
    } catch (_) {
      categoriesError.value = 'Unable to load complaint categories.';
    } finally {
      isLoadingCategories.value = false;
    }
  }

  Future<void> loadComplaints() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      complaints.assignAll(await useCases.getComplaints());
      final selected = selectedComplaint.value;
      if (selected != null) {
        selectedComplaint.value = _find(selected.id) ?? selected;
      }
    } on AppException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = 'Unable to load your complaints.';
    } finally {
      isLoading.value = false;
    }
  }

  void selectComplaint(Complaint complaint) {
    selectedComplaint.value = complaint;
    errorMessage.value = null;
  }

  Future<Complaint?> fileComplaint({
    required String categoryCode,
    required String subject,
    required String description,
    required String location,
    required ComplaintPriority priority,
    required bool isAnonymous,
  }) async {
    final validCategory = categories.any((option) => option.code == categoryCode);
    if (!validCategory) {
      errorMessage.value = 'Select a valid category before submitting.';
      return null;
    }
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final complaint = await useCases.fileComplaint(
        Complaint(
          id: 'local-complaint',
          reference: 'CMP-2026-000',
          categoryCode: categoryCode,
          categoryLabel: categoryLabelFor(categoryCode),
          subject: subject,
          description: description,
          location: location,
          priority: priority,
          status: ComplaintStatus.submitted,
          createdOn: 'Sep 25, 2026',
          updatedOn: 'Sep 25, 2026',
          comments: const [],
          isAnonymous: isAnonymous,
        ),
      );
      complaints.insert(0, complaint);
      selectedComplaint.value = complaint;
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
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.withdrawComplaint(complaint);
      _apply(updated);
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to withdraw the complaint.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<Complaint?> addComment(Complaint complaint, String message) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    try {
      final updated = await useCases.addComment(
        complaint,
        ComplaintComment(
          author: 'Alex Johnson',
          authorRole: 'Resident',
          message: message,
          postedOn: 'Sep 25, 2026',
        ),
      );
      _apply(updated);
      return updated;
    } on AppException catch (error) {
      errorMessage.value = error.message;
      return null;
    } catch (_) {
      errorMessage.value = 'Unable to send the message.';
      return null;
    } finally {
      isSubmitting.value = false;
    }
  }

  void _apply(Complaint updated) {
    final index = complaints.indexWhere((item) => item.id == updated.id);
    if (index != -1) {
      complaints[index] = updated;
    }
    selectedComplaint.value = updated;
  }

  Complaint? _find(String id) {
    for (final complaint in complaints) {
      if (complaint.id == id) {
        return complaint;
      }
    }
    return null;
  }
}
