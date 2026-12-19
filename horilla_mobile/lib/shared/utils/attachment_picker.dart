import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Metadata for an image or PDF selected/captured by the user.
class PickedAttachment {
  const PickedAttachment({
    required this.path,
    required this.name,
    required this.sizeBytes,
    this.mimeType = 'application/octet-stream',
  });

  final String path;
  final String name;
  final int sizeBytes;
  final String mimeType;

  bool get isPdf =>
      mimeType.toLowerCase().contains('pdf') ||
      name.toLowerCase().endsWith('.pdf');

  String get formattedSize {
    if (sizeBytes <= 0) return 'Ready';
    if (sizeBytes < 1024) return '$sizeBytes B';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.round()} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  static PickedAttachment? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = raw['path'];
    final name = raw['name'];
    if (path is! String || path.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    final size = raw['size'] is int
        ? raw['size'] as int
        : (raw['size'] is num ? (raw['size'] as num).toInt() : 0);
    final mime = raw['mimeType'] is String
        ? raw['mimeType'] as String
        : 'application/octet-stream';
    return PickedAttachment(
      path: path,
      name: name,
      sizeBytes: size,
      mimeType: mime,
    );
  }
}

/// Platform bridge for picking a document/image or capturing a receipt photo.
abstract class AttachmentPicker {
  const AttachmentPicker();

  Future<PickedAttachment?> pickFile({bool allowPdf = true});

  Future<PickedAttachment?> capturePhoto();
}

class MethodChannelAttachmentPicker extends AttachmentPicker {
  const MethodChannelAttachmentPicker();

  static const _channel = MethodChannel('com.eqourse.work/files');

  @override
  Future<PickedAttachment?> pickFile({bool allowPdf = true}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'pickAttachment',
      {'allowPdf': allowPdf},
    );
    return PickedAttachment.fromMap(result);
  }

  @override
  Future<PickedAttachment?> capturePhoto() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'capturePhoto',
    );
    return PickedAttachment.fromMap(result);
  }
}

final attachmentPickerProvider = Provider<AttachmentPicker>(
  (ref) => const MethodChannelAttachmentPicker(),
);
