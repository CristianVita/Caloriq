import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

const _channel = MethodChannel('caloriq/platform');

/// Hands a question, and possibly a photo, to the user's own Claude app. The
/// question is also copied, in case the app keeps only the picture.
///
/// Android opens the Claude app directly. iOS cannot address one app, so it
/// shows the share menu, where the user picks Claude.
class ClaudeApp {
  const ClaudeApp();

  bool get opensDirectly => defaultTargetPlatform == TargetPlatform.android;

  /// False when the Claude app is not installed (known only on Android).
  /// [origin] anchors the share menu on tablets.
  Future<bool> send(String prompt, {Uint8List? photo, Rect? origin}) async {
    await Clipboard.setData(ClipboardData(text: prompt));
    if (opensDirectly) {
      return await _channel.invokeMethod<bool>('sendToClaude', {'text': prompt, 'photo': photo}) ?? false;
    }
    final files = photo == null ? null : [XFile((await _photoFile.writeAsBytes(photo)).path, mimeType: 'image/jpeg')];
    await SharePlus.instance.share(ShareParams(text: prompt, files: files, sharePositionOrigin: origin));
    return true;
  }

  Future<void> deletePhoto() async {
    if (opensDirectly) {
      await _channel.invokeMethod<void>('deletePhoto');
    } else if (await _photoFile.exists()) {
      await _photoFile.delete();
    }
  }

  static File get _photoFile => File('${Directory.systemTemp.path}/meal.jpg');
}

/// The app's page in the Android settings, where a refused permission can be given.
Future<void> openAppSettings() => _channel.invokeMethod<void>('openSettings');
