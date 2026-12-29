import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../domain/entities/facility.dart';
import '../controllers/facility_controller.dart';
import '../widgets/facility_image.dart';

class FacilityDetailPage extends StatefulWidget {
  const FacilityDetailPage({required this.facility, super.key});

  final Facility facility;

  @override
  State<FacilityDetailPage> createState() => _FacilityDetailPageState();
}

class _FacilityDetailPageState extends State<FacilityDetailPage> {
  final FacilityController controller = Get.find<FacilityController>();
  late Facility _facility;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _facility = widget.facility;
    _fetch();
  }

  Future<void> _fetch() async {
    final loaded = await controller.loadFacilityDetail(_facility.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (loaded != null) {
        _facility = loaded;
      } else {
        _error =
            controller.facilityDetailError.value ??
            'Unable to refresh facility details.';
      }
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final current = _facility;
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: AppDetailAppBar(title: 'Facility details'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.pageTop,
          AppSpacing.gutter,
          32,
        ),
        children: [
          if (_loading) ...[
            LinearProgressIndicator(
              key: const Key('facility-detail-loading'),
              minHeight: 2,
            ),
            10.h.heightBox(),
          ],
          if (_error != null) ...[
            _DetailErrorNotice(message: _error!, onRetry: _refresh),
            12.h.heightBox(),
          ],
          _FacilityHero(facility: current),
          20.h.heightBox(),
          _Section(
            title: 'About this facility',
            child: Text(
              current.description,
              style: TextStyle(color: tokens.mutedStrong, height: 1.45),
            ),
          ),
          16.h.heightBox(),
          _Section(
            title: 'Good to know',
            child: Column(
              children: [
                _Line(label: 'Location', value: current.location),
                _Line(
                  label: 'Opening hours',
                  value: current.openingHoursDisplay,
                ),
                _Line(label: 'Capacity', value: current.capacityLabel),
                _Line(label: 'Rules', value: current.rules),
                if (current.status.trim().isNotEmpty)
                  _Line(label: 'Status', value: current.status),
              ],
            ),
          ),
          16.h.heightBox(),
          Text(
            current.isActive
                ? 'Live start times, durations and guest limits are confirmed on the booking screen.'
                : 'This facility is currently ${current.status.isEmpty ? 'unavailable' : current.status} and cannot be booked.',
            style: TextStyle(
              color: current.isActive ? tokens.muted : AppPalette.danger,
              fontSize: 14.sp,
              height: 1.4,
            ),
          ),
          20.h.heightBox(),
          FilledButton.icon(
            onPressed: current.isActive
                ? () {
                    vibrateNow();
                    controller.selectFacility(current);
                    Get.toNamed(AppRoutes.facilityReserve);
                  }
                : null,
            icon: Icon(
              current.isActive
                  ? Icons.event_available_rounded
                  : Icons.block_rounded,
              size: 18,
            ),
            label: Text(
              current.isActive ? 'Reserve facility' : 'Currently unavailable',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.brand,
              foregroundColor: tokens.onBrand,
              minimumSize: Size.fromHeight(52),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailErrorNotice extends StatelessWidget {
  const _DetailErrorNotice({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('facility-detail-error'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppPalette.danger,
          ),
          8.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppPalette.danger,
                fontSize: 14.sp,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          8.w.widthBox(),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.danger,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _FacilityHero extends StatelessWidget {
  const _FacilityHero({required this.facility});

  final Facility facility;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22.r),
      child: SizedBox(
        height: 230,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FacilityImage(imageUrl: facility.imageUrl, fallbackIconSize: 72),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x11000000), Color(0xAA000000)],
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  facility.capacityLabel,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    facility.name,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  5.h.heightBox(),
                  Text(
                    '${facility.location}  · ${facility.openingHoursDisplay}',
                    style: TextStyle(color: Colors.white70, fontSize: 14.sp),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.sp),
          ),
          8.h.heightBox(),
          child,
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: tokens.muted)),
          ),
          12.w.widthBox(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
