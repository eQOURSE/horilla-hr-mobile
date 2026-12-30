import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Native file helpers for saving, opening, and sharing downloaded PDFs.
abstract class PdfFileActions {
  const PdfFileActions();

  /// Writes [bytes] into the app's temporary cache directory under [fileName]
  /// and returns the absolute file path.
  Future<String> writeTempPdf({
    required Uint8List bytes,
    required String fileName,
  });

  /// Copies a cached PDF at [filePath] into the device's Downloads/Files area
  /// and returns a user-friendly location string (e.g. `Downloads/payslip.pdf`).
  Future<String> saveToDownloads({
    required String filePath,
    required String fileName,
  });

  /// Launches an installed PDF viewer if available. Returns `false` if no
  /// handler exists so the caller can fall back to the share sheet.
  Future<bool> openPdf({required String filePath});

  /// Opens the platform share sheet with the PDF at [filePath].
  Future<void> sharePdf({required String filePath, required String subject});
}

class MethodChannelPdfFileActions extends PdfFileActions {
  const MethodChannelPdfFileActions();

  static const _channel = MethodChannel('com.eqourse.work/files');

  @override
  Future<String> writeTempPdf({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final safeName = sanitizeDocumentFileName(
      fileName,
      defaultExtension: 'pdf',
    );
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<String> saveToDownloads({
    required String filePath,
    required String fileName,
  }) async {
    final safeName = sanitizeDocumentFileName(
      fileName,
      defaultExtension: 'pdf',
    );
    final location = await _channel.invokeMethod<String>('savePdf', {
      'filePath': filePath,
      'fileName': safeName,
    });
    return (location == null || location.trim().isEmpty)
        ? safeName
        : location.trim();
  }

  @override
  Future<bool> openPdf({required String filePath}) async {
    final opened = await _channel.invokeMethod<bool>('openPdf', {
      'filePath': filePath,
    });
    return opened ?? false;
  }

  @override
  Future<void> sharePdf({
    required String filePath,
    required String subject,
  }) async {
    await _channel.invokeMethod<Object?>('sharePdf', {
      'filePath': filePath,
      'subject': subject,
    });
  }
}

/// Ensures [raw] is a safe filename preserving `.pdf` or `.xlsx` extensions.
String sanitizeDocumentFileName(
  String raw, {
  String defaultExtension = 'pdf',
  String emptyFallback = 'report',
}) {
  final trimmed = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
  final collapsed = trimmed.replaceAll(RegExp(r'-{2,}'), '-');
  final clean = collapsed.replaceAll(RegExp(r'^-+|-+$'), '');
  final base = clean.isEmpty ? emptyFallback : clean;
  final lower = base.toLowerCase();
  if (lower.endsWith('.pdf') || lower.endsWith('.xlsx')) {
    return base;
  }
  return '$base.$defaultExtension';
}

/// Ensures [raw] is a safe `.pdf` filename across Android, iOS, and desktop.
String sanitizePdfFileName(String raw) => sanitizeDocumentFileName(
  raw,
  defaultExtension: 'pdf',
  emptyFallback: 'payslip',
);

final pdfFileActionsProvider = Provider<PdfFileActions>(
  (ref) => const MethodChannelPdfFileActions(),
);
