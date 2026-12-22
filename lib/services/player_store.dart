import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../models/user_model.dart';

class LocalPlayer {
  final String uid;
  final String nickname;
  final bool isGuest;
  final int totalPoints;

  const LocalPlayer({
    required this.uid,
    required this.nickname,
    required this.isGuest,
    required this.totalPoints,
  });

  @override
  bool operator ==(Object other) {
    return other is LocalPlayer &&
        other.uid == uid &&
        other.nickname == nickname &&
        other.isGuest == isGuest &&
        other.totalPoints == totalPoints;
  }

  @override
  int get hashCode => Object.hash(uid, nickname, isGuest, totalPoints);
}

class PlayerStore {
  static const String guestNickname = 'Guest';

  final Future<Database> Function() _database;

  PlayerStore(this._database);

  static LocalPlayer? playerFor({
    required String uid,
    required bool isGuest,
    UserProfile? profile,
  }) {
    if (isGuest) {
      return LocalPlayer(
        uid: uid,
        nickname: guestNickname,
        isGuest: true,
        totalPoints: 0,
      );
    }
    if (profile == null || profile.uid != uid || !profile.isComplete) {
      return null;
    }
    return LocalPlayer(
      uid: uid,
      nickname: profile.nickname,
      isGuest: false,
      totalPoints: profile.totalPoints,
    );
  }

  Future<void> save(LocalPlayer player) async {
    Database db = await _database();
    await db.rawInsert(
      'INSERT INTO players (uid, nickname, is_guest, total_points) '
      'VALUES (?, ?, ?, ?) '
      'ON CONFLICT(uid) DO UPDATE SET '
      'nickname = excluded.nickname, '
      'is_guest = excluded.is_guest, '
      'total_points = excluded.total_points',
      [player.uid, player.nickname, player.isGuest ? 1 : 0, player.totalPoints],
    );
  }

  Future<LocalPlayer?> get(String uid) async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.query(
      'players',
      where: 'uid = ?',
      whereArgs: [uid],
    );
    if (rows.isEmpty) {
      return null;
    }
    Map<String, Object?> row = rows.single;
    return LocalPlayer(
      uid: row['uid'] as String,
      nickname: row['nickname'] as String,
      isGuest: row['is_guest'] == 1,
      totalPoints: row['total_points'] as int,
    );
  }
}

class LocalPlayerRecorder {
  LocalPlayerRecorder({
    required this._store,
    required this._changes,
    required this._currentPlayer,
  });

  final PlayerStore _store;
  final Listenable _changes;
  final LocalPlayer? Function() _currentPlayer;
  LocalPlayer? _lastSaved;
  bool _started = false;

  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _changes.addListener(record);
    record();
  }

  Future<void> record() async {
    LocalPlayer? player = _currentPlayer();
    if (player == null || player == _lastSaved) {
      return;
    }
    _lastSaved = player;
    try {
      await _store.save(player);
    } catch (e) {
      debugPrint('Could not save the player on this phone: $e');
      if (_lastSaved == player) {
        _lastSaved = null;
      }
    }
  }

  void dispose() {
    if (_started) {
      _changes.removeListener(record);
      _started = false;
    }
  }
}
