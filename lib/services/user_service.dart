import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';
import '../utils/validators.dart';

export '../models/user_model.dart' show UserProfile;

class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;
}

String profileErrorMessage(Object error, String fallback) {
  if (error is ProfileException) return error.message;
  if (error is! FirebaseException) return fallback;
  return switch (error.code) {
    'permission-denied' || 'unauthenticated' =>
      'Your account could not access the profile. Try again or log in again.',
    'unavailable' || 'network-request-failed' || 'deadline-exceeded' =>
      'Please check your internet connection and try again.',
    'aborted' => 'The profile could not be saved. Please try again.',
    _ => fallback,
  };
}

class UserService {
  late final FirebaseAuth _auth = FirebaseAuth.instance;
  late final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? get currentUid => _auth.currentUser?.uid;

  Future<UserProfile?> getUser(
    String uid, {
    bool includeIncomplete = false,
  }) async {
    final ref = _db.collection('users').doc(uid);
    final doc = includeIncomplete ? await _getProfileDoc(ref) : await ref.get();
    if (!doc.exists) return null;
    final profile = UserProfile.fromDoc(doc);
    return includeIncomplete || profile.nickname.isNotEmpty ? profile : null;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getProfileDoc(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get(const GetOptions(source: Source.server));
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
        rethrow;
      }
      try {
        final cached = await ref.get(const GetOptions(source: Source.cache));
        if (cached.exists && UserProfile.fromDoc(cached).isComplete) {
          return cached;
        }
      } on FirebaseException {
        throw error;
      }
      rethrow;
    }
  }

  Future<bool> isNicknameTaken(String nickname, {String? forUid}) async {
    final doc = await _db
        .collection('nicknames')
        .doc(nickname.trim().toLowerCase())
        .get(const GetOptions(source: Source.server));
    return doc.exists && (forUid == null || doc.data()?['uid'] != forUid);
  }

  Future<void> createUser(String uid, String nickname) async {
    final name = nickname.trim();
    final error = validateNickname(name);
    if (error != null) throw ProfileException(error);

    final normalized = name.toLowerCase();
    final nicknames = _db.collection('nicknames');
    final reservationRef = nicknames.doc(normalized);
    final userRef = _db.collection('users').doc(uid);
    await _db.runTransaction((transaction) async {
      final reservation = await transaction.get(reservationRef);
      final user = await transaction.get(userRef);
      if (reservation.exists && reservation.data()?['uid'] != uid) {
        throw const ProfileException('This nickname is already taken.');
      }

      final profile = user.exists ? UserProfile.fromDoc(user) : null;
      final oldNames = {
        profile?.nicknameLower,
        profile?.nickname.toLowerCase(),
      };
      for (final oldName in oldNames) {
        if (oldName == null ||
            oldName == normalized ||
            oldName != oldName.trim() ||
            validateNickname(oldName) != null) {
          continue;
        }
        final oldReservation = await transaction.get(nicknames.doc(oldName));
        if (oldReservation.data()?['uid'] == uid) {
          throw const ProfileException(
            'Use the nickname already reserved for this account.',
          );
        }
      }

      if (!reservation.exists) {
        transaction.set(reservationRef, {'uid': uid});
      }
      if (profile == null) {
        transaction.set(userRef, {
          'nickname': name,
          'nicknameLower': normalized,
          'totalPoints': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else if (!profile.isComplete || profile.nicknameLower != normalized) {
        transaction.update(userRef, {
          'nickname': name,
          'nicknameLower': normalized,
        });
      }
    });
  }

  Future<UserProfile?> findByNickname(String nickname) async {
    final result = await _db
        .collection('users')
        .where('nicknameLower', isEqualTo: nickname.trim().toLowerCase())
        .limit(1)
        .get();
    return result.docs.isEmpty
        ? null
        : UserProfile.fromDoc(result.docs.first, fallbackNickname: nickname);
  }
}
