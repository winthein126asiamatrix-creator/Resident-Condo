import 'dart:typed_data';

/// Client-side checks for authenticated PDF downloads (visitor pass, parking
/// receipt, payment receipt).
abstract final class PdfValidation {
  /// True when the bytes start with `%PDF` and the content type (when sent)
  /// describes a PDF.
  static bool isValid({
    required String? contentType,
    required Uint8List bytes,
  }) {
    if (bytes.length < 4) return false;
    final hasSignature =
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
    if (!hasSignature) return false;
    final type = (contentType ?? '').toLowerCase();
    return type.isEmpty || type.contains('pdf');
  }

  /// File name from a `Content-Disposition` header, or `<fallbackBase>.pdf`.
  ///
  /// Supports both `filename="..."` and the RFC 5987 `filename*=UTF-8''...`.
  static String fileNameFromContentDisposition(
    String? header, {
    required String fallbackBase,
  }) {
    final fallback = fallbackBase.trim().isEmpty
        ? 'document.pdf'
        : '${fallbackBase.trim()}.pdf';
    if (header == null || header.trim().isEmpty) return fallback;

    final extended = RegExp(
      r"filename\*\s*=\s*(?:UTF-8'')?([^;]+)",
      caseSensitive: false,
    ).firstMatch(header);
    if (extended != null) {
      final raw = extended.group(1)!.trim().replaceAll('"', '');
      try {
        final decoded = Uri.decodeComponent(raw);
        if (decoded.isNotEmpty) return decoded;
      } catch (_) {
        if (raw.isNotEmpty) return raw;
      }
    }

    final plain = RegExp(
      r'filename\s*=\s*"?([^";]+)"?',
      caseSensitive: false,
    ).firstMatch(header);
    final name = plain?.group(1)?.trim();
    if (name != null && name.isNotEmpty) return name;
    return fallback;
  }
}
