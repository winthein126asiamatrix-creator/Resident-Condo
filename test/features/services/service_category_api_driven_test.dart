import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/presentation/widgets/service_widgets.dart';

void main() {
  group('CondoService API category preservation', () {
    test('known API category id/code/label preserved', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'Deep clean',
        'category': <String, dynamic>{
          'id': 7,
          'code': 'cleaning',
          'label': 'Cleaning',
        },
      });
      expect(service.categoryId, 7);
      expect(service.categoryCode, 'cleaning');
      expect(service.categoryLabel, 'Cleaning');
      expect(service.categoryDisplay, 'Cleaning');
      expect(service.categoryKey, 'cleaning');
    });

    test('unknown category code retains API id/code/label + default data', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': <String, dynamic>{
          'id': 999,
          'code': 'brand_new_category',
          'label': 'Brand New Category',
        },
      });
      expect(service.categoryId, 999);
      expect(service.categoryCode, 'brand_new_category');
      expect(service.categoryLabel, 'Brand New Category');
      expect(service.categoryDisplay, 'Brand New Category');
      // Unknown -> default icon; data not dropped.
      expect(serviceIcon(service.categoryKey), Icons.handyman_outlined);
    });

    test('category name used when label absent', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': <String, dynamic>{
          'id': 3,
          'code': 'waste',
          'name': 'Waste',
        },
      });
      expect(service.categoryLabel, 'Waste');
      expect(service.categoryCode, 'waste');
    });

    test('bare string category preserved as label; no synonym mapping', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': 'Some Brand New Thing',
      });
      expect(service.categoryLabel, 'Some Brand New Thing');
      expect(service.categoryDisplay, 'Some Brand New Thing');
    });

    test('missing/null category is empty-safe', () {
      final a = CondoService.fromJson(<String, dynamic>{'id': 1, 'name': 'X'});
      expect(a.categoryId, isNull);
      expect(a.categoryCode, isNull);
      expect(a.categoryLabel, isNull);
      expect(a.categoryDisplay, '');
      expect(a.categoryKey, isNull);
      expect(serviceIcon(a.categoryKey), Icons.handyman_outlined);

      final b = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': null,
      });
      expect(b.categoryCode, isNull);
      expect(serviceIcon(b.categoryKey), Icons.handyman_outlined);
    });

    test('empty category map is empty-safe', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': <String, dynamic>{},
      });
      expect(service.categoryId, isNull);
      expect(service.categoryCode, isNull);
      expect(service.categoryLabel, isNull);
      expect(service.categoryDisplay, '');
      expect(serviceIcon(service.categoryKey), Icons.handyman_outlined);
    });

    test('serialization round-trip preserves id/code/label; no synthesis', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'category': <String, dynamic>{
          'id': 5,
          'code': 'cleaning',
          'label': 'Cleaning',
        },
      });
      final json = service.toJson();
      final category = json['category'] as Map<String, dynamic>;
      expect(category['id'], 5);
      expect(category['code'], 'cleaning');
      expect(category['label'], 'Cleaning');
      expect(category['name'], 'Cleaning');

      final restored = CondoService.fromJson(json);
      expect(restored.categoryId, 5);
      expect(restored.categoryCode, 'cleaning');
      expect(restored.categoryLabel, 'Cleaning');
    });

    test(
      'serialization does not synthesize a label when none was provided',
      () {
        const service = CondoService(id: 1, name: 'X', categoryCode: 'weird');
        final category = service.toJson()['category'] as Map<String, dynamic>;
        expect(category['code'], 'weird');
        expect(category['label'], isNull);
        expect(category['name'], isNull);
      },
    );

    test('isActive preserved', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'X',
        'is_active': false,
        'category': <String, dynamic>{'code': 'cleaning', 'label': 'Cleaning'},
      });
      expect(service.isActive, isFalse);
      expect(service.toJson()['is_active'], isFalse);
    });

    test('cached service data round-trips without a local enum', () {
      final service = CondoService.fromJson(<String, dynamic>{
        'id': 9,
        'name': 'Cached',
        'category': <String, dynamic>{
          'id': 2,
          'code': 'laundry',
          'label': 'Laundry',
        },
        'icon': 'local_laundry_service_outlined',
      });
      // Rebuild from the cached payload shape written by `toJson`.
      final restored = CondoService.fromJson(service.toJson());
      expect(restored.categoryId, 2);
      expect(restored.categoryCode, 'laundry');
      expect(restored.categoryLabel, 'Laundry');
      expect(restored.icon, 'local_laundry_service_outlined');
      expect(
        serviceIcon(restored.categoryKey),
        Icons.local_laundry_service_outlined,
      );
    });
  });

  group('ServiceRequest categoryInfo null/empty safety', () {
    test('missing category -> null categoryInfo, safe display', () {
      final request = ServiceRequest.fromJson(<String, dynamic>{
        'id': 'r1',
        'service_id': 1,
        'service_name': 'X',
      });
      expect(request.categoryInfo, isNull);
      expect(request.categoryDisplay, '');
      expect(request.categoryKey, isNull);
      expect(serviceIcon(request.categoryKey), Icons.handyman_outlined);
    });

    test('empty category map -> empty ServiceRequestCategory', () {
      final request = ServiceRequest.fromJson(<String, dynamic>{
        'id': 'r1',
        'service_id': 1,
        'service_name': 'X',
        'category': <String, dynamic>{},
      });
      expect(request.categoryInfo, isNotNull);
      expect(request.categoryInfo!.isEmpty, isTrue);
      expect(request.categoryDisplay, '');
      expect(serviceIcon(request.categoryKey), Icons.handyman_outlined);
    });

    test('category id/code/label preserved + serialized', () {
      final request = ServiceRequest.fromJson(<String, dynamic>{
        'id': 'r1',
        'service_id': 1,
        'service_name': 'X',
        'category': <String, dynamic>{
          'id': 4,
          'code': 'moving',
          'label': 'Moving help',
        },
      });
      expect(request.categoryInfo!.id, 4);
      expect(request.categoryInfo!.code, 'moving');
      expect(request.categoryInfo!.label, 'Moving help');
      expect(request.categoryDisplay, 'Moving help');

      final json = request.toJson();
      final category = json['category'] as Map<String, dynamic>;
      expect(category['id'], 4);
      expect(category['code'], 'moving');
      expect(category['label'], 'Moving help');

      final restored = ServiceRequest.fromJson(json);
      expect(restored.categoryInfo!.id, 4);
      expect(restored.categoryInfo!.code, 'moving');
      expect(restored.categoryInfo!.label, 'Moving help');
    });

    test('unknown category retains API values; default icon', () {
      final request = ServiceRequest.fromJson(<String, dynamic>{
        'id': 'r1',
        'service_id': 1,
        'service_name': 'X',
        'category': <String, dynamic>{
          'id': 88,
          'code': 'new_thing',
          'label': 'New Thing',
        },
      });
      expect(request.categoryInfo!.id, 88);
      expect(request.categoryInfo!.code, 'new_thing');
      expect(request.categoryInfo!.label, 'New Thing');
      expect(serviceIcon(request.categoryKey), Icons.handyman_outlined);
    });

    test('no synthesized label in serialization when categoryInfo null', () {
      const request = ServiceRequest(
        id: 'r1',
        serviceId: 1,
        serviceName: 'X',
        scheduledDate: '',
        scheduledSlot: '',
        status: ServiceRequestStatus.requested,
        price: 0,
        requestedOn: '',
        provider: null,
      );
      expect(request.toJson()['category'], isNull);
    });
  });

  group('serviceIcon mapping (presentation-only)', () {
    test('known API category codes', () {
      expect(serviceIcon('cleaning'), Icons.cleaning_services_outlined);
      expect(serviceIcon('laundry'), Icons.local_laundry_service_outlined);
      expect(serviceIcon('pest_control'), Icons.pest_control_outlined);
      expect(serviceIcon('pestcontrol'), Icons.pest_control_outlined);
      expect(serviceIcon('waste'), Icons.delete_outline_rounded);
      expect(serviceIcon('aircon'), Icons.ac_unit_rounded);
      expect(serviceIcon('catering'), Icons.restaurant_outlined);
      expect(serviceIcon('moving'), Icons.local_shipping_outlined);
    });

    test('normalization trim/lower + underscores/spaces', () {
      expect(serviceIcon(' Cleaning '), Icons.cleaning_services_outlined);
      expect(serviceIcon('PEST_CONTROL'), Icons.pest_control_outlined);
    });

    test('unknown/null/empty -> default handyman', () {
      expect(serviceIcon('brand_new_category'), Icons.handyman_outlined);
      expect(serviceIcon('xyz'), Icons.handyman_outlined);
      expect(serviceIcon(''), Icons.handyman_outlined);
      expect(serviceIcon(null), Icons.handyman_outlined);
      expect(serviceIcon('other'), Icons.handyman_outlined);
    });
  });

  group('ServiceRequestCategory', () {
    test(
      'fromJson reads id/code/label; null/empty safe; false-code -> null',
      () {
        expect(
          ServiceRequestCategory.fromJson(null),
          ServiceRequestCategory.empty,
        );
        expect(
          ServiceRequestCategory.fromJson('nope'),
          ServiceRequestCategory.empty,
        );
        final c = ServiceRequestCategory.fromJson(<String, dynamic>{
          'id': '4',
          'code': 'false',
          'name': 'Fallback name',
        });
        expect(c.id, 4);
        expect(c.code, isNull); // 'false' not a real code
        expect(c.label, 'Fallback name');
      },
    );

    test('empty sentinel', () {
      expect(ServiceRequestCategory.empty.isEmpty, isTrue);
      expect(ServiceRequestCategory.empty.id, 0);
      expect(ServiceRequestCategory.empty.label, '');
    });
  });
}
