import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../utils/validators.dart';
import 'profile_provider.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    Stream<User?>? authStateChanges,
    AuthRepository? authRepository,
    UserService? userService,
  }) : _authRepository = authRepository ?? AuthRepository(),
       profileProvider = ProfileProvider(userService: userService) {
    _authSubscription = (authStateChanges ?? _authRepository.userChanges())
        .listen(
          (user) {
            currentUser = user;
            profileProvider.setSession(user?.uid);
            isInitializing = false;
            hasSessionError = false;
            notifyListeners();
          },
          onError: (Object error) {
            isInitializing = false;
            hasSessionError = true;
            profileProvider.clear();
            notifyListeners();
          },
        );
  }

  final AuthRepository _authRepository;
  final ProfileProvider profileProvider;
  late final StreamSubscription<User?> _authSubscription;
  User? currentUser;
  bool isInitializing = true;
  bool hasSessionError = false;
  bool isLoading = false;
  bool isRegistering = false;
  bool isUpgradingGuest = false;
  String? errorMessage;
  bool _disposed = false;

  bool get isGuest => currentUser?.isAnonymous ?? false;

  Future<bool> register({
    required String nickname,
    required String email,
    required String password,
  }) async {
    if (isLoading || currentUser != null) return false;

    isLoading = true;
    isRegistering = true;
    errorMessage = null;
    notifyListeners();

    try {
      final nicknameError = validateNickname(nickname);
      if (nicknameError != null) {
        errorMessage = nicknameError;
        return false;
      }
      if (await profileProvider.userService.isNicknameTaken(nickname)) {
        errorMessage = 'This nickname is already taken.';
        return false;
      }
      if (_disposed || currentUser != null) return false;
      final credential = await _authRepository.register(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (_disposed ||
          user == null ||
          (currentUser != null && currentUser?.uid != user.uid)) {
        return false;
      }
      currentUser = user;
      profileProvider.setSession(user.uid);
      return await profileProvider.save(nickname);
    } on FirebaseAuthException catch (error) {
      errorMessage = switch (error.code) {
        'email-already-in-use' => 'This email is already registered.',
        'invalid-email' => 'Please enter a valid email address.',
        'weak-password' => 'Please choose a stronger password.',
        'network-request-failed' => 'Please check your internet connection.',
        'operation-not-allowed' =>
          'Email registration is currently unavailable.',
        _ => 'Something went wrong. Please try again.',
      };
      return false;
    } catch (error) {
      errorMessage = profileErrorMessage(
        error,
        'Something went wrong. Please try again.',
      );
      return false;
    } finally {
      isLoading = false;
      isRegistering = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.login(email: email, password: password);
      return true;
    } on FirebaseAuthException catch (error) {
      errorMessage = switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Incorrect email or password.',
        'invalid-email' => 'Please enter a valid email address.',
        'user-disabled' => 'This account has been disabled.',
        'network-request-failed' => 'Please check your internet connection.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Something went wrong. Please try again.',
      };
      return false;
    } catch (_) {
      errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> loginAsGuest() async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    const defaultError = 'Unable to continue as guest. Please try again.';
    try {
      await _authRepository.loginAsGuest();
      return true;
    } on FirebaseAuthException catch (error) {
      errorMessage = switch (error.code) {
        'operation-not-allowed' => 'Guest mode is currently unavailable.',
        'network-request-failed' => 'Please check your internet connection.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => defaultError,
      };
      return false;
    } catch (_) {
      errorMessage = defaultError;
      return false;
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> upgradeGuestAccount({
    required String nickname,
    required String email,
    required String password,
  }) async {
    if (isLoading) return false;

    final guest = currentUser;
    if (guest == null || !guest.isAnonymous) {
      errorMessage = 'Only guest accounts can be upgraded.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    isUpgradingGuest = true;
    errorMessage = null;
    notifyListeners();

    const defaultError = 'Unable to upgrade your account. Please try again.';
    try {
      final nicknameError = validateNickname(nickname);
      if (nicknameError != null) {
        errorMessage = nicknameError;
        return false;
      }
      if (await profileProvider.userService.isNicknameTaken(
        nickname,
        forUid: guest.uid,
      )) {
        errorMessage = 'This nickname is already taken.';
        return false;
      }
      if (_disposed || currentUser?.uid != guest.uid || !isGuest) return false;
      final credential = await _authRepository.upgradeGuestAccount(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (_disposed || currentUser?.uid != guest.uid) return false;
      if (user == null || user.isAnonymous || user.uid != guest.uid) {
        errorMessage = defaultError;
        return false;
      }
      currentUser = user;
      return await profileProvider.save(nickname);
    } on FirebaseAuthException catch (error) {
      errorMessage = switch (error.code) {
        'email-already-in-use' =>
          'This email is already registered. Please use another email.',
        'credential-already-in-use' =>
          'This email is associated with another account.',
        'invalid-email' => 'Please enter a valid email address.',
        'weak-password' => 'Please choose a stronger password.',
        'network-request-failed' => 'Please check your internet connection.',
        'provider-already-linked' =>
          'This sign-in method is already linked to your account.',
        _ => defaultError,
      };
      return false;
    } catch (error) {
      errorMessage = profileErrorMessage(error, defaultError);
      return false;
    } finally {
      isLoading = false;
      isUpgradingGuest = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> logout() async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.logout();
      return true;
    } catch (_) {
      errorMessage = 'Could not log out. Please try again.';
      return false;
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> resetPassword({required String email}) async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.resetPassword(email: email);
      return true;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') return true;

      errorMessage = switch (error.code) {
        'invalid-email' => 'Please enter a valid email address.',
        'network-request-failed' => 'Please check your internet connection.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Something went wrong. Please try again.',
      };
      return false;
    } catch (_) {
      errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_authSubscription.cancel());
    profileProvider.dispose();
    super.dispose();
  }
}
