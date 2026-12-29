import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_font_sizes.dart';
import '../theme/app_status_colors.dart';
import '../theme/app_theme_tokens.dart';
import 'app_card.dart';

/// One step of an [AppStepProgress] row or an [AppProgressTimeline].
class AppProgressStep {
  const AppProgressStep({required this.title, this.subtitle});

  final String title;

  /// Optional supporting line, e.g. when the step happened.
  final String? subtitle;
}

/// Horizontal progress row: circle, connector, circle, connector.
///
/// Steps are laid out with [Flexible] rather than [Expanded] so a long label
/// shrinks and ellipsizes instead of pushing its neighbours off the screen, and
/// the connectors take whatever room is left. Every circle is the same fixed
/// size with its number centred, and the connector is aligned to the centre line
/// of the circles, so nothing drifts on a narrow phone.
class AppStepProgress extends StatelessWidget {
  const AppStepProgress({
    required this.steps,
    required this.currentIndex,
    this.circleSize = 30,
    super.key,
  });

  final List<AppProgressStep> steps;

  /// Index of the step the request has reached. Steps before it are done, the
  /// step itself is current, and everything after it is upcoming.
  ///
  /// A value past the last step finishes every step, and `-1` leaves every step
  /// upcoming, which is useful when an alternative terminal state applies.
  final int currentIndex;

  /// Fixed so every circle in the row is the same size.
  final double circleSize;

  @override
  Widget build(BuildContext context) {
    // A value past the last step means every step is finished, which is what a
    // completed request needs to render a fully filled ring of ticks.
    final resolvedIndex = currentIndex.clamp(-1, steps.length);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          Flexible(
            child: _StepColumn(
              step: steps[index],
              position: index,
              state: _progressStateFor(index, resolvedIndex),
              circleSize: circleSize,
            ),
          ),
          if (index < steps.length - 1)
            Expanded(
              child: _Connector(
                // The rail is drawn once the following step is reached.
                complete: index + 1 <= resolvedIndex,
                // Centres the line on the circles rather than on the label.
                offset: (circleSize - 2) / 2,
              ),
            ),
        ],
      ],
    );
  }
}

enum ProgressState { completed, current, upcoming }

/// Shared state rule for both progress layouts.
///
/// [resolvedIndex] is already clamped to the step range: a value past the last
/// step finishes every step, and `-1` leaves every step upcoming.
ProgressState _progressStateFor(int index, int resolvedIndex) {
  if (index < resolvedIndex) {
    return ProgressState.completed;
  }
  if (index == resolvedIndex) {
    return ProgressState.current;
  }
  return ProgressState.upcoming;
}

/// A terminal alternative to the happy path, such as a cancelled request.
///
/// Rendered by [AppProgressTimeline] as a neutral notice after the steps. The
/// label comes from the feature so the widget never owns request vocabulary.
class AppProgressTerminal {
  const AppProgressTerminal({required this.label, this.subtitle});

  final String label;

  /// Optional supporting line, e.g. when the terminal state happened.
  final String? subtitle;
}

/// Vertical progress timeline inside a card.
///
/// The visual language matches the maintenance request timeline: a numbered
/// circle on a rail for upcoming steps, a tinted ring and number for the
/// current step, a filled tick for completed steps, and an optional neutral
/// notice for a terminal alternative such as cancellation.
///
/// [currentIndex] follows the same contract as [AppStepProgress]: steps before
/// it are done, the step itself is current, everything after is upcoming,
/// `-1` leaves every step upcoming, and a value past the last step finishes all
/// of them.
class AppProgressTimeline extends StatelessWidget {
  const AppProgressTimeline({
    required this.steps,
    required this.currentIndex,
    this.title,
    this.terminal,
    super.key,
  });

  final List<AppProgressStep> steps;
  final int currentIndex;
  final String? title;
  final AppProgressTerminal? terminal;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty && terminal == null) {
      return const SizedBox.shrink();
    }
    final tokens = AppThemeTokens.of(context);
    final resolvedIndex = currentIndex.clamp(-1, steps.length);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: TextStyle(
                color: tokens.ink,
                fontWeight: FontWeight.w600,
                fontSize: 15.sp,
              ),
            ),
            16.h.heightBox(),
          ],
          for (var index = 0; index < steps.length; index++)
            _TimelineStepRow(
              position: index,
              step: steps[index],
              state: _progressStateFor(index, resolvedIndex),
              isLast: index == steps.length - 1,
            ),
          if (terminal != null) ...[
            14.h.heightBox(),
            _TimelineTerminal(terminal: terminal!),
          ],
        ],
      ),
    );
  }
}

