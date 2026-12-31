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
import 'package:test/features/complaints/domain/entities/complaint.dart';
import 'package:test/features/complaints/domain/repositories/complaint_repository.dart';
import 'package:test/features/complaints/domain/usecases/complaint_usecases.dart';
import 'package:test/features/complaints/presentation/controllers/complaint_controller.dart';
import 'package:test/features/complaints/presentation/pages/create_complaint_page.dart';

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
  final dir = await Directory.systemTemp.createTemp('resident_condo_complaints_');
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

/// Fake repository for controller and widget tests.
class FakeComplaintRepository implements ComplaintRepository {
  FakeComplaintRepository({
    this.categories = const <ComplaintCategoryOption>[],
    this.categoriesError,
    this.categoriesGate,
  });

  List<ComplaintCategoryOption> categories;
  Object? categoriesError;
  Completer<void>? categoriesGate;

  int getCategoriesCalls = 0;
  List<bool> forceRefreshFlags = <bool>[];
  final List<Complaint> filed = <Complaint>[];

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
  Future<List<Complaint>> getComplaints() async => const <Complaint>[];

  @override
  Future<Complaint?> getComplaint(String id) async => null;

  @override
  Future<Complaint> fileComplaint(Complaint complaint) async {
    filed.add(complaint);
    return complaint;
  }

  @override
  Future<Complaint> withdrawComplaint(Complaint complaint) async => complaint;

  @override
  Future<Complaint> addComment(
    Complaint complaint,
    ComplaintComment comment,
  ) async =>
      complaint;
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
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

  final controller = ComplaintController(ComplaintUseCases(repository));
  Get.put<ComplaintController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        home: CreateComplaintPage(),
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
