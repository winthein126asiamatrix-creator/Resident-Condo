import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Complaints feature has no obsolete enum or hardcoded category labels',
    () {
      final featureDir = Directory('lib/features/complaints');
      final sources = featureDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.readAsStringSync())
          .join('\n');

      expect(sources, isNot(contains('enum ComplaintCategory')));
      expect(sources, isNot(contains('ComplaintCategoryLabel')));
      expect(sources, isNot(contains('ComplaintCategoryGrid')));
      expect(sources, isNot(contains('rulesCategoryNoise')));
      expect(sources, isNot(contains('rulesCategoryParking')));
      expect(sources, isNot(contains('rulesCategoryPets')));
      expect(sources, isNot(contains("ComplaintCategory.noise")));
      expect(sources, isNot(contains("ComplaintCategory.cleanliness")));
      expect(sources, isNot(contains('Accept-Language')));
    },
  );
}
