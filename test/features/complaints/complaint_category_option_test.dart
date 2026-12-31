import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/complaints/domain/entities/complaint.dart';

void main() {
  test('parses R6 item fields with id, code, label and sort_order', () {
    final option = ComplaintCategoryOption.fromJson(<String, dynamic>{
      'id': 7,
      'code': 'utilities',
      'label': 'Backend Utilities Label',
      'sort_order': 3,
    });

    expect(option.id, 7);
    expect(option.code, 'utilities');
    expect(option.label, 'Backend Utilities Label');
    expect(option.sortOrder, 3);
    expect(option.isActive, isTrue);
  });

  test('isActive defaults to true when is_active is absent', () {
    final option = ComplaintCategoryOption.fromJson(<String, dynamic>{
      'code': 'other',
      'label': 'Other',
    });
    expect(option.isActive, isTrue);
  });

  test('recognizes is_active false defensively', () {
    final option = ComplaintCategoryOption.fromJson(<String, dynamic>{
      'id': 9,
      'code': 'legacy',
      'label': 'Legacy',
      'is_active': false,
    });
    expect(option.isActive, isFalse);
  });

  test('toJson preserves catalog fields without inventing labels', () {
    const option = ComplaintCategoryOption(
      id: 2,
      code: 'cleanliness',
      label: 'Backend Cleanliness Label',
      sortOrder: 5,
    );

    expect(option.toJson(), <String, dynamic>{
      'id': 2,
      'code': 'cleanliness',
      'label': 'Backend Cleanliness Label',
      'sort_order': 5,
    });
  });
}
