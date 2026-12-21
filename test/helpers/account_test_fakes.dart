import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/services/auth_service.dart';
import 'package:quiz_arena/services/user_service.dart';

AuthViewModel signedOutAuth() =>
    AuthViewModel(authStateChanges: Stream<User?>.value(null));

final savedTestProfile = UserProfile(
  uid: 'test-player',
  nickname: 'QuizMaster',
  nicknameLower: 'quizmaster',
  totalPoints: 1250,
  createdAt: DateTime(2026, 12, 10),
);

class TestAccountUser extends Fake implements User {
  TestAccountUser({this.isAnonymous = false, String? email})
    : email = isAnonymous ? null : email ?? 'player@example.com';

  @override
  final String uid = 'test-player';

  @override
  final bool isAnonymous;

  @override
  final String? email;
}

class TestAccountCredential extends Fake implements UserCredential {
  TestAccountCredential([this.user]);

  @override
  final User? user;
}

class TestSessionRepository extends AuthRepository {
  TestSessionRepository(this.sessions);

  final StreamController<User?> sessions;
  Completer<UserCredential> guestResult = Completer<UserCredential>();
  Completer<UserCredential> upgradeResult = Completer<UserCredential>();
  Completer<void> logoutResult = Completer<void>();
  int guestLoginCalls = 0;
  int upgradeCalls = 0;
  int logoutCalls = 0;
  int registerCalls = 0;

  @override
  Future<UserCredential> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    final user = TestAccountUser(email: email);
    sessions.add(user);
    return TestAccountCredential(user);
  }

  @override
  Future<UserCredential> loginAsGuest() {
    guestLoginCalls++;
    return guestResult.future;
  }

  @override
  Future<UserCredential> upgradeGuestAccount({
    required String email,
    required String password,
  }) {
    upgradeCalls++;
    return upgradeResult.future;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    await logoutResult.future;
    sessions.add(null);
  }
}

class TestAccountUserService extends UserService {
  TestAccountUserService(this.profile);

  UserProfile? profile;
  Object? saveError;
  Completer<void>? updatePending;
  int updateCalls = 0;

  @override
  Future<UserProfile?> getUser(
    String uid, {
    bool includeIncomplete = false,
  }) async => profile;

  @override
  Future<bool> isNicknameTaken(String nickname, {String? forUid}) async =>
      false;

  @override
  Future<void> createUser(String uid, String nickname) async {
    if (saveError case final error?) throw error;
    profile = UserProfile(
      uid: uid,
      nickname: nickname,
      nicknameLower: nickname.toLowerCase(),
    );
  }

  @override
  Future<UserProfile> updateNickname(String uid, String nickname) async {
    updateCalls++;
    if (saveError case final error?) throw error;
    await updatePending?.future;
    return profile = UserProfile(
      uid: uid,
      nickname: nickname,
      nicknameLower: nickname.toLowerCase(),
      createdAt: profile?.createdAt,
      totalPoints: profile?.totalPoints ?? 0,
    );
  }
}
