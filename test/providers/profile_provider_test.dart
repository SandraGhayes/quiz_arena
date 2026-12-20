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

  test(
    'guest edits and repeated or stale rename requests are ignored',
    () async {
      final service = _ProfileReads();
      final provider = ProfileProvider(userService: service);
      addTearDown(provider.dispose);
      const first = UserProfile(
        uid: 'first',
        nickname: 'First',
        nicknameLower: 'first',
      );
      const second = UserProfile(
        uid: 'second',
        nickname: 'Second',
        nicknameLower: 'second',
      );

      provider.setSession('first', isGuest: true);
      service.reads['first']!.complete(first);
      await Future<void>.value();
      expect(await provider.updateNickname('Updated'), isFalse);
      expect(
        provider.updateErrorMessage,
        'Create an account to edit your profile.',
      );
      expect(service.updateCalls, 0);

      provider.setSession('first');
      final pending = provider.updateNickname('Updated');
      expect(provider.isUpdating, isTrue);
      expect(await provider.updateNickname('Again'), isFalse);
      expect(service.updateCalls, 1);

      provider.setSession('second');
      service.reads['second']!.complete(second);
      await Future<void>.value();
      service.update.complete(
        const UserProfile(
          uid: 'first',
          nickname: 'Updated',
          nicknameLower: 'updated',
        ),
      );
      expect(await pending, isFalse);
      expect(provider.profile, same(second));
      expect(provider.isUpdating, isFalse);
      expect(provider.updateErrorMessage, isNull);
    },
  );
}

class _ProfileReads extends UserService {
  final reads = <String, Completer<UserProfile?>>{};
  final update = Completer<UserProfile>();
  int updateCalls = 0;

  @override
  Future<UserProfile?> getUser(String uid, {bool includeIncomplete = false}) {
    final result = Completer<UserProfile?>();
    reads[uid] = result;
    return result.future;
  }

  @override
  Future<UserProfile> updateNickname(String uid, String nickname) {
    updateCalls++;
    return update.future;
  }
}
