import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/theme/app_palette.dart';

import '../../../../core/theme/app_radius.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/utils/app_dates.dart';

import '../../../../core/utils/app_formatters.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_dialogs.dart';

import '../../../../core/widgets/app_state_message.dart';

import '../../../../core/widgets/app_status_pill.dart';

import '../../../config/presentation/controllers/condo_config_controller.dart';

import '../../domain/entities/lease.dart';

import '../../domain/services/lease_renewal_terms.dart';

import '../controllers/lease_controller.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

import '../../../../core/widgets/app_form_field.dart';

class LeaseRenewalPage extends StatefulWidget {
  const LeaseRenewalPage({super.key});

  @override
  State<LeaseRenewalPage> createState() => _LeaseRenewalPageState();
}

class _LeaseRenewalPageState extends State<LeaseRenewalPage> {
  final LeaseController controller = Get.find<LeaseController>();
  final TextEditingController _rentController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  late DateTime _start;
  late DateTime _end;
  bool _seeded = false;
  String _error = '';
  Worker? _configWorker;

  CondoConfigController? get _configController =>
      Get.isRegistered<CondoConfigController>()
      ? Get.find<CondoConfigController>()
      : null;

  /// The day after the current term ends, which is the earliest sensible start
  /// for a renewal and the day the form opens on.
  static DateTime _firstRenewalDay(Lease lease) =>
      AppDates.dateOnly(lease.endDate).add(Duration(days: 1));

  /// Quick lengths generated from the configured duration range.
  ///
  /// The old fixed 4/6/12 list is only a preference seed inside
  /// [LeaseRenewalTerms]; options outside the configured range are never shown.
  List<_DatePreset> _endPresets(DateTime start) {
    final terms = controller.renewalTerms;
    return [
      for (final months in terms.quickDurations())
        _DatePreset(
          terms.endForMonths(start, months),
          '+${_monthsLabel(months)}',
          months,
        ),
    ];
  }

