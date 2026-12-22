import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../models/visitor_parking_slot.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_theme_tokens.dart';
import '../utils/sized_box_extensions.dart';
import 'app_buttons.dart';
import 'app_form_field.dart';
import 'app_picker_field.dart';
import 'app_primary_action.dart';
import 'parking_slot_tile.dart';

/// Callback bag that lets the shared picker read a feature's existing
/// availability state without importing that feature's controller.
class ParkingSlotPickerSource {
  const ParkingSlotPickerSource({
    required this.slots,
    required this.isLoading,
    required this.isLoadingMore,
    required this.error,
    required this.hasMore,
    required this.onRetry,
    required this.onLoadMore,
  });

  final List<ParkingSlot> Function() slots;
  final bool Function() isLoading;
  final bool Function() isLoadingMore;
  final String? Function() error;
  final bool Function() hasMore;
  final Future<void> Function() onRetry;
  final Future<void> Function() onLoadMore;
}

/// Compact parking-slot field shared by the Visitor and Guest Parking forms.
///
/// The list itself lives in a scrollable bottom sheet instead of inline in the
/// form.
class ParkingSlotPickerField extends StatelessWidget {
  const ParkingSlotPickerField({
    required this.source,
    required this.selectedSlot,
    required this.onConfirmed,
    this.enabled = true,
    this.requiredHelperText = 'A parking slot is required for this visit.',
    super.key,
  });

  final ParkingSlotPickerSource source;
  final ParkingSlot? selectedSlot;
  final ValueChanged<int> onConfirmed;
  final bool enabled;
  final String requiredHelperText;

  @override
  Widget build(BuildContext context) {
    final code = selectedSlot?.code.trim() ?? '';
    return AppPickerField(
      fieldKey: const Key('parking-slot-field'),
      label: 'Parking slot',
      value: code.isEmpty ? 'Select Parking Slot' : code,
      helperText: code.isEmpty
          ? requiredHelperText
          : 'Tap to change the selected slot.',
      icon: Icons.local_parking_rounded,
      enabled: enabled,
      onPressed: () => _open(context),
    );
  }

  Future<void> _open(BuildContext context) async {
    final confirmed = await showParkingSlotPickerSheet(
      context,
      source: source,
      selectedSlotId: selectedSlot?.id,
    );
    if (confirmed == null) return;
    onConfirmed(confirmed);
  }
}

/// Opens the searchable slot list. Returns the confirmed slot id, or null when
/// the resident cancels or dismisses the sheet.
Future<int?> showParkingSlotPickerSheet(
  BuildContext context, {
  required ParkingSlotPickerSource source,
  int? selectedSlotId,
}) {
  final tokens = AppThemeTokens.of(context);
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.78,
      child: _ParkingSlotPickerSheet(
        source: source,
        selectedSlotId: selectedSlotId,
      ),
    ),
  );
}

class _ParkingSlotPickerSheet extends StatefulWidget {
  const _ParkingSlotPickerSheet({
    required this.source,
    this.selectedSlotId,
  });

  final ParkingSlotPickerSource source;
  final int? selectedSlotId;

  @override
  State<_ParkingSlotPickerSheet> createState() =>
      _ParkingSlotPickerSheetState();
}

class _ParkingSlotPickerSheetState extends State<_ParkingSlotPickerSheet> {
  final TextEditingController _search = TextEditingController();
  int? _tempSelectedId;
  bool _actionPending = false;

  @override
  void initState() {
    super.initState();
    _tempSelectedId = widget.selectedSlotId;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ParkingSlot> _filtered(List<ParkingSlot> slots) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return slots;
    return slots
        .where(
          (slot) =>
              slot.code.toLowerCase().contains(query) ||
              (slot.zone?.name.toLowerCase().contains(query) ?? false),
        )
        .toList(growable: false);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_actionPending) return;
    setState(() => _actionPending = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _actionPending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            10.h.heightBox(),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            12.h.heightBox(),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Parking Slot',
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 19.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('parking-slot-sheet-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                    icon: Icon(Icons.close_rounded, color: tokens.muted),
                  ),
                ],
              ),
            ),
            8.h.heightBox(),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: AppTextField(
                fieldKey: const Key('parking-slot-search'),
                label: 'Search slots',
                hint: 'Slot code or zone',
                icon: Icons.search_rounded,
                controller: _search,
                onChanged: (_) => setState(() {}),
                suffixIconLabel: _search.text.isEmpty ? null : 'Clear',
                onSuffixTap: () {
                  _search.clear();
                  setState(() {});
                },
              ),
            ),
            10.h.heightBox(),
            Expanded(child: _buildList(context)),
            8.h.heightBox(),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: AppOutlinedButton(
                      key: const Key('parking-slot-cancel'),
                      label: 'Cancel',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  10.w.widthBox(),
                  Expanded(
                    child: Obx(() {
                      final slots = widget.source.slots();
                      final effective = slots.any(
                        (slot) => slot.id == _tempSelectedId,
                      )
                        ? _tempSelectedId
                        : null;
                      return AppPrimaryAction(
                        key: const Key('parking-slot-confirm'),
                        label: 'Confirm Selection',
                        icon: Icons.check_circle_outline_rounded,
                        onPressed: effective == null
                            ? null
                            : () => Navigator.of(context).pop(effective),
                      );
                    }),
                  ),
                ],
              ),
            ),
            12.h.heightBox(),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final slots = widget.source.slots();
      final loading = widget.source.isLoading();
      final loadingMore = widget.source.isLoadingMore();
      final error = widget.source.error();
      final hasMore = widget.source.hasMore();
      final filtered = _filtered(slots);
      final effective = slots.any((slot) => slot.id == _tempSelectedId)
          ? _tempSelectedId
          : null;

      if (loading && slots.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }
      if (error != null && slots.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error,
                  key: const Key('parking-slot-sheet-error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppPalette.danger,
                    fontSize: 12.sp,
                  ),
                ),
                8.h.heightBox(),
                TextButton(
                  key: const Key('parking-slot-retry'),
                  onPressed: _actionPending
                      ? null
                      : () => _run(widget.source.onRetry),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      if (slots.isEmpty) {
        return Center(
          child: Text(
            'No visitor slots are free for this schedule.',
            key: const Key('parking-slot-sheet-empty'),
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.muted, fontSize: 12.sp),
          ),
        );
      }
      if (filtered.isEmpty) {
        return Center(
          child: Text(
            'No slots match your search.',
            key: const Key('parking-slot-sheet-no-match'),
            style: TextStyle(color: tokens.muted, fontSize: 12.sp),
          ),
        );
      }
      return ListView(
        key: const Key('parking-slot-sheet-scroll'),
        padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
        children: [
          if (error != null) ...[
            Text(
              error,
              style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
            ),
            8.h.heightBox(),
          ],
          for (final slot in filtered)
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: ParkingSlotTile(
                key: Key('parking-slot-option-${slot.id}'),
                slot: slot,
                selected: slot.id == effective,
                onTap: () => setState(() => _tempSelectedId = slot.id),
              ),
            ),
          if (hasMore)
            Center(
              child: TextButton(
                key: const Key('parking-slot-load-more'),
                onPressed: loadingMore || _actionPending
                    ? null
                    : () => _run(widget.source.onLoadMore),
                child: loadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Load more slots'),
              ),
            ),
        ],
      );
    });
  }
}
