import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_spacing.dart';

import '../theme/app_theme_tokens.dart';

import 'offline_banner.dart';

/// The custom app bar shared by the detail and form screens.
///
/// It deliberately replaces the default Material [AppBar]: it is safe area
/// aware, keeps the same top spacing as the SafeArea based screens, carries an
/// optional helper line under the title and separates itself from the content
/// with a hairline. Living in `core/widgets` means the screens cannot drift
/// apart.
class AppDetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppDetailAppBar({
    required this.title,
    this.subtitle,
    this.onBack,
    this.leading,
    this.actions = const [],
    this.showBackButton = true,
    super.key,
  });

  final String title;

  /// Short helper line under the title. Optional: screens that never used one
  /// keep the same single line bar.
  final String? subtitle;

  /// Defaults to popping the current route, so a screen can pass its own
  /// navigation call when it needs to do more than that.
  final VoidCallback? onBack;

  /// Replaces the back button, for a screen that opens with something else
  /// (a menu, a logo). Ignored when [showBackButton] is false.
  final Widget? leading;

  /// Trailing actions, such as a refresh or overflow button. They are laid out
  /// from the trailing edge, each with a comfortable touch target.
  final List<Widget> actions;

  /// Set to false for a screen that is the root of a tab and has nothing to go
  /// back to.
  final bool showBackButton;

  /// Height of the bar itself, excluding the status bar and the top spacing.
  static const _barHeight = 70.0;

  /// Height of the row inside the bar. Fixed so trailing actions cannot make
  /// one screen's bar taller than another's.
  static const _contentHeight = 42.0;

  /// How much extra the bar takes while the offline banner is showing.
  ///
  /// Deliberately reserved whether or not the banner is visible, because of how
  /// a [Scaffold] treats this figure:
  ///
  /// * It caps the app bar with a `ConstrainedBox(maxHeight: preferredSizeâ€¦)`,
  ///   and that cap is read in `Scaffold.build` from the widget as handed to
  ///   the route â€” so it only follows a rebuild of the screen, never the banner
  ///   appearing or disappearing inside.
  /// * It does *not* position the body. That comes from the app bar's measured
  ///   height.
  ///
  /// If the figure reserved less than the banner takes, growing the banner
  /// would overflow the cap; if it shrank when the banner went away, the body
  /// would keep its offline offset once the cap was stale. Reserving the
  /// constant lets the bar itself shrink and grow around the banner while the
  /// cap always has room, so the body ends up exactly where it belongs.
  @override
  Size get preferredSize => Size.fromHeight(
    _barHeight + _topInset + AppSpacing.pageTop + OfflineBanner.height,
  );

  /// The status bar inset, read from the implicit view because a
  /// [PreferredSizeWidget] has no [BuildContext] of its own.
  double get _topInset =>
      WidgetsBinding.instance.platformDispatcher.implicitView?.padding.top ?? 0;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return PreferredSize(
      preferredSize: preferredSize,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              color: tokens.canvas,
              border: Border(bottom: BorderSide(color: tokens.border)),
            ),
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + AppSpacing.pageTop,
              20,
              14,
            ),
            // Fixed height so a screen with trailing actions ends up with exactly
            // the same bar as a screen without them.
            child: SizedBox(
              height: _contentHeight,
              // The bar has a fixed height, so text scaling is clamped here:
              // at very large accessibility scales the title and subtitle
              // would otherwise overflow the bar on every screen.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Row(
                  children: [
                    if (showBackButton)
                      leading ?? _AppBarBackButton(onBack: onBack)
                    else
                      ?leading,
                    12.w.widthBox(),
                    // Single lines with ellipsis so a narrow phone or a large text
                    // scale can never push the toolbar out of its bounds.
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.ink,
                              fontSize: 18.sp,
                              // Tight single-line boxes: .sp scales with the
                              // device while the row height below stays fixed,
                              // so a generous line height overflows the bar.
                              height: 1.1,
                              letterSpacing: -0.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (subtitle != null) ...[
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.muted,
                                fontSize: 12.5.sp,
                                height: 1.1,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    for (final action in actions)
                      Padding(padding: EdgeInsets.only(left: 4), child: action),
                  ],
                ),
              ),
            ),
          ),
          // Below the bar's hairline, above the body. Renders nothing while
          // online, so the bar is exactly the height it has always been.
          OfflineBannerSlot(),
        ],
      ),
    );
  }
}

class _AppBarBackButton extends StatelessWidget {
  const _AppBarBackButton({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14.r),
        side: BorderSide(color: tokens.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: 'Back',
        child: InkWell(
          onTap: onBack != null
              ? () {
                  vibrateNow();
                  onBack!();
                }
              : () {
                  vibrateNow();
                  Navigator.of(context).maybePop();
                },
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(Icons.arrow_back_rounded, size: 20),
          ),
        ),
      ),
    );
  }
}
