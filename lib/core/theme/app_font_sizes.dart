/// The app's font-size scale.
///
/// [defaultValue] is the typography the app was designed around: the factor is
/// always `size / defaultValue`, so at the default the scaling is exactly 1.0
/// and nothing changes. [min] is both the slider's lower bound and the hard
/// floor applied to every rendered text size. [max] is the slider's upper
/// bound, and the largest size [clamp] accepts.
abstract final class AppFontSizes {
  static const double min = 12;
  static const double max = 24;
  static const double defaultValue = 16;
  static const double step = 1;

  /// Number of 1sp steps between [min] and [max], for the slider divisions.
  static int get divisions => ((max - min) / step).round();

  static double clamp(double value) => value.clamp(min, max);

  static double factorFor(double value) => clamp(value) / defaultValue;
}
