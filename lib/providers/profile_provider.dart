import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/user_service.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider({UserService? userService})
    : userService = userService ?? UserService();

  final UserService userService;
  String? _uid;
  int _request = 0;
  UserProfile? profile;
  bool isLoading = false;
  bool isSaving = false;
  bool hasLoaded = false;
  String? errorMessage;
  String? pendingNickname;

  bool get needsProfile =>
      pendingNickname != null || (hasLoaded && profile?.isComplete != true);

  void setSession(String? uid) {
    if (uid == _uid) return;
    clear();
    _uid = uid;
    if (uid != null) unawaited(refresh());
  }

  void clear() {
    _request++;
    _uid = null;
    profile = null;
    hasLoaded = false;
    isLoading = false;
    isSaving = false;
    errorMessage = null;
    pendingNickname = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    final uid = _uid;
    if (uid == null || isLoading || isSaving) return;
    final request = ++_request;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final loaded = await userService.getUser(uid, includeIncomplete: true);
      if (request != _request) return;
      profile = loaded;
      hasLoaded = true;
    } catch (error) {
      if (request != _request) return;
      errorMessage = profileErrorMessage(
        error,
        'Could not load your profile. Please try again.',
      );
    } finally {
      if (request == _request) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> save(String nickname) async {
    final uid = _uid;
    if (uid == null || isSaving) return false;
    final request = ++_request;
    isLoading = false;
    isSaving = true;
    errorMessage = null;
    pendingNickname = nickname;
    notifyListeners();
    try {
      await userService.createUser(uid, nickname);
      if (request != _request) return false;
      final saved = await userService.getUser(uid, includeIncomplete: true);
      if (request != _request) return false;
      if (saved?.isComplete != true) {
        throw const ProfileException(
          'Your profile could not be confirmed. Please try again.',
        );
      }
      profile = saved;
      hasLoaded = true;
      pendingNickname = null;
      return true;
    } catch (error) {
      if (request != _request) return false;
      errorMessage = profileErrorMessage(
        error,
        'Could not save your profile. Please try again.',
      );
      return false;
    } finally {
      if (request == _request) {
        isSaving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _request++;
    super.dispose();
  }
}
