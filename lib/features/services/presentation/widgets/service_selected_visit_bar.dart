import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';

/// Sticky bottom bar summarizing the selected visit with a Confirm action.
///
/// Shows "Selected visit", the chosen date + time, or "Pick a time" when no
/// time is chosen. Confirm is disabled until a valid date + available time is
/// selected, shows a loading state while submitting, and blocks repeat taps.
/// SafeArea keeps it clear of system navigation.
class ServiceSelectedVisitBar extends StatelessWidget {
  const ServiceSelectedVisitBar({
    required this.selectedVisitLabel,
    required this.canConfirm,
    required this.isSubmitting,
    required this.onConfirm,
    super.key,
  });

  /// e.g. `Dec 1, 2026 · 9:00 AM – 11:00 AM`, or null when no time is chosen.
  final String? selectedVisitLabel;

  /// Whether a valid date + available time slot is selected.
  final bool canConfirm;

  /// Whether a submission is in flight.
  final bool isSubmitting;

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final hasVisit =
        selectedVisitLabel != null && selectedVisitLabel!.isNotEmpty;
    final enabled = canConfirm && !isSubmitting;

    return SafeArea(
      top: false,
      child: Container(
        key: const Key('service-selected-visit-bar'),
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: tokens.surface,
          border: Border(top: BorderSide(color: tokens.border)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Selected date',
                    style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                  ),
                  3.h.heightBox(),
                  Text(
                    hasVisit ? selectedVisitLabel! : 'Pick a time',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasVisit ? tokens.ink : tokens.faint,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            12.w.widthBox(),
            SizedBox(
              height: AppSpacing.buttonHeight -10,
              child: FilledButton(
                key: const Key('confirm-service-booking'),
                onPressed: enabled ? onConfirm : null,
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.brand,
                  foregroundColor: tokens.onBrand,
                  disabledBackgroundColor: tokens.surfaceMuted,
                  disabledForegroundColor: tokens.faint,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                child: isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tokens.onBrand,
                        ),
                      )
                    : const Text(
                        'Confirm',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
