import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserProfile {
  final String uid;
  final String nickname;

  UserProfile({required this.uid, required this.nickname});
}

class UserService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? get currentUid => _auth.currentUser?.uid;

  Future<UserProfile?> getUser(String uid) async {
    DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection('users').doc(uid).get();
    String? nickname = doc.data()?['nickname'] as String?;
    if (!doc.exists || nickname == null) {
      return null;
    }
    return UserProfile(uid: doc.id, nickname: nickname);
  }

  Future<bool> isNicknameTaken(String nickname) async {
    DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection('nicknames')
        .doc(nickname.trim().toLowerCase())
        .get();
    return doc.exists;
  }

  Future<void> createUser(String uid, String nickname) {
    String name = nickname.trim();
    WriteBatch batch = _db.batch();
    batch.set(_db.collection('nicknames').doc(name.toLowerCase()), {
      'uid': uid,
    });
    batch.set(_db.collection('users').doc(uid), {
      'nickname': name,
      'nicknameLower': name.toLowerCase(),
      'totalPoints': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  Future<UserProfile?> findByNickname(String nickname) async {
    QuerySnapshot<Map<String, dynamic>> result = await _db
        .collection('users')
        .where('nicknameLower', isEqualTo: nickname.trim().toLowerCase())
        .limit(1)
        .get();
    if (result.docs.isEmpty) {
      return null;
    }
    QueryDocumentSnapshot<Map<String, dynamic>> doc = result.docs.first;
    return UserProfile(
      uid: doc.id,
      nickname: (doc.data()['nickname'] ?? nickname) as String,
    );
  }
}
