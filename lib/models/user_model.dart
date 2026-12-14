import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/validators.dart';

class UserProfile {
  final String uid;
  final String nickname;
  final String? nicknameLower;
  final int totalPoints;
  final DateTime? createdAt;

  const UserProfile({
    required this.uid,
    required this.nickname,
    this.nicknameLower,
    this.totalPoints = 0,
    this.createdAt,
  });

  bool get isComplete =>
      nickname == nickname.trim() &&
      validateNickname(nickname) == null &&
      nicknameLower == nickname.toLowerCase();

  factory UserProfile.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String fallbackNickname = '',
  }) {
    final data = doc.data() ?? {};
    final nickname = data['nickname'];
    final nicknameLower = data['nicknameLower'];
    final totalPoints = data['totalPoints'];
    final createdAt = data['createdAt'];
    return UserProfile(
      uid: doc.id,
      nickname: nickname is String ? nickname : fallbackNickname,
      nicknameLower: nicknameLower is String ? nicknameLower : null,
      totalPoints: totalPoints is num && totalPoints.isFinite
          ? totalPoints.toInt()
          : 0,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }
}
