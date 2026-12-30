import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/dates.dart';
import '../platform/backup_folder.dart';
import 'backup.dart';
import 'database.dart';
import 'preferences_repository.dart';

/// Keeps a backup file per day in the user's folder, rewritten after changes.
class AutoBackup {
  AutoBackup(this._database, this._preferences, this._folder, {this.delay = const Duration(seconds: 5)});

  static const prefix = 'caloriq-auto-';
  static const keep = 7;

  final CaloriqDatabase _database;
  final PreferencesRepository _preferences;
  final BackupFolder _folder;
  final Duration delay;

  Timer? _timer;
  Future<void> _queue = Future.value();
  String? _seen;

  /// Backs up now, after every change, and when the app is left with a change still waiting.
  void start() {
    _preferences.addListener(_preferencesChanged);
    _seen = _state();
    AppLifecycleListener(
      onHide: () {
        if (_timer?.isActive ?? false) run();
      },
    );
    // Emits now and after every write to the database.
    _database.watch(() async => 0).listen((_) => _schedule());
  }

  /// What a backup takes from the preferences, and where it goes. The result of a backup is left out.
  String _state() => '${_preferences.export()} ${_preferences.value.backupFolder?.uri}';

  void _preferencesChanged() {
    final state = _state();
    if (state == _seen) return;
    _seen = state;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(delay, run);
  }

  /// One backup at a time.
  Future<void> run() {
    _timer?.cancel();
    return _queue = _queue.then((_) => _run());
  }

  Future<void> _run() async {
    final folder = _preferences.value.backupFolder;
    if (folder == null) return;
    try {
      final bytes = await createBackup(_database, _preferences.export());
      final now = DateTime.now();
      final name = '$prefix${LocalDate.fromDateTime(now)}.db';
      await _folder.write(folder.uri, name, bytes, prefix: prefix, keep: keep);
      await _preferences.setBackupResult(now);
    } on Exception catch (error) {
      debugPrint('Automatic backup failed: $error');
      await _preferences.setBackupResult(null);
    }
  }
}
