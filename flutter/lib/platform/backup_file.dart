import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

const _channel = MethodChannel('caloriq/platform');

/// Puts a backup where the user wants it: Android asks where to save it, iOS
/// shows the share menu ("Save to Files").
class BackupFile {
  const BackupFile();

  /// Opens the share menu, so a report can be sent by mail or chat.
  Future<void> share(String name, Uint8List bytes, String mimeType, {Rect? origin}) async {
    final file = await File('${Directory.systemTemp.path}/$name').writeAsBytes(bytes);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: mimeType)],
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      await file.delete();
    }
  }

  /// False when the user cancels. [origin] anchors the share menu on tablets.
  Future<bool> save(String name, Uint8List bytes, {Rect? origin}) async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _channel.invokeMethod<bool>('saveFile', {'name': name, 'bytes': bytes}) ?? false;
    }
    final file = await File('${Directory.systemTemp.path}/$name').writeAsBytes(bytes);
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          sharePositionOrigin: origin,
        ),
      );
      return result.status != ShareResultStatus.dismissed;
    } finally {
      await file.delete();
    }
  }
}
