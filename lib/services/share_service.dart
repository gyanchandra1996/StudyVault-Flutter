import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class ShareService {
  static const MethodChannel _channel = MethodChannel('com.studyvault.app/share');

  static Future<bool> shareFile(String filePath, {String? title, String? mimeType}) async {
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

  static Future<String?> saveImageToDownloads(Uint8List bytes, String fileName) async {
    try {
      if (Platform.isAndroid) {
        final saved = await _channel.invokeMethod<String>('saveImageToDownloads', {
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

  static Future<void> sharePdf(String filePath, {String? title}) async {
    await shareFile(filePath, title: title, mimeType: 'application/pdf');
  }
}
