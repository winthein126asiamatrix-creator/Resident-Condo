import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/condo_service.dart';

/// Presentation-only icon mapping for API-driven categories.
///
/// Category *definitions* live in the backend; this only chooses an icon. Keyed
/// on the API category `code` (falling back to `label` by callers), normalized
/// `trim().toLowerCase()`. Known codes get a specific icon; **unknown, new, or
/// missing categories fall back to [Icons.handyman_outlined].** Nothing is
/// dropped — unknown categories keep their API id/code/label elsewhere.
IconData serviceIcon(String? categoryKey) {
  switch (_normalizeCategoryKey(categoryKey)) {
    case 'cleaning':
      return Icons.cleaning_services_outlined;
    case 'laundry':
      return Icons.local_laundry_service_outlined;
    case 'pestcontrol':
      return Icons.pest_control_outlined;
    case 'waste':
      return Icons.delete_outline_rounded;
    case 'aircon':
      return Icons.ac_unit_rounded;
    case 'catering':
      return Icons.restaurant_outlined;
    case 'moving':
      return Icons.local_shipping_outlined;
    default:
      return Icons.handyman_outlined;
  }
}

String _normalizeCategoryKey(String? value) {
  return (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');
}

Color serviceStatusColor(ServiceRequestStatus status, AppThemeTokens tokens) {
  switch (status) {
    case ServiceRequestStatus.requested:
      return AppPalette.info;
    case ServiceRequestStatus.scheduled:
      return AppPalette.warning;
    case ServiceRequestStatus.inProgress:
      return tokens.brand;
    case ServiceRequestStatus.completed:
      return AppPalette.success;
    case ServiceRequestStatus.cancelled:
      return AppPalette.danger;
  }
}
String bookingDurationLabel(int minutes) {
  if (minutes < 60) return '$minutes minutes';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  final hourPart = '$hours hour${hours == 1 ? '' : 's'}';
  return rest == 0 ? hourPart : '$hourPart $rest minutes';
}

class ServiceStatusPill extends StatelessWidget {
  const ServiceStatusPill({
    required this.status,
    this.label,
    this.dense = true,
    super.key,
  });

  final ServiceRequestStatus status;
  final String? label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return AppStatusPill(
      label: label ?? status.label,
      color: serviceStatusColor(status, AppThemeTokens.of(context)),
      textColor: AppPalette.darkText,
      dense: dense,
    );
  }
}
// serviceStatusColor(request.status, tokens),
