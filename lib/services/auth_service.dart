import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  late final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> authStateChanges() async* {
    yield* _auth.authStateChanges();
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

  Future<void> logout() {
    return _auth.signOut();
  }

  Future<void> resetPassword({required String email}) {
    return _auth.sendPasswordResetEmail(email: email);
  }
}
