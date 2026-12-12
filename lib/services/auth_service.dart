import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  late final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> userChanges() async* {
    yield* _auth.userChanges();
  }

  Future<UserCredential> register({
    required String email,
    required String password,
  }) {
    return _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<UserCredential> login({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> loginAsGuest() {
    return _auth.signInAnonymously();
  }

  Future<UserCredential> upgradeGuestAccount({
    required String email,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null || !user.isAnonymous) {
      throw StateError('Only guest accounts can be upgraded.');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    return user.linkWithCredential(credential);
  }

  Future<void> logout() {
    return _auth.signOut();
  }

  Future<void> resetPassword({required String email}) {
    return _auth.sendPasswordResetEmail(email: email);
  }
}
