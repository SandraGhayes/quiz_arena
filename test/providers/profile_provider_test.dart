import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/providers/profile_provider.dart';
import 'package:quiz_arena/services/user_service.dart';

void main() {
  test('a previous session cannot replace the current profile', () async {
    final service = _ProfileReads();
    final provider = ProfileProvider(userService: service);
    addTearDown(provider.dispose);

    provider.setSession('first');
    provider.setSession('second');
    service.reads['second']!.complete(
      const UserProfile(
        uid: 'second',
        nickname: 'Second',
        nicknameLower: 'second',
      ),
    );
    await Future<void>.value();
    expect(provider.profile?.nickname, 'Second');

    service.reads['first']!.completeError(StateError('Old request failed'));
    await Future<void>.value();
    expect(provider.profile?.uid, 'second');
    expect(provider.errorMessage, isNull);

    provider.setSession(null);
    expect(provider.profile, isNull);
    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNull);
  });

  test(
    'permission errors and confirmed missing profiles are distinct',
    () async {
      final service = _ProfileReads();
      final provider = ProfileProvider(userService: service);
      addTearDown(provider.dispose);

      provider.setSession('player');
      service.reads['player']!.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await Future<void>.value();
      expect(provider.needsProfile, isFalse);
      expect(provider.errorMessage, contains('could not access'));

      final retry = provider.refresh();
      service.reads['player']!.complete(null);
      await retry;
      expect(provider.needsProfile, isTrue);
      expect(provider.errorMessage, isNull);
    },
  );
}

class _ProfileReads extends UserService {
  final reads = <String, Completer<UserProfile?>>{};

  @override
  Future<UserProfile?> getUser(String uid, {bool includeIncomplete = false}) {
    final result = Completer<UserProfile?>();
    reads[uid] = result;
    return result.future;
  }
}
