import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_status_pill.dart';

/// Brand summary at the top of the Visitors page.
///
/// Total visitors is exact (the list API's `total`). Upcoming visits is
/// derived from the records currently loaded, because the API exposes no
/// summary or filter endpoint.
class VisitorSummaryCard extends StatelessWidget {
  const VisitorSummaryCard({
    required this.totalVisitors,
    required this.upcomingVisits,
    required this.loadedVisitors,
    required this.onRefresh,
    super.key,
  });

  final int totalVisitors;
  final int upcomingVisits;
  final int loadedVisitors;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final loadedOnly = loadedVisitors < totalVisitors;
    return AppHeroPanel(
      icon: Icons.people_alt_rounded,
      title: 'Visitor access',
      subtitle: 'Registered visitors for your unit',
      trailing: IconButton(
        key: const Key('visitors-refresh'),
        tooltip: 'Refresh visitors',
        onPressed: onRefresh,
        icon: Icon(Icons.refresh_rounded, color: tokens.brandOnDark),
      ),
      leading: Row(
        children: [
          Expanded(
            child: _Metric(
              label: 'Total visitors',
              value: '$totalVisitors',
              icon: Icons.groups_2_outlined,
            ),
          ),
          12.w.widthBox(),
          Expanded(
            child: _Metric(
              label: 'Upcoming visits',
              value: '$upcomingVisits',
              icon: Icons.event_available_outlined,
            ),
          ),
        ],
      ),
      footnote: loadedOnly
          ? 'Upcoming is counted from the $loadedVisitors loaded records.'
          : 'Upcoming visits are counted from your visitor records.',
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: tokens.brandOnDarkMuted),
            5.w.widthBox(),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.brandOnDarkMuted,
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        5.h.heightBox(),
        Text(
          value,
          style: TextStyle(
            color: tokens.onBrand,
            fontSize: 22.sp,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
