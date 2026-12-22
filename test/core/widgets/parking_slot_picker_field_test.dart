import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/models/visitor_parking_slot.dart';
import 'package:test/core/widgets/app_primary_action.dart';
import 'package:test/core/widgets/parking_slot_picker_field.dart';

class _PickerHarness {
  final slots = <ParkingSlot>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final error = RxnString();
  final hasMore = false.obs;
  final selected = ValueNotifier<ParkingSlot?>(null);

  int retryCalls = 0;
  int loadMoreCalls = 0;
  int? confirmed;

  ParkingSlotPickerSource source() {
    return ParkingSlotPickerSource(
      slots: () => slots,
      isLoading: () => loading.value,
      isLoadingMore: () => loadingMore.value,
      error: () => error.value,
      hasMore: () => hasMore.value,
      onRetry: () async {
        retryCalls++;
      },
      onLoadMore: () async {
        loadMoreCalls++;
      },
    );
  }
}

ParkingSlot slot(int id) {
  return ParkingSlot(id: id, code: 'P-${id.toString().padLeft(3, '0')}');
}

Future<_PickerHarness> pumpField(
  WidgetTester tester, {
  ParkingSlot? selected,
  ScrollController? mainScroll,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final harness = _PickerHarness();
  harness.selected.value = selected;
  addTearDown(harness.selected.dispose);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        home: Scaffold(
          body: ListView(
            controller: mainScroll,
            children: [
              ValueListenableBuilder<ParkingSlot?>(
                valueListenable: harness.selected,
                builder: (context, selectedSlot, _) => ParkingSlotPickerField(
                  source: harness.source(),
                  selectedSlot: selectedSlot,
                  onConfirmed: (id) {
                    harness.confirmed = id;
                    harness.selected.value = harness.slots.firstWhere(
                      (slot) => slot.id == id,
                    );
                  },
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    ),
  );
  return harness;
}

Future<void> openSheet(
  WidgetTester tester, {
  bool settle = true,
}) async {
  await tester.tap(find.byKey(const Key('parking-slot-field')));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('shows a compact field and opens the slot sheet', (
    tester,
  ) async {
    final harness = await pumpField(tester);
    harness.slots.addAll([slot(9), slot(10)]);

    expect(find.text('Select Parking Slot'), findsOneWidget);
    expect(find.byKey(const Key('parking-slot-option-9')), findsNothing);

    await openSheet(tester);

    expect(find.byKey(const Key('parking-slot-option-9')), findsOneWidget);
    expect(find.byKey(const Key('parking-slot-option-10')), findsOneWidget);
  });

  testWidgets('search filters by slot code and shows no-match', (
    tester,
  ) async {
    final harness = await pumpField(tester);
    harness.slots.addAll([slot(9), slot(10)]);
    await openSheet(tester);

    await tester.enterText(
      find.byKey(const Key('parking-slot-search')),
      'P-010',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('parking-slot-option-10')), findsOneWidget);
    expect(find.byKey(const Key('parking-slot-option-9')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('parking-slot-search')),
      'zzz',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('parking-slot-sheet-no-match')), findsOneWidget);
  });

  testWidgets('confirm applies and cancel or close does not overwrite', (
    tester,
  ) async {
    final harness = await pumpField(tester, selected: slot(9));
    harness.slots.addAll([slot(9), slot(10)]);

    await openSheet(tester);
    await tester.tap(find.byKey(const Key('parking-slot-option-10')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parking-slot-confirm')));
    await tester.pumpAndSettle();

    expect(harness.confirmed, 10);
    expect(find.text('P-010'), findsOneWidget);

    await openSheet(tester);
    await tester.tap(find.byKey(const Key('parking-slot-option-9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parking-slot-cancel')));
    await tester.pumpAndSettle();

    expect(harness.confirmed, 10);
    expect(find.text('P-010'), findsOneWidget);

    await openSheet(tester);
    await tester.tap(find.byKey(const Key('parking-slot-option-9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parking-slot-sheet-close')));
    await tester.pumpAndSettle();

    expect(harness.confirmed, 10);
    expect(find.text('P-010'), findsOneWidget);
  });

  testWidgets('confirm is disabled without a valid selection', (tester) async {
    final harness = await pumpField(tester);
    harness.slots.addAll([slot(9)]);
    await openSheet(tester);

    final confirm = tester.widget<AppPrimaryAction>(
      find.byKey(const Key('parking-slot-confirm')),
    );

    expect(confirm.onPressed, isNull);
  });

  testWidgets('the slot list scrolls independently from the form', (
    tester,
  ) async {
    final mainScroll = ScrollController();
    addTearDown(mainScroll.dispose);
    final harness = await pumpField(tester, mainScroll: mainScroll);
    harness.slots.addAll([for (var id = 1; id <= 30; id++) slot(id)]);
    await openSheet(tester);

    await tester.drag(
      find.byKey(const Key('parking-slot-sheet-scroll')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    expect(mainScroll.offset, 0);
  });

  testWidgets('load more and retry use the source callbacks', (tester) async {
    final harness = await pumpField(tester);
    harness.slots.addAll([slot(9)]);
    harness.hasMore.value = true;
    await openSheet(tester);

    await tester.tap(find.byKey(const Key('parking-slot-load-more')));
    await tester.pumpAndSettle();
    expect(harness.loadMoreCalls, 1);

    Navigator.of(tester.element(find.byType(ParkingSlotPickerField))).pop();
    await tester.pumpAndSettle();

    harness.slots.clear();
    harness.error.value = 'Unable to load slots.';
    await openSheet(tester);
    await tester.tap(find.byKey(const Key('parking-slot-retry')));
    await tester.pumpAndSettle();

    expect(harness.retryCalls, 1);
  });

  testWidgets('shows loading and empty states', (tester) async {
    final harness = await pumpField(tester);
    harness.loading.value = true;
    await openSheet(tester, settle: false);

    expect(find.byType(CircularProgressIndicator), findsWidgets);

    harness.loading.value = false;
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('parking-slot-sheet-empty')), findsOneWidget);
  });
}