/// One row of the vertical timeline: a circle on the left, the status label,
/// and the supporting line (usually a date and time) on the right.
class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.position,
    required this.step,
    required this.state,
    required this.isLast,
  });

  final int position;
  final AppProgressStep step;
  final ProgressState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final isDone = state == ProgressState.completed;
    final isCurrent = state == ProgressState.current;

    final background = isDone
        ? tokens.brand
        : isCurrent
        ? tokens.brandTint
        : tokens.surface;
    final foreground = isDone
        ? tokens.onBrand
        : isCurrent
        ? tokens.brand
        : tokens.mutedStrong;

    // State is spelled out for a screen reader as well as shown, so it never
    // depends on seeing the colour.
    final stateWord = switch (state) {
      ProgressState.completed => 'completed',
      ProgressState.current => 'current step',
      ProgressState.upcoming => 'not started',
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Semantics(
                  label:
                      '${isDone ? 'Done' : 'Step ${position + 1}'}, $stateWord',
                  child: Container(
                    key: Key('progress-step-$position'),
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDone || isCurrent
                            ? tokens.brand
                            : tokens.border,
                        width: isCurrent ? 2 : 1.4,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: isDone
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: tokens.onBrand,
                          )
                        : Text(
                            '${position + 1}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 14.sp,
                              height: 1,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isDone ? tokens.brand : tokens.border,
                        borderRadius: BorderRadius.circular(1.r),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          12.w.widthBox(),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 3, bottom: isLast ? 0 : 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      step.title,
                      style: TextStyle(
                        fontWeight: isDone || isCurrent
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: state == ProgressState.upcoming
                            ? tokens.muted
                            : tokens.ink,
                      ),
                    ),
                  ),
                  if (step.subtitle != null) ...[
                    12.w.widthBox(),
                    Flexible(
                      child: Text(
                        step.subtitle!,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: tokens.faint,
                          fontSize: 14.sp,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Neutral-tinted notice for a terminal alternative to the happy path.
class _TimelineTerminal extends StatelessWidget {
  const _TimelineTerminal({required this.terminal});

  final AppProgressTerminal terminal;

  @override
  Widget build(BuildContext context) {
    final color = AppStatusColors.labelOf(context, AppStatusTone.cancelled);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppStatusColors.tintOf(context, AppStatusTone.cancelled),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cancel_rounded, size: 18, color: color),
          10.w.widthBox(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    terminal.label,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (terminal.subtitle != null) ...[
                  12.w.widthBox(),
                  Flexible(
                    child: Text(
                      terminal.subtitle!,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: color.withValues(alpha: 0.8),
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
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

class _StepColumn extends StatelessWidget {
  const _StepColumn({
    required this.step,
    required this.position,
    required this.state,
    required this.circleSize,
  });

  final AppProgressStep step;
  final int position;
  final ProgressState state;
  final double circleSize;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepCircle(position: position, state: state, size: circleSize),
        7.h.heightBox(),
        // Bounded to two lines and ellipsized so neighbouring labels can never
        // overlap each other.
        Text(
          step.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: state == ProgressState.upcoming ? tokens.muted : tokens.ink,
            fontSize: 14.sp,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (step.subtitle != null) ...[
          2.h.heightBox(),
          Text(
            step.subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.faint,
              fontSize: 14.sp,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.complete, required this.offset});

  final bool complete;

  /// Distance from the top of the row to the middle of the circle, so the line
  /// sits on the same axis as the circles.
  final double offset;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(top: offset, right: 4, left: 4),
      child: Container(
        height: 2,
        decoration: BoxDecoration(
          color: complete ? tokens.brand : tokens.border,
          borderRadius: BorderRadius.circular(1.r),
        ),
      ),
    );
  }
}

class _StepCircle extends StatelessWidget {
  const _StepCircle({
    required this.position,
    required this.state,
    required this.size,
  });

  final int position;
  final ProgressState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final isDone = state == ProgressState.completed;
    final isCurrent = state == ProgressState.current;

    final background = isDone
        ? tokens.brand
        : isCurrent
        ? tokens.brandTint
        : tokens.surface;
    final foreground = isDone
        ? tokens.onBrand
        : isCurrent
        ? tokens.brand
        : tokens.mutedStrong;

    // State is spelled out for a screen reader as well as shown, so it never
    // depends on seeing the colour.
    final stateWord = switch (state) {
      ProgressState.completed => 'completed',
      ProgressState.current => 'current step',
      ProgressState.upcoming => 'not started',
    };

    return Semantics(
      label: '${isDone ? 'Done' : 'Step ${position + 1}'}, $stateWord',
      child: Container(
        key: Key('progress-step-$position'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: Border.all(
            color: isDone || isCurrent ? tokens.brand : tokens.border,
            width: isCurrent ? 2 : 1.4,
          ),
        ),
        // alignment centres the number or the tick in the circle exactly,
        // whatever the circle size is.
        alignment: Alignment.center,
        child: isDone
            ? Icon(
                Icons.check_rounded,
                size: size * 0.55,
                color: tokens.onBrand,
              )
            : Text(
                '${position + 1}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  // Never below the app's 12sp minimum.
                  fontSize: size * 0.38 < AppFontSizes.min
                      ? AppFontSizes.min
                      : size * 0.38,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
