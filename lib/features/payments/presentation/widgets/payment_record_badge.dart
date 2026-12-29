import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/utils/app_enum.dart';
import '../../../../core/utils/app_extensions.dart';
import 'payment_status_badge.dart';

/// Status pill for a settled payment record (used in history and receipts).
class PaymentRecordBadge extends StatelessWidget {
  const PaymentRecordBadge({required this.status, super.key});

  final PaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = paymentStatusTone(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tone.tintOf(context),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: tone.labelOf(context),
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
