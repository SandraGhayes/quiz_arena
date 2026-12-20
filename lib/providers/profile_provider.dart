import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../services/user_service.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider({UserService? userService})
    : userService = userService ?? UserService();

  final UserService userService;
  String? _uid;
  bool _isGuest = false;
  int _request = 0;
  UserProfile? profile;
  bool isLoading = false;
  bool isSaving = false;
  bool isUpdating = false;
  bool hasLoaded = false;
  String? errorMessage;
  String? updateErrorMessage;
  String? pendingNickname;

  bool get needsProfile =>
      pendingNickname != null || (hasLoaded && profile?.isComplete != true);

  void clearUpdateError() {
    if (updateErrorMessage == null) return;
    updateErrorMessage = null;
    notifyListeners();
  }

  void setSession(String? uid, {bool isGuest = false}) {
    if (uid == _uid) {
      _isGuest = isGuest;
      return;
    }
    clear();
    _uid = uid;
    _isGuest = isGuest;
    if (uid != null) unawaited(refresh());
  }

  void clear() {
    _request++;
    _uid = null;
    _isGuest = false;
    profile = null;
    hasLoaded = false;
    isLoading = false;
    isSaving = false;
    isUpdating = false;
    errorMessage = null;
    updateErrorMessage = null;
    pendingNickname = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    final uid = _uid;
    if (uid == null || isLoading || isSaving || isUpdating) return;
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
    if (uid == null || isSaving || isUpdating) return false;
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

  Future<bool> updateNickname(String nickname) async {
    if (isUpdating || isSaving) return false;
    final uid = _uid;
    if (uid == null ||
        profile?.uid != uid ||
        profile?.isComplete != true ||
        _isGuest) {
      updateErrorMessage = _isGuest
          ? 'Create an account to edit your profile.'
          : 'Please complete your profile first.';
      notifyListeners();
      return false;
    }

    final request = ++_request;
    isLoading = false;
    isUpdating = true;
    updateErrorMessage = null;
    notifyListeners();
    try {
      final updated = await userService.updateNickname(uid, nickname);
      if (request != _request) return false;
      profile = updated;
      return true;
    } catch (error) {
      if (request != _request) return false;
      updateErrorMessage =
          error is FirebaseException && error.code == 'permission-denied'
          ? 'Unable to update your profile.'
          : profileErrorMessage(
              error,
              'Something went wrong. Please try again.',
            );
      return false;
    } finally {
      if (request == _request) {
        isUpdating = false;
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
