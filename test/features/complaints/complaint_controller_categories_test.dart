import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/errors/app_exception.dart';
import 'package:test/features/complaints/domain/entities/complaint.dart';
import 'package:test/features/complaints/domain/usecases/complaint_usecases.dart';
import 'package:test/features/complaints/presentation/controllers/complaint_controller.dart';

import 'support/complaint_test_support.dart';

List<ComplaintCategoryOption> get _options => const [
      ComplaintCategoryOption(
        id: 7,
        code: 'utilities',
        label: 'Backend Utilities Label',
        sortOrder: 1,
      ),
      ComplaintCategoryOption(
        id: 2,
        code: 'cleanliness',
        label: 'Backend Cleanliness Label',
        sortOrder: 2,
      ),
    ];

void main() {
  setUp(() => Get.reset);
  tearDown(Get.reset);

  test('onInit loads categories once through the use case', () async {
    final repository = FakeComplaintRepository(categories: _options);
    final controller = ComplaintController(ComplaintUseCases(repository))
      ..onInit();
    await controller.loadCategories();

    expect(repository.getCategoriesCalls, 1);
    expect(controller.categories.map((c) => c.code).toList(),
        ['utilities', 'cleanliness']);
    expect(controller.isLoadingCategories.value, isFalse);
    expect(controller.categoriesError.value, isNull);
  });

  test('in-flight guard prevents duplicate category requests', () async {
    final gate = Completer<void>();
    final repository = FakeComplaintRepository(
      categories: _options,
      categoriesGate: gate,
    );
    final controller = ComplaintController(ComplaintUseCases(repository));

    final first = controller.loadCategories();
    final second = controller.loadCategories();
    expect(controller.isLoadingCategories.value, isTrue);

    gate.complete();
    await Future.wait([first, second]);

    expect(repository.getCategoriesCalls, 1);
    expect(controller.isLoadingCategories.value, isFalse);
  });

  test('category errors use a dedicated state and do not clobber list errors',
      () async {
    final repository = FakeComplaintRepository(
      categoriesError: const AppException('Categories unavailable'),
    );
    final controller = ComplaintController(ComplaintUseCases(repository));

    await controller.loadCategories();

    expect(controller.categoriesError.value, 'Categories unavailable');
    expect(controller.errorMessage.value, isNull);
    expect(controller.isLoadingCategories.value, isFalse);
  });

  test('retry forces a refresh and clears the category error', () async {
    final repository = FakeComplaintRepository(
      categoriesError: const AppException('Categories unavailable'),
    );
    final controller = ComplaintController(ComplaintUseCases(repository));
    await controller.loadCategories();

    repository.categoriesError = null;
    repository.categories = _options;
    await controller.loadCategories(forceRefresh: true);

    expect(repository.forceRefreshFlags, [false, true]);
    expect(controller.categoriesError.value, isNull);
    expect(controller.categories, hasLength(2));
  });

  test('categoryLabelFor uses backend label and never invents one', () async {
    final repository = FakeComplaintRepository(categories: _options);
    final controller = ComplaintController(ComplaintUseCases(repository));
    await controller.loadCategories();

    expect(controller.categoryLabelFor('utilities'), 'Backend Utilities Label');
    expect(controller.categoryLabelFor('missing'), '');
    expect(
      controller.categoryLabelFor('missing', 'API-provided label'),
      'API-provided label',
    );
  });

  test('fileComplaint blocks empty catalog and invalid code', () async {
    final emptyRepo = FakeComplaintRepository();
    final emptyController = ComplaintController(ComplaintUseCases(emptyRepo));
    await emptyController.loadCategories();

    final blocked = await emptyController.fileComplaint(
      categoryCode: 'utilities',
      subject: 'Valid subject',
      description: 'A sufficiently detailed description.',
      location: 'Tower A',
      priority: ComplaintPriority.medium,
      isAnonymous: false,
    );

    expect(blocked, isNull);
    expect(emptyRepo.filed, isEmpty);
    expect(emptyController.errorMessage.value,
        'Select a valid category before submitting.');

    final repo = FakeComplaintRepository(categories: _options);
    final controller = ComplaintController(ComplaintUseCases(repo));
    await controller.loadCategories();

    final invalid = await controller.fileComplaint(
      categoryCode: 'Backend Utilities Label',
      subject: 'Valid subject',
      description: 'A sufficiently detailed description.',
      location: 'Tower A',
      priority: ComplaintPriority.medium,
      isAnonymous: false,
    );

    expect(invalid, isNull);
    expect(repo.filed, isEmpty);
  });

  test('fileComplaint passes the selected code and API label, not the id',
      () async {
    final repository = FakeComplaintRepository(categories: _options);
    final controller = ComplaintController(ComplaintUseCases(repository));
    await controller.loadCategories();

    final created = await controller.fileComplaint(
      categoryCode: 'cleanliness',
      subject: 'Valid subject',
      description: 'A sufficiently detailed description.',
      location: 'Tower A',
      priority: ComplaintPriority.medium,
      isAnonymous: false,
    );

    expect(created, isNotNull);
    expect(repository.filed.single.categoryCode, 'cleanliness');
    expect(repository.filed.single.categoryLabel, 'Backend Cleanliness Label');
  });
}
