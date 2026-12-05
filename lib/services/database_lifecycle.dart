import 'package:flutter/widgets.dart';

class DatabaseLifecycle {
  final Future<void> Function() _closeDatabase;
  AppLifecycleListener? _listener;

  DatabaseLifecycle(this._closeDatabase);

  void start() {
    _listener ??= AppLifecycleListener(onStateChange: handleState);
  }

  Future<void> handleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      await _closeDatabase();
    }
  }

  void dispose() {
    _listener?.dispose();
    _listener = null;
  }
}
