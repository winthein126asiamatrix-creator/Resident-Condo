import '../../../../core/utils/app_dates.dart';
import '../../../config/domain/entities/condo_config.dart';

/// Duration limits and quick options for a lease renewal.
///
/// The configured minimum and maximum come from the condo config's
/// [LeaseConfig]. This helper is pure: it owns the month arithmetic, the
/// validation copy, and the bounded quick-option generation, while each screen
/// keeps its own selection state.
///
/// All month counts use [AppDates.leaseMonthsBetween], which matches how the
/// renewal presets are built: an N-month term ends on the day before the
/// N-month anniversary.
class LeaseRenewalTerms {
  const LeaseRenewalTerms({this.config});

  final LeaseConfig? config;

  /// Familiar terms offered first when they fit the configured range.
  static const List<int> _preferredMonths = <int>[12, 6];

  /// Additional useful terms for ranges the preferred list does not cover.
  static const List<int> _milestoneMonths = <int>[24, 3, 36];

  /// Keeps the quick row readable on a narrow phone.
  static const int _maxQuickOptions = 5;

  int? get minMonths => config?.effectiveMinLeaseMonths;

  int? get maxMonths => config?.effectiveMaxLeaseMonths;

  /// False when the API sent a minimum above the maximum.
  bool get isValid => config?.hasValidLeaseRange ?? true;

  bool get isConfigured => minMonths != null || maxMonths != null;

  /// The term the form opens on: 12 months, pulled into the configured range.
  int get defaultMonths {
    if (!isValid) return 12;
    var months = 12;
    final min = minMonths;
    final max = maxMonths;
    if (min != null && months < min) months = min;
    if (max != null && months > max) months = max;
    return months;
  }

  bool contains(int months) {
    if (months <= 0) return false;
    final min = minMonths;
    final max = maxMonths;
    return (min == null || months >= min) && (max == null || months <= max);
  }

  String? validateMonths(int months) {
    final configError = config?.validateRenewalMonths(months);
    if (configError != null) return configError;
    if (months <= 0) return 'Choose a lease term of at least one month.';
    return null;
  }

  String? validateTerm(DateTime start, DateTime end) {
    if (!end.isAfter(start)) {
      return 'The end date must be after the start date.';
    }
    return validateMonths(monthsBetween(start, end));
  }

  int monthsBetween(DateTime start, DateTime end) =>
      AppDates.leaseMonthsBetween(start, end);

  /// The canonical end date for an N-month term.
  DateTime endForMonths(DateTime start, int months) =>
      AppDates.addMonths(start, months).subtract(const Duration(days: 1));

  /// First end date that still counts as the configured minimum.
  DateTime? earliestEnd(DateTime start) {
    final min = minMonths;
    return min == null ? null : endForMonths(start, min);
  }

  /// Last end date that still counts as the configured maximum.
  DateTime? latestEnd(DateTime start) {
    final max = maxMonths;
    if (max == null) return null;
    return AppDates.addMonths(start, max + 1).subtract(const Duration(days: 2));
  }

  /// Quick terms that fit the configured range, deduplicated and sorted.
  ///
  /// A priority pool is used instead of filtering the old fixed list, so a
  /// range such as 8-10 months still gets options. Empty means the section
  /// should be hidden entirely.
  List<int> quickDurations() {
    if (!isValid) return const <int>[];
    final min = minMonths;
    final max = maxMonths;
    if (min == null && max == null) return const <int>[];
    if (min != null && max != null && min == max) return <int>[min];

    final pool = <int>[];
    void add(Iterable<int> values) {
      for (final value in values) {
        if (contains(value) && !pool.contains(value)) pool.add(value);
      }
    }

    add(_preferredMonths);
    add(<int>[?min, ?max]);
    add(_milestoneMonths);
    // Fill in a small window so every month in it is reachable.
    if (min != null && max != null && max - min <= 4) {
      add(<int>[(min + max) ~/ 2]);
    }

    return pool.take(_maxQuickOptions).toList()..sort();
  }
}
