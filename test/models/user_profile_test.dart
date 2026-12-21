import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/user_model.dart';

void main() {
  test('reads a complete profile from a Firestore document', () async {
    final store = FakeFirebaseFirestore();
    final document = store.collection('users').doc('player');
    final createdAt = DateTime.utc(2026, 12, 10);
    await document.set({
      'nickname': 'QuizPlayer',
      'nicknameLower': 'quizplayer',
      'totalPoints': 125,
      'createdAt': Timestamp.fromDate(createdAt),
    });

    final profile = UserProfile.fromDoc(await document.get());

    expect(profile.uid, 'player');
    expect(profile.nickname, 'QuizPlayer');
    expect(profile.totalPoints, 125);
    expect(profile.createdAt?.toUtc(), createdAt);
    expect(profile.isComplete, isTrue);
  });

  test('uses safe defaults for malformed profile fields', () async {
    final store = FakeFirebaseFirestore();
    final document = store.collection('users').doc('legacy');
    await document.set({
      'nickname': 42,
      'nicknameLower': false,
      'totalPoints': '125',
      'createdAt': '2026-12-10',
    });

    final profile = UserProfile.fromDoc(
      await document.get(),
      fallbackNickname: 'LegacyPlayer',
    );

    expect(profile.nickname, 'LegacyPlayer');
    expect(profile.nicknameLower, isNull);
    expect(profile.totalPoints, 0);
    expect(profile.createdAt, isNull);
    expect(profile.isComplete, isFalse);
  });

  test('requires the stored lowercase nickname to match', () {
    const profile = UserProfile(
      uid: 'player',
      nickname: 'QuizPlayer',
      nicknameLower: 'otherplayer',
    );

    expect(profile.isComplete, isFalse);
  });
}
