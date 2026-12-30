import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('caloriq/platform');

/// A folder the user chose, where the app may keep writing files. Android only.
class BackupFolder {
  const BackupFolder();

  bool get supported => defaultTargetPlatform == TargetPlatform.android;

  /// Null when the user cancels.
  Future<({String uri, String name})?> pick() async {
    final picked = await _channel.invokeMapMethod<String, String>('pickFolder');
    return picked == null ? null : (uri: picked['uri']!, name: picked['name']!);
  }

  /// Writes [name] into the folder, then deletes the oldest files starting with [prefix] beyond [keep].
  Future<void> write(String uri, String name, Uint8List bytes, {required String prefix, required int keep}) => _channel
      .invokeMethod('writeToFolder', {'uri': uri, 'name': name, 'bytes': bytes, 'prefix': prefix, 'keep': keep});
}
