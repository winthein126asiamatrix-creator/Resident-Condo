import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/core/cache/api_cache_store.dart';
import 'package:test/core/cache/app_cache_database.dart';
import 'package:test/core/errors/app_exception.dart';
import 'package:test/features/auth/data/models/auth_user.dart';
import 'package:test/features/complaints/domain/entities/complaint.dart';
import 'package:test/features/complaints/domain/repositories/complaint_repository.dart';
import 'package:test/features/complaints/domain/usecases/complaint_usecases.dart';
import 'package:test/features/complaints/presentation/controllers/complaint_controller.dart';
import 'package:test/features/complaints/presentation/pages/create_complaint_page.dart';
import 'package:test/features/session/presentation/controllers/session_controller.dart';

/// R6-shaped response with deliberately non-default ordering and labels so
/// tests can prove backend labels and `sort_order` are preserved verbatim.
Map<String, dynamic> complaintCategoriesJson() => <String, dynamic>{
  'items': <Object?>[
    <String, dynamic>{
      'id': 7,
      'code': 'utilities',
      'label': 'Backend Utilities Label',
      'sort_order': 1,
    },
    <String, dynamic>{
      'id': 2,
      'code': 'cleanliness',
      'label': 'Backend Cleanliness Label',
      'sort_order': 2,
    },
  ],
};

/// Opens a temporary Drift-backed [ApiCacheStore] for cache tests.
Future<ApiCacheStore> openTempComplaintCache() async {
  final dir = await Directory.systemTemp.createTemp(
    'resident_condo_complaints_',
  );
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory') return dir.path;
    return null;
  });
  addTearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  final db = AppCacheDatabase();
  addTearDown(db.close);
  return ApiCacheStore(db);
}

/// Registers a signed-in resident so controllers have an account key.
SessionController registerTestSession() {
  final session = SessionController()
    ..setSession(
      const AuthUser(
        id: 6,
        name: 'Test Resident',
        phone: '0800000000',
        role: 'resident',
        unit: AuthUnit(
          id: 1,
          label: 'Tower A · 1205',
          tower: 'Tower A',
          number: '1205',
        ),
      ),
    );
  Get.put<SessionController>(session);
  return session;
}

/// Fake repository for controller and widget tests.
class FakeComplaintRepository implements ComplaintRepository {
  FakeComplaintRepository({
    this.categories = const <ComplaintCategoryOption>[],
    this.categoriesError,
    this.categoriesGate,
    ComplaintPageResult? pageResult,
    this.complaintsError,
    Map<int, Complaint>? details,
    this.detailError,
  }) : pageResult = pageResult ?? ComplaintPageResult.empty,
       details = details ?? <int, Complaint>{};

  List<ComplaintCategoryOption> categories;
  Object? categoriesError;
  Completer<void>? categoriesGate;
  ComplaintPageResult pageResult;
  Object? complaintsError;
  Map<int, Complaint> details;
  Object? detailError;

  int getCategoriesCalls = 0;
  final List<bool> forceRefreshFlags = <bool>[];
  final List<Complaint> filed = <Complaint>[];
  final List<int> requestedPages = <int>[];
  final List<int> requestedDetailIds = <int>[];
  final List<String> createIdempotencyKeys = <String>[];
  final List<String> commentMessages = <String>[];
  final List<String> withdrawKeys = <String>[];
  int _nextComplaintId = 100;
  int _nextCommentId = 1;

  @override
  Future<List<ComplaintCategoryOption>> getCategories({
    bool forceRefresh = false,
  }) async {
    getCategoriesCalls++;
    forceRefreshFlags.add(forceRefresh);
    await categoriesGate?.future;
    if (categoriesError != null) throw categoriesError!;
    return categories;
  }

  @override
  Future<List<ComplaintCategoryOption>?> getCachedCategories() async =>
      categories;

  @override
  Future<ComplaintPageResult?> getCachedComplaints(String accountKey) async =>
      pageResult;

  @override
  Future<Complaint?> getCachedComplaint(String accountKey, int id) async =>
      details[id];

  @override
  Future<ComplaintPageResult> getComplaints({
    required String accountKey,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    if (complaintsError != null) throw complaintsError!;
    return pageResult;
  }

  @override
  Future<Complaint> getComplaint(
    String accountKey,
    int id, {
    bool forceRefresh = false,
  }) async {
    requestedDetailIds.add(id);
    if (detailError != null) throw detailError!;
    final detail = details[id];
    if (detail != null) return detail;
    throw const AppException('Complaint not found');
  }

  @override
  Future<Complaint> createComplaint({
    required String accountKey,
    required String subject,
    required String description,
    required String categoryCode,
    String? location,
    required String idempotencyKey,
  }) async {
    createIdempotencyKeys.add(idempotencyKey);
    final id = _nextComplaintId++;
    var label = '';
    for (final option in categories) {
      if (option.code == categoryCode) {
        label = option.label;
        break;
      }
    }
    final complaint = Complaint(
      id: id,
      reference: 'CMP-$id',
      categoryCode: categoryCode,
      categoryLabel: label,
      subject: subject,
      description: description,
      location: location ?? '',
      status: ComplaintStatus.submitted,
      createdAt: '2026-12-31T10:00:00Z',
      updatedAt: '2026-12-31T10:00:00Z',
      canWithdraw: true,
    );
    filed.add(complaint);
    details[id] = complaint;
    return complaint;
  }

  @override
  Future<Complaint> withdrawComplaint({
    required String accountKey,
    required int id,
    required String idempotencyKey,
  }) async {
    withdrawKeys.add(idempotencyKey);
    final current = details[id];
    if (current == null) {
      throw const AppException('Complaint not found');
    }
    final updated = current.copyWith(
      status: ComplaintStatus.withdrawn,
      canWithdraw: false,
      updatedAt: '2026-12-31T11:00:00Z',
    );
    details[id] = updated;
    return updated;
  }

  @override
  Future<ComplaintCommentResult> addComment({
    required String accountKey,
    required int id,
    required String message,
    required String idempotencyKey,
  }) async {
    commentMessages.add(message);
    final comment = ComplaintComment(
      id: _nextCommentId++,
      complaintId: id,
      authorId: 6,
      authorName: 'Test Resident',
      authorRole: 'resident',
      message: message,
      createdAt: '2026-12-31T12:00:00Z',
    );
    final updatedAt = '2026-12-31T12:00:00Z';
    final current = details[id];
    if (current != null) {
      details[id] = current.copyWith(
        updatedAt: updatedAt,
        comments: <ComplaintComment>[...current.comments, comment],
      );
    }
    return ComplaintCommentResult(
      comment: comment,
      complaintUpdatedAt: updatedAt,
    );
  }
}

Future<ComplaintController> pumpCreateComplaintPage(
  WidgetTester tester, {
  required FakeComplaintRepository repository,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') return null;
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );

  registerTestSession();
  final controller = ComplaintController(ComplaintUseCases(repository));
  Get.put<ComplaintController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        home: const CreateComplaintPage(),
        getPages: [
          GetPage(
            name: AppRoutes.complaintDetail,
            page: () => const Scaffold(body: Text('detail-marker')),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}
