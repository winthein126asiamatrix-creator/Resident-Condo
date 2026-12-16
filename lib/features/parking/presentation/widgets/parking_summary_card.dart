import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking_summary.dart';

/// Compact overview shown at the top of the Parking page.
///
/// Uses the same brand-filled hero treatment as the other feature summaries
/// (`AppHeroPanel`, the Payments balance card, Facilities, Lease, Visitors,
/// Services, Maintenance), so Parking reads as part of the same app.
///
/// The widget is presentation only: every value arrives through
/// [ParkingSummary], which is derived from already-loaded controller data
/// (and can later be backed by a summary API without changing this UI).
class ParkingSummaryCard extends StatelessWidget {
  const ParkingSummaryCard({
    this.summary,
    this.isLoading = false,
    this.errorMessage,
    super.key,
  });

  /// Null while the underlying data has not loaded yet.
  final ParkingSummary? summary;

  /// Shows placeholder values instead of a misleading zero.
  final bool isLoading;

  /// Shown as a compact inline note; the card keeps whatever values loaded.
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final value = summary;
    final error = errorMessage;
    final metrics = <_SummaryMetricData>[
      _SummaryMetricData(
        label: 'Assigned spaces',
        value: _count(value?.assignedSpaces),
        detail: 'From your unit',
        icon: Icons.local_parking_rounded,
      ),
      _SummaryMetricData(
        label: 'Slot requests',
        value: _count(value?.slotRequests),
        detail: _slotRequestDetail(value),
        icon: Icons.add_road_rounded,
      ),
      _SummaryMetricData(
        label: 'Guest reservations',
        value: _count(value?.guestReservations),
        detail: _guestReservationDetail(value),
        icon: Icons.local_taxi_outlined,
      ),
    ];

    return Container(
      key: const Key('parking-summary-card'),
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.brand,
        borderRadius: BorderRadius.circular(22.r),
        boxShadow: tokens.heroShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(17.r),
                ),
                child: Icon(
                  Icons.local_parking_rounded,
                  color: tokens.brandOnDark,
                  size: 27,
                ),
              ),
              14.w.widthBox(),
              Expanded(
                child: Text(
                  'Parking overview',
                  style: TextStyle(
                    color: tokens.brandOnDark,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (value != null)
                AppStatusPill(
                  label: '${value.assignedSpaces} assigned',
                  color: tokens.brandOnDark,
                  dense: true,
                ),
            ],
          ),
          16.h.heightBox(),
          _MetricsLayout(metrics: metrics),
          if (error != null) ...[
            10.h.heightBox(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: tokens.brandOnDark,
                ),
                6.w.widthBox(),
                Expanded(
                  child: Text(
                    error,
                    style: TextStyle(
                      color: tokens.brandOnDark,
                      fontSize: 11.sp,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (value != null && value.isDemoData) ...[
            10.h.heightBox(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: tokens.brandOnDarkMuted,
                ),
                6.w.widthBox(),
                Expanded(
                  child: Text(
                    'Requests and guest data are demo until the parking API '
                    'is connected.',
                    style: TextStyle(
                      color: tokens.brandOnDarkMuted,
                      fontSize: 10.5.sp,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _count(int? count) => count == null ? '–' : '$count';

  String _slotRequestDetail(ParkingSummary? value) {
    if (value == null) {
      return isLoading ? 'Loading…' : 'Not available';
    }
    if (value.slotRequests == 0) return 'None yet';
    return '${value.pendingSlotRequests} pending';
  }

  String _guestReservationDetail(ParkingSummary? value) {
    if (value == null) {
      return isLoading ? 'Loading…' : 'Not available';
    }
    if (value.guestReservations == 0) return 'None yet';
    return '${value.activeGuestReservations} active';
  }
}

class _SummaryMetricData {
  const _SummaryMetricData({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
}

/// Three metric columns on a normal phone, stacked rows when the text scale
/// or the width would make a column too narrow.
class _MetricsLayout extends StatelessWidget {
  const _MetricsLayout({required this.metrics});

  final List<_SummaryMetricData> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
        if (largeText || constraints.maxWidth < 300) {
          return Column(
            children: [
              for (var index = 0; index < metrics.length; index++) ...[
                if (index > 0) 8.h.heightBox(),
                _MetricRow(metric: metrics[index]),
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < metrics.length; index++) ...[
              if (index > 0) 10.w.widthBox(),
              Expanded(child: _MetricColumn(metric: metrics[index])),
            ],
          ],
        );
      },
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({required this.metric});

  final _SummaryMetricData metric;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          metric.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens.brandOnDark,
            fontSize: 11.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        6.h.heightBox(),
        Text(
          metric.value,
          style: TextStyle(
            color: tokens.onBrand,
            fontSize: 20.sp,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        2.h.heightBox(),
        Text(
          metric.detail,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: tokens.brandOnDarkMuted, fontSize: 10.5.sp),
        ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.metric});

  final _SummaryMetricData metric;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        Icon(metric.icon, size: 15, color: tokens.brandOnDark),
        8.w.widthBox(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                metric.label,
                style: TextStyle(
                  color: tokens.brandOnDark,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (metric.detail.isNotEmpty)
                Text(
                  metric.detail,
                  style: TextStyle(
                    color: tokens.brandOnDarkMuted,
                    fontSize: 10.5.sp,
                  ),
                ),
            ],
          ),
        ),
        8.w.widthBox(),
        Text(
          metric.value,
          style: TextStyle(
            color: tokens.onBrand,
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
