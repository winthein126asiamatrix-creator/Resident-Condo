import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where a saved PDF ended up.
class PdfSaveResult {
  const PdfSaveResult({required this.fileName, required this.location});

  final String fileName;
  final String location;
}

/// Saves downloaded PDF bytes using the same platform conventions as the
/// payments receipt: Android writes to public Downloads through MediaStore,
/// every other platform uses the downloads/documents directory.
class PdfFileSaver {
  const PdfFileSaver();

  /// Shared with the payments receipt saver; the native side takes the file
  /// name and MIME type per call, so it is not receipt-specific.
  static const MethodChannel _storageChannel = MethodChannel(
    'com.asiamatrix.matrixcondo/receipts',
  );

  Future<PdfSaveResult> save({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw const FileSystemException('The PDF file is empty.');
    }
    final safeName = sanitizeFileName(fileName);
    if (Platform.isAndroid) {
      final saved = await _storageChannel.invokeMethod<String>(
        'savePdfToDownloads',
        <String, Object>{
          'bytes': bytes,
          'fileName': safeName,
          'mimeType': 'application/pdf',
        },
      );
      final location = saved?.trim() ?? '';
      if (location.isEmpty) {
        throw const FileSystemException('The PDF was not saved.');
      }
      return PdfSaveResult(fileName: safeName, location: location);
    }

    Directory? directory;
    try {
      directory = await getDownloadsDirectory();
    } catch (_) {
      // Not every platform exposes a Downloads folder.
    }
    directory ??= await getApplicationDocumentsDirectory();
    await directory.create(recursive: true);
    final file = File(p.join(directory.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    if (!await file.exists() || await file.length() != bytes.length) {
      throw const FileSystemException('The PDF was not fully written.');
    }
    return PdfSaveResult(fileName: safeName, location: file.path);
  }

  /// Keeps the server name but removes characters a file system rejects.
  static String sanitizeFileName(String value) {
    final trimmed = value.trim();
    final base = trimmed.isEmpty ? 'document.pdf' : trimmed;
    final cleaned = base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return cleaned.toLowerCase().endsWith('.pdf') ? cleaned : '$cleaned.pdf';
  }
}
