import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class ShareService {
  static const MethodChannel _channel =
      MethodChannel('com.studyvault.app/share');

  static Future<bool> shareFile(String filePath,
      {String? title, String? mimeType}) async {
    try {
      final res = await _channel.invokeMethod('shareFile', {
        'path': filePath,
        'title': title ?? 'StudyVault Document',
        if (mimeType != null) 'mimeType': mimeType,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareText(String text, {String? title}) async {
    try {
      final res = await _channel.invokeMethod('shareText', {
        'text': text,
        'title': title ?? 'Share',
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> saveImageToDownloads(
      Uint8List bytes, String fileName) async {
    try {
      if (Platform.isAndroid) {
        final saved =
            await _channel.invokeMethod<String>('saveImageToDownloads', {
          'bytes': bytes,
          'fileName': fileName,
        });
        return saved;
      }
      final dir = await getApplicationDocumentsDirectory();
      final out = File('${dir.path}/$fileName');
      await out.writeAsBytes(bytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// Streams a backup file directly from disk to public `Documents/SmartDesk/<fileName>`
  /// without loading the entire archive into RAM (safe for 500 MB+ backups).
  /// Throws a descriptive exception on failure instead of swallowing errors.
  static Future<String?> saveBackupFileToPublicDocuments(
      String sourcePath, String fileName) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Backup file not found', sourcePath);
    }
    if (Platform.isAndroid) {
      return await _channel.invokeMethod<String>(
        'saveBackupFileToPublicDocuments',
        {
          'sourcePath': sourcePath,
          'fileName': fileName,
        },
      );
    }
    final dir = await getApplicationDocumentsDirectory();
    final smartDeskDir = Directory('${dir.path}/SmartDesk');
    if (!await smartDeskDir.exists()) {
      await smartDeskDir.create(recursive: true);
    }
    final destPath = '${smartDeskDir.path}/$fileName';
    await sourceFile.copy(destPath);
    return destPath;
  }

  /// Streams an existing backup archive from public `Documents/SmartDesk/<fileName>`
  /// directly to [destPath] without loading the entire file into RAM.
  static Future<({String path, int modifiedAtMs, String location})?>
      copyBackupFromPublicDocumentsToFile(
    String fileName,
    String destPath,
  ) async {
    try {
      if (Platform.isAndroid) {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'copyBackupFromPublicDocumentsToFile',
          {
            'fileName': fileName,
            'destPath': destPath,
          },
        );
        if (raw == null) return null;
        final path = raw['path'] as String?;
        if (path == null || path.isEmpty) return null;
        return (
          path: path,
          modifiedAtMs: (raw['modifiedAtMs'] as num?)?.toInt() ?? 0,
          location:
              (raw['location'] as String?) ?? 'Documents/SmartDesk/$fileName',
        );
      }
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/SmartDesk/$fileName');
      if (!await file.exists()) return null;
      await file.copy(destPath);
      return (
        path: destPath,
        modifiedAtMs: (await file.lastModified()).millisecondsSinceEpoch,
        location: file.path,
      );
    } catch (_) {
      return null;
    }
  }

  /// Writes a rolling backup archive to public `Documents/SmartDesk/<fileName>` on Android
  /// so it survives app uninstall and can be restored after reinstalling.
  static Future<String?> saveBackupToPublicDocuments(
      Uint8List bytes, String fileName) async {
    try {
      if (Platform.isAndroid) {
        return await _channel
            .invokeMethod<String>('saveBackupToPublicDocuments', {
          'bytes': bytes,
          'fileName': fileName,
        });
      }
      final dir = await getApplicationDocumentsDirectory();
      final smartDeskDir = Directory('${dir.path}/SmartDesk');
      if (!await smartDeskDir.exists()) {
        await smartDeskDir.create(recursive: true);
      }
      final out = File('${smartDeskDir.path}/$fileName');
      await out.writeAsBytes(bytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// Attempts to read an existing auto-backup archive from public `Documents/SmartDesk/<fileName>`.
  static Future<({Uint8List bytes, int modifiedAtMs, String location})?>
      readBackupFromPublicDocuments(
    String fileName,
  ) async {
    try {
      if (Platform.isAndroid) {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'readBackupFromPublicDocuments',
          {'fileName': fileName},
        );
        if (raw == null) return null;
        final bytes = raw['bytes'];
        if (bytes is! Uint8List || bytes.isEmpty) return null;
        return (
          bytes: bytes,
          modifiedAtMs: (raw['modifiedAtMs'] as num?)?.toInt() ?? 0,
          location:
              (raw['location'] as String?) ?? 'Documents/SmartDesk/$fileName',
        );
      }
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/SmartDesk/$fileName');
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return (
        bytes: bytes,
        modifiedAtMs: (await file.lastModified()).millisecondsSinceEpoch,
        location: file.path,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> sharePdf(String filePath, {String? title}) async {
    await shareFile(filePath, title: title, mimeType: 'application/pdf');
  }

  static Future<bool> sharePpt(String filePath, {String? title}) async {
    final lower = filePath.toLowerCase();
    final mime = lower.endsWith('.pptx')
        ? 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
        : 'application/vnd.ms-powerpoint';
    return shareFile(filePath, title: title ?? 'Presentation', mimeType: mime);
  }

  static Future<bool> shareDocument(String filePath, {String? title}) async {
    final lower = filePath.toLowerCase();
    String? mime;
    if (lower.endsWith('.pptx')) {
      mime =
          'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    } else if (lower.endsWith('.ppt')) {
      mime = 'application/vnd.ms-powerpoint';
    } else if (lower.endsWith('.pdf')) {
      mime = 'application/pdf';
    } else if (lower.endsWith('.docx')) {
      mime =
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    } else if (lower.endsWith('.doc')) {
      mime = 'application/msword';
    } else if (lower.endsWith('.xlsx')) {
      mime =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    } else if (lower.endsWith('.xls')) {
      mime = 'application/vnd.ms-excel';
    } else if (lower.endsWith('.csv')) {
      mime = 'text/csv';
    } else if (lower.endsWith('.txt') || lower.endsWith('.md')) {
      mime = 'text/plain';
    } else if (lower.endsWith('.m4a') || lower.endsWith('.aac')) {
      mime = 'audio/mp4';
    } else if (lower.endsWith('.mp3')) {
      mime = 'audio/mpeg';
    } else if (lower.endsWith('.wav')) {
      mime = 'audio/wav';
    }
    return shareFile(filePath, title: title, mimeType: mime);
  }
}