  @override
  void initState() {
    super.initState();
    final config = _configController;
    if (config != null) {
      // Limits can arrive after the page opens (cache, then refresh). Re-clamp
      // the selection instead of leaving an invalid term on screen.
      _configWorker = ever(config.config, (_) {
        if (!mounted || !_seeded) return;
        _clampSelectionToTerms();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seed(controller.selectedLease.value);
  }

  /// Fills the form in once, from whichever lease is open. Called both on the
  /// first build and whenever a lease arrives after the page was mounted, so the
  /// form is never read before it has dates in it.
  void _seed(Lease? lease) {
    if (_seeded || lease == null) {
      return;
    }
    _seeded = true;
    _start = _firstRenewalDay(lease);
    final terms = controller.renewalTerms;
    _end = terms.endForMonths(_start, terms.defaultMonths);
    _rentController.text = (lease.monthlyRent * 1.03).round().toString();
  }

  @override
  void dispose() {
    _configWorker?.dispose();
    _rentController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final lease = controller.selectedLease.value;
      if (lease == null) {
        return Scaffold(
          appBar: AppDetailAppBar(title: 'Lease renewal'),
          body: AppStateMessage(
            title: 'No lease selected',
            message: 'Open your lease before requesting a renewal.',
            icon: Icons.description_outlined,
            actionLabel: 'Back to lease',
            onAction: () => Get.offNamed(AppRoutes.lease),
          ),
        );
      }

      // if (!controller.canRequestRenewal(lease)) {
      //   return Scaffold(
      //     appBar: AppDetailAppBar(title: 'Lease renewal'),
      //     body: AppStateMessage(
      //       title: 'Renewal unavailable',
      //       message: controller.renewalUnavailableMessage(lease),
      //       icon: Icons.description_outlined,
      //       actionLabel: 'Back to lease',
      //       onAction: () => Get.offNamed(AppRoutes.lease),
      //     ),
      //   );
      // }

      _seed(lease);
      final terms = controller.renewalTerms;
      final availability = _termsAvailability(terms);
      final canSubmit =
          availability == _TermsAvailability.ready ||
          availability == _TermsAvailability.unconfigured;

      return Scaffold(
        appBar: AppDetailAppBar(title: 'Lease renewal'),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 32,
          ),
          children: [
            AppCard(
              color: tokens.brandTint,
              borderColor: tokens.brandSoft,
              child: Row(
                children: [
                  AppIconTile(
                    icon: Icons.autorenew_rounded,
                    color: tokens.brand,
                  ),
                  12.w.widthBox(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current term',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: tokens.ink,
                          ),
                        ),
                        3.h.heightBox(),
                        Text(
                          '${AppDates.format(lease.startDate)} to '
                          '${AppDates.format(lease.endDate)}',
                          style: TextStyle(
                            color: tokens.mutedStrong,
                            fontSize: 12.sp,
                          ),
                        ),
                        3.h.heightBox(),
                        Text(
                          '${AppFormatters.money(lease.monthlyRent, lease.currency)} / month · '
                          '${lease.daysRemaining} days left',
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 12.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            20.h.heightBox(),
            Text(
              'Proposed term',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.sp),
            ),
            10.h.heightBox(),
            _TermPicker(
              lease: lease,
              start: _start,
              end: _end,
              endPresets: _endPresets(_start),
              selectedMonths: terms.monthsBetween(_start, _end),
              rangeHint: _rangeHint(terms),
              availability: availability,
              onRetry: _retryConfig,
              onEndSelected: (value) => setState(() {
                _end = value;
                _error = '';
              }),
              onPickStart: () => _pickCustomStart(lease),
              onPickEnd: _pickCustomEnd,
              durationLabel: _durationLabel(),
            ),
            20.h.heightBox(),
            AppTextField(
              fieldKey: Key('renewal-rent-field'),
              label: 'Proposed monthly rent  (${lease.currency})',
              controller: _rentController,
              icon: Icons.payments_outlined,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              hint: '2400',
            ),
            20.h.heightBox(),
            AppTextField(
              label: 'Note (optional)',
              controller: _noteController,
              maxLines: 3,
              hint: 'Add context for the other party',
            ),
            24.h.heightBox(),
            if (_error.isNotEmpty) ...[
              10.h.heightBox(),
              Text(_error, style: TextStyle(color: AppPalette.danger)),
            ],
            if (controller.errorMessage.value != null) ...[
              10.h.heightBox(),
              Text(
                controller.errorMessage.value!,
                style: TextStyle(color: AppPalette.danger),
              ),
            ],
            10.h.heightBox(),
            FilledButton.icon(
              key: Key('submit-renewal'),
              onPressed: controller.isSubmitting.value || !canSubmit
                  ? null
                  : _submit,
              icon: controller.isSubmitting.value
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.onBrand,
                      ),
                    )
                  : Icon(Icons.send_rounded, size: 18),
              label: Text(
                controller.isSubmitting.value
                    ? 'Sending request...'
                    : 'Send renewal request',
              ),
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _submit() async {
    _error = '';
    final rent = double.tryParse(_rentController.text.trim());
    if (rent == null || rent <= 0) {
      setState(() => _error = 'Enter the proposed monthly rent.');
      return;
    }
    if (!_end.isAfter(_start)) {
      setState(() => _error = 'The end date must be after the start date.');
      return;
    }

    final terms = controller.renewalTerms;
    final availability = _termsAvailability(terms);
    if (availability == _TermsAvailability.loading ||
        availability == _TermsAvailability.unavailable) {
      setState(() => _error = 'Lease term limits are not available yet.');
      return;
    }
    if (availability == _TermsAvailability.invalid) {
      setState(
        () => _error =
            'Lease term limits are misconfigured. Please contact management.',
      );
      return;
    }
    final durationError = terms.validateTerm(_start, _end);
    if (durationError != null) {
      setState(() => _error = durationError);
      return;
    }

    final lease = controller.selectedLease.value;
    if (lease == null) {
      return;
    }

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Send renewal request?',
      message:
          'Propose ${AppFormatters.money(rent, lease.currency)} per month from '
          '${AppDates.format(_start)} to ${AppDates.format(_end)} '
          '(${_durationLabel()}).',
      confirmLabel: 'Send request',
    );
    if (!confirmed || !mounted) {
      return;
    }

    final renewal = await controller.requestRenewal(
      lease: lease,
      proposedStart: _start,
      proposedEnd: _end,
      proposedRent: rent,
      note: _noteController.text.trim(),
    );
    if (!mounted) {
      return;
    }
    if (renewal == null) {
      // The controller's message is rendered separately, so only fill the
      // inline error when it has nothing to say.
      if (controller.errorMessage.value == null) {
        setState(() => _error = 'The request failed.');
      }
      return;
    }
    Get.offNamed(AppRoutes.leaseRenewalSent, arguments: renewal);
  }

  /// Opens the calendar for the start date. Any day the resident has not been
  /// offered as a quick option can be picked here.
  Future<void> _pickCustomStart(Lease lease) async {
    final first = AppDates.dateOnly(lease.startDate);
    final last = AppDates.dateOnly(_end).isAfter(first)
        ? AppDates.dateOnly(_end)
        : first;
    final picked = await showDatePicker(
      context: context,
      initialDate: _start.isBefore(first) || _start.isAfter(last)
          ? first
          : _start,
      firstDate: first,
      lastDate: last,
      helpText: 'New start date',
    );
    if (picked == null) {
      return;
    }
    final terms = controller.renewalTerms;
    setState(() {
      // The resident has already chosen how long they want, so moving the start
      // moves the end by the same number of days and keeps the term intact.
      // The result is re-clamped if the configured range no longer allows it.
      final span = AppDates.daysBetween(_start, _end).clamp(1, 36500);
      _start = AppDates.dateOnly(picked);
      _end = _clampedEnd(_start, _start.add(Duration(days: span)), terms);
      _error = '';
    });
  }

  /// Opens the calendar for the end date, bounded to a real term after the
  /// chosen start and to the configured duration range.
  Future<void> _pickCustomEnd() async {
    final terms = controller.renewalTerms;
    final earliest = terms.isValid ? terms.earliestEnd(_start) : null;
    final latest = terms.isValid ? terms.latestEnd(_start) : null;
    final first = earliest ?? _start.add(const Duration(days: 1));
    // Keep the previous technical guard when no configured maximum exists.
    final last = latest ?? AppDates.addMonths(_start, 120);
    final initial = _end.isBefore(first)
        ? first
        : (_end.isAfter(last) ? last : _end);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'New end date',
    );
    if (picked == null) {
      return;
    }
    setState(() {
      _end = AppDates.dateOnly(picked);
      _error = '';
    });
  }

  /// How long the proposed term is, in the words the resident would use.
  ///
  /// Whole months come from the same calendar-month count used for validation,
  /// so the label and the enforced limits can never disagree.
  String _durationLabel() {
    final months = controller.renewalTerms.monthsBetween(_start, _end);
    final days = AppDates.inclusiveDaysBetween(_start, _end);
    final parts = <String>[];
    if (months == 12) {
      parts.add('1 year');
    } else if (months > 12 && months % 12 == 0) {
      parts.add('${months ~/ 12} years');
    } else if (months > 0) {
      parts.add('$months month${months == 1 ? '' : 's'}');
    }
    parts.add('$days day${days == 1 ? '' : 's'}');
    return parts.join(' · ');
  }

  /// The nearest end date that satisfies [terms], leaving a valid date alone.
  DateTime _clampedEnd(DateTime start, DateTime end, LeaseRenewalTerms terms) {
    if (!terms.isValid || !terms.isConfigured) return end;
    final months = terms.monthsBetween(start, end);
    if (terms.contains(months)) return end;
    var clamped = months < 1 ? 1 : months;
    final min = terms.minMonths;
    final max = terms.maxMonths;
    if (min != null && clamped < min) clamped = min;
    if (max != null && clamped > max) clamped = max;
    return terms.endForMonths(start, clamped);
  }

  void _clampSelectionToTerms() {
    final next = _clampedEnd(_start, _end, controller.renewalTerms);
    if (next == _end) return;
    setState(() {
      _end = next;
      _error = '';
    });
  }

  _TermsAvailability _termsAvailability(LeaseRenewalTerms terms) {
    final configController = _configController;
    if (configController == null) {
      return terms.isConfigured
          ? _TermsAvailability.ready
          : _TermsAvailability.unconfigured;
    }
    final config = configController.config.value;
    if (config == null) {
      if (configController.isLoading.value) {
        return _TermsAvailability.loading;
      }
      if (configController.errorMessage.value != null) {
        return _TermsAvailability.unavailable;
      }
      return _TermsAvailability.loading;
    }
    // A config with no lease block is not an error: there are no limits to
    // apply, so the form falls back to the basic date checks.
    if (config.lease == null) return _TermsAvailability.unconfigured;
    if (!terms.isValid) return _TermsAvailability.invalid;
    if (!terms.isConfigured) return _TermsAvailability.unconfigured;
    return _TermsAvailability.ready;
  }

  String? _rangeHint(LeaseRenewalTerms terms) {
    if (!terms.isValid) return null;
    final min = terms.minMonths;
    final max = terms.maxMonths;
    if (min != null && max != null) {
      return min == max
          ? 'Renewal term is fixed at ${_monthsLabel(min)}.'
          : 'Renewal terms from $min to ${_monthsLabel(max)}.';
    }
    if (min != null) return 'Minimum renewal term is ${_monthsLabel(min)}.';
    if (max != null) return 'Maximum renewal term is ${_monthsLabel(max)}.';
    return null;
  }

  void _retryConfig() {
    _configController?.retry();
  }
}

String _monthsLabel(int months) => '$months month${months == 1 ? '' : 's'}';

/// How the configured lease duration limits can be used on this screen.
enum _TermsAvailability { ready, unconfigured, loading, unavailable, invalid }

/// A quick date option: the day itself, plus the shorthand a resident would use
/// to ask for it.
@immutable
class _DatePreset {
  const _DatePreset(this.value, this.label, this.months);

  final DateTime value;
  final String label;

  /// Term length this preset represents, used to highlight the chip when the
  /// selected dates fall in the same month window.
  final int months;
}

/// The term a resident is proposing: both dates, how long they add up to, and
/// the quick ways of setting its length.
///
/// Both tiles open the calendar, so any day can be chosen, and the quick lengths
/// below them cover the terms people actually ask for. The duration strip sits
/// between the two dates so it always reflects the pair above it.
class _TermPicker extends StatelessWidget {
  const _TermPicker({
    required this.lease,
    required this.start,
    required this.end,
    required this.endPresets,
    required this.selectedMonths,
    required this.rangeHint,
    required this.availability,
    required this.onRetry,
    required this.onEndSelected,
    required this.onPickStart,
    required this.onPickEnd,
    required this.durationLabel,
  });

  final Lease lease;
  final DateTime start;
  final DateTime end;
  final List<_DatePreset> endPresets;
  final int selectedMonths;
  final String? rangeHint;
  final _TermsAvailability availability;
  final VoidCallback onRetry;
  final ValueChanged<DateTime> onEndSelected;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final String durationLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: _DateTile(
                      fieldKey: Key('renewal-start-date'),
                      caption: 'Starts',
                      value: start,
                      onTap: onPickStart,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: tokens.faint,
                    ),
                  ),
                  Expanded(
                    child: _DateTile(
                      fieldKey: Key('renewal-end-date'),
                      caption: 'Ends',
                      value: end,
                      onTap: onPickEnd,
                    ),
                  ),
                ],
              ),
              12.h.heightBox(),
              _DurationStrip(lease: lease, start: start, label: durationLabel),
              if (rangeHint != null) ...[
                10.h.heightBox(),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rangeHint!,
                    style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (availability == _TermsAvailability.loading) ...[
          12.h.heightBox(),
          Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: tokens.brand,
                ),
              ),
              8.w.widthBox(),
              Expanded(
                child: Text(
                  'Loading lease term limits…',
                  style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                ),
              ),
            ],
          ),
        ],
        if (availability == _TermsAvailability.unavailable ||
            availability == _TermsAvailability.invalid) ...[
          12.h.heightBox(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: AppPalette.danger,
              ),
              6.w.widthBox(),
              Expanded(
                child: Text(
                  availability == _TermsAvailability.invalid
                      ? 'Lease term limits are misconfigured. Please contact management.'
                      : 'Lease term limits are unavailable.',
                  style: TextStyle(
                    color: AppPalette.danger,
                    fontSize: 11.5.sp,
                    height: 1.3,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ],
        if (endPresets.isNotEmpty) ...[
          16.h.heightBox(),
          Text(
            'Quick lengths',
            style: TextStyle(
              color: tokens.mutedStrong,
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          8.h.heightBox(),
          _QuickDateRow(
            presets: endPresets,
            selectedMonths: selectedMonths,
            onSelected: onEndSelected,
          ),
        ],
      ],
    );
  }
}

/// One end of the term. Tapping it opens the calendar for any date at all.
class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.fieldKey,
    required this.caption,
    required this.value,
    required this.onTap,
  });

  final Key fieldKey;
  final String caption;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final radius = BorderRadius.circular(AppRadius.md);
    return Material(
      key: fieldKey,
      color: tokens.surfaceMuted,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                caption.toUpperCase(),
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 9.5.sp,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              6.h.heightBox(),
              // Shrinks rather than wraps, so a long date never breaks the row.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  AppDates.format(value),
                  maxLines: 1,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              2.h.heightBox(),
              Text(
                AppDates.weekday(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: tokens.muted, fontSize: 11.sp),
              ),
              8.h.heightBox(),
              Row(
                children: [
                  Icon(Icons.event_rounded, size: 13, color: tokens.brand),
                  4.w.widthBox(),
                  Flexible(
                    child: Text(
                      'Pick a date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.brand,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The running total for the pair above it: how long the term is, and how its
/// start lines up with the term it replaces.
class _DurationStrip extends StatelessWidget {
  const _DurationStrip({
    required this.lease,
    required this.start,
    required this.label,
  });

  final Lease lease;
  final DateTime start;
  final String label;

  /// Plain wording for where the new term begins, so an overlap or a long gap
  /// is never left for the resident to work out.
  String get _timing {
    final gap = AppDates.daysBetween(lease.endDate, start);
    if (gap > 1) {
      return 'Starts $gap days after the current term ends';
    }
    if (gap == 1) {
      return 'Starts the day after the current term ends';
    }
    if (gap == 0) {
      return 'Starts on the day the current term ends';
    }
    return 'Overlaps the current term by ${gap.abs()} days';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.timelapse_rounded, size: 18, color: tokens.brand),
          9.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                2.h.heightBox(),
                Text(
                  _timing,
                  maxLines: 2,
                  style: TextStyle(
                    color: tokens.mutedStrong,
                    fontSize: 11.sp,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The quick lengths for the term, each showing the day it lands on.
class _QuickDateRow extends StatelessWidget {
  const _QuickDateRow({
    required this.presets,
    required this.selectedMonths,
    required this.onSelected,
  });

  final List<_DatePreset> presets;
  final int selectedMonths;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var index = 0; index < presets.length; index++)
          _QuickDateChip(
            key: Key('renewal-length-$index'),
            preset: presets[index],
            selected: presets[index].months == selectedMonths,
            onTap: () {
              vibrateNow();
              onSelected(presets[index].value);
            },
          ),
      ],
    );
  }
}

class _QuickDateChip extends StatelessWidget {
  const _QuickDateChip({
    required this.preset,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final _DatePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      button: true,
      selected: selected,
      label: '${preset.label}, ${AppDates.format(preset.value)}',
      child: Material(
        color: selected ? tokens.brandTint : tokens.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? tokens.brand : tokens.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  preset.label,
                  style: TextStyle(
                    color: selected ? tokens.brand : tokens.mutedStrong,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                2.h.heightBox(),
                Text(
                  AppDates.formatShort(preset.value),
                  style: TextStyle(
                    color: selected ? tokens.brandDark : tokens.muted,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
