import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/errors/app_exception.dart';
import 'package:test/features/complaints/domain/entities/complaint.dart';

import 'support/complaint_test_support.dart';

const List<ComplaintCategoryOption> _options = [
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
  testWidgets('shows API labels verbatim and submits selected code',
      (tester) async {
    final repository = FakeComplaintRepository(categories: _options);
    await pumpCreateComplaintPage(tester, repository: repository);

    expect(find.text('Select category'), findsOneWidget);

    await tester.tap(find.byKey(const Key('complaint-category-field')));
    await tester.pumpAndSettle();

    expect(find.text('Backend Utilities Label'), findsWidgets);
    expect(find.text('Backend Cleanliness Label'), findsWidgets);

    await tester.tap(find.text('Backend Cleanliness Label').last);
    await tester.pumpAndSettle();
    expect(find.text('Backend Cleanliness Label'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('complaint-subject-field')),
      'Corridor light flickering',
    );
    await tester.enterText(
      find.byKey(const Key('complaint-description-field')),
      'The corridor light outside unit 1205 flickers every evening.',
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('submit-complaint')),
      300,
    );
    await tester.tap(find.byKey(const Key('submit-complaint')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();

    expect(repository.filed, hasLength(1));
    expect(repository.filed.single.categoryCode, 'cleanliness');
    expect(repository.filed.single.categoryLabel, 'Backend Cleanliness Label');
  });

  testWidgets('empty catalog blocks submission and shows an empty state',
      (tester) async {
    final repository = FakeComplaintRepository();
    await pumpCreateComplaintPage(tester, repository: repository);

    await tester.scrollUntilVisible(
      find.byKey(const Key('submit-complaint')),
      300,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('submit-complaint')),
    );
    expect(button.onPressed, isNull);
    expect(find.text('No categories available'), findsOneWidget);

    await tester.tap(find.byKey(const Key('complaint-category-field')));
    await tester.pumpAndSettle();
    expect(find.text('No categories available'), findsWidgets);
  });

  testWidgets('category error offers retry with force refresh', (tester) async {
    final repository = FakeComplaintRepository(
      categoriesError: const AppException('Categories unavailable'),
    );
    await pumpCreateComplaintPage(tester, repository: repository);

    await tester.tap(find.byKey(const Key('complaint-category-field')));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load categories'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    repository
      ..categoriesError = null
      ..categories = _options;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Backend Utilities Label'), findsWidgets);
    expect(repository.forceRefreshFlags, [false, true]);
  });
}
