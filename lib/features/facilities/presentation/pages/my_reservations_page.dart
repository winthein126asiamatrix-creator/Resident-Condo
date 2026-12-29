import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/theme/app_spacing.dart';

import '../../../../core/utils/app_dates.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

import '../../../../core/widgets/app_section.dart';

import '../../../../core/widgets/app_state_message.dart';

import '../../domain/entities/facility.dart';

import '../controllers/facility_controller.dart';

import '../widgets/facility_image.dart';

import '../widgets/reservation_status_badge.dart';

/// Reservations this app knows about from the Facilities API, split into what
/// is still ahead and what has already happened.
///
/// The backend exposes no reservation list endpoint, so this only shows
/// reservations returned to this app (booking, detail and cancel responses).
class MyReservationsPage extends StatefulWidget {
  const MyReservationsPage({super.key});

  @override
  State<MyReservationsPage> createState() => _MyReservationsPageState();
}

class _MyReservationsPageState extends State<MyReservationsPage> {
  // A stateful page rather than a GetView so the list is refreshed when the
  // screen is opened, which is what makes a brand new reservation show up here
  // straight after booking it.
  final FacilityController controller = Get.find<FacilityController>();

  @override
  void initState() {
    super.initState();
    controller.loadReservations();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'My Reservations',
        subtitle: 'Bookings made in this app',
        onBack: () {
          // Reached from the facilities tab this pops; reached from the success
          // page it is the only route left, so it returns to the app shell.
          if (Get.key.currentState?.canPop() ?? false) {
            Get.back<void>();
          } else {
            Get.offAllNamed(AppRoutes.home);
          }
        },
      ),
      body: Obx(() {
        if (controller.isReservationsLoading.value &&
            controller.reservations.isEmpty) {
          return Center(child: CircularProgressIndicator());
        }
        final error = controller.reservationsError.value;
        if (error != null && controller.reservations.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load reservations',
            message: error,
            icon: Icons.event_busy_outlined,
            actionLabel: 'Try again',
            onAction: controller.loadReservations,
          );
        }
        if (controller.reservations.isEmpty) {
          return AppStateMessage(
            key: Key('my-reservations-empty'),
            title: 'No Reservations Yet',
            message:
                'Reservations you make in this app will appear here.',
            icon: Icons.event_available_outlined,
            actionLabel: 'Explore Facilities',
            onAction: () => Get.offAllNamed(AppRoutes.home),
          );
        }

        final upcoming = controller.upcomingReservations;
        final past = controller.pastReservations;

        return RefreshIndicator(
          onRefresh: controller.loadReservations,
          child: ListView(
            key: Key('my-reservations-scroll'),
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              if (controller.isShowingCachedReservations.value) ...[
                const _CachedReservationsNotice(),
                14.h.heightBox(),
              ],
              if (upcoming.isNotEmpty) ...[
                AppSectionHeader(title: 'Upcoming', count: upcoming.length),
                10.h.heightBox(),
                for (final reservation in upcoming)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: _ReservationCard(
                      reservation: reservation,
                      facility: controller.facilityById(reservation.facilityId),
                    ),
                  ),
              ],
              if (past.isNotEmpty) ...[
                (upcoming.isEmpty ? 0 : 16.h).heightBox(),
                AppSectionHeader(title: 'Past', count: past.length),
                10.h.heightBox(),
                for (final reservation in past)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: _ReservationCard(
                      reservation: reservation,
                      facility: controller.facilityById(reservation.facilityId),
                    ),
                  ),
              ],
            ],
          ),
        );
      }),
    );
  }
}

/// Says the reservations on screen came from this device and were not
/// refreshed by the API.
class _CachedReservationsNotice extends StatelessWidget {
  const _CachedReservationsNotice();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      key: const Key('my-reservations-cached-notice'),
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: tokens.muted),
          10.w.widthBox(),
          Expanded(
            child: Text(
              'Showing saved reservations. Pull down to try again.',
              style: TextStyle(color: tokens.muted, fontSize: 14.sp),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({required this.reservation, this.facility});

  final FacilityReservation reservation;

  /// Used for the photo when the facility is still loaded; the card falls back
  /// to an icon when it is not.
  final Facility? facility;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      key: Key('reservation-card-${reservation.id}'),
      padding: EdgeInsets.all(14),
      onTap: () {
        vibrateNow();
        Get.toNamed(AppRoutes.reservationDetail, arguments: reservation);
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FacilityThumb(
            imageUrl: reservation.facilityImageUrl ?? facility?.imageUrl,
          ),
          13.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        reservation.facilityName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.ink,
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    8.w.widthBox(),
                    ReservationStatusBadge(
                      reservation: reservation,
                      dense: true,
                    ),
                  ],
                ),
                8.h.heightBox(),
                _MetaLine(
                  icon: Icons.calendar_today_rounded,
                  label: AppDates.formatLong(AppDates.parse(reservation.date)),
                ),
                4.h.heightBox(),
                _MetaLine(
                  icon: Icons.schedule_rounded,
                  label: reservation.time,
                ),
                4.h.heightBox(),
                _MetaLine(
                  icon: Icons.groups_outlined,
                  label: '${reservation.guestCount} guests',
                ),
                if (reservation.id.isNotEmpty) ...[
                  8.h.heightBox(),
                  Text(
                    '#${reservation.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.faint,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        Icon(icon, size: 13, color: tokens.muted),
        6.w.widthBox(),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: tokens.muted, fontSize: 14.sp),
          ),
        ),
      ],
    );
  }
}

/// Small square facility photo with the same fallback the amenities grid uses.
class _FacilityThumb extends StatelessWidget {
  const _FacilityThumb({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: tokens.brand,
        borderRadius: BorderRadius.circular(16.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: FacilityImage(imageUrl: imageUrl, fallbackIconSize: 26),
    );
  }
}
