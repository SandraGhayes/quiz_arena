import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/pending_score_store.dart';
import '../../services/score_sync.dart';
import 'edit_profile_screen.dart';
import 'sign_up.dart';
import '../../theme/app_spacing.dart';

class ProfileScreen extends StatefulWidget {
  /// Sent when the player comes back to this tab.
  final Listenable? reload;

  const ProfileScreen({super.key, this.reload});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int? _pendingPoints;

  /// The total to show while saved games are being uploaded, so it doesn't
  /// drop to the old server total in between.
  int? _uploadingTotal;
  String? _pointsError;
  Future<void>? _refreshing;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_refreshProfile);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshProfile();
    });
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_refreshProfile);
    super.dispose();
  }

  Future<void> _refreshProfile() {
    return _refreshing ??= _loadProfile().whenComplete(() {
      _refreshing = null;
    });
  }

  Future<void> _loadProfile() async {
    final auth = context.read<AuthViewModel>();
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    final profile = context.read<ProfileProvider>();
    final store = Provider.of<PendingScoreStore?>(context, listen: false);
    final sync = Provider.of<ScoreSync?>(context, listen: false);
    try {
      if (store != null) {
        final pendingPoints = await store.pendingPoints(uid);
        if (!mounted || auth.currentUser?.uid != uid) return;
        setState(() {
          _pendingPoints = pendingPoints;
          _pointsError = null;
        });

        if (!auth.isGuest && pendingPoints > 0 && sync != null) {
          final player = profile.profile;
          if (player != null) {
            setState(
              () => _uploadingTotal = player.totalPoints + pendingPoints,
            );
          }
          await sync.syncNow();
          if (!mounted || auth.currentUser?.uid != uid) return;
          final remainingPoints = await store.pendingPoints(uid);
          if (!mounted || auth.currentUser?.uid != uid) return;
          setState(() => _pendingPoints = remainingPoints);
        }
      }
    } catch (_) {
      if (mounted && auth.currentUser?.uid == uid) {
        setState(
          () => _pointsError = 'Could not read points saved on this device.',
        );
      }
    } finally {
      if (mounted && auth.currentUser?.uid == uid) await profile.refresh();
      if (mounted) setState(() => _uploadingTotal = null);
    }
  }

  Future<void> _editProfile(
    BuildContext context,
    String nickname,
    String email,
  ) async {
    final profile = context.read<ProfileProvider>();
    profile.clearUpdateError();
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditProfileScreen(nickname: nickname, email: email),
      ),
    );
    if (!context.mounted || updated != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully.')),
    );
  }

  Future<void> _openGuestUpgrade(BuildContext context) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => const SignUpScreen(isGuestUpgrade: true),
      ),
    );
    if (!context.mounted || created != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account created successfully.')),
    );
    await _refreshing;
    if (mounted) await _refreshProfile();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final auth = context.read<AuthViewModel>();
    if (auth.isLoading) return;

    final isGuest = auth.isGuest;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(
          isGuest
              ? 'You will lose access to your guest progress if you log out. Create an account to keep your progress.'
              : 'Do you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          if (isGuest) ...[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'logout'),
              child: const Text('Logout'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'create-account'),
              child: const Text('Create Account'),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'logout'),
              child: const Text('Logout'),
            ),
        ],
      ),
    );

    if (!context.mounted || auth.isLoading) return;

    if (action == 'create-account') {
      await _openGuestUpgrade(context);
      return;
    }
    if (action != 'logout') return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final success = await auth.logout();
    if (!context.mounted || success) return;

    final message = auth.errorMessage;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final profile = context.watch<ProfileProvider>();
    final player = profile.profile;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final message = profile.errorMessage;
    final isGuest = auth.isGuest;
    int? totalPoints = _uploadingTotal ?? player?.totalPoints;
    if (isGuest && _pendingPoints != null) {
      totalPoints = (totalPoints ?? 0) + _pendingPoints!;
    }
    final isLoading = auth.isLoading;
    final email = auth.currentUser?.email ?? '';
    final joinedAt = player?.createdAt;
    final savedName = player?.nickname;
    final nickname = savedName != null && savedName.isNotEmpty
        ? savedName
        : isGuest
        ? 'Guest'
        : 'Player';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.formWidth),
            child: RefreshIndicator(
              onRefresh: _refreshProfile,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  context.spacing.xl,
                  context.spacing.lg,
                  context.spacing.xl,
                  context.spacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 32,
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: const Icon(Icons.person_outline, size: 32),
                      ),
                    ),
                    SizedBox(height: context.spacing.md),
                    Text(
                      nickname,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    SizedBox(height: context.spacing.sm),
                    Center(
                      child: Chip(
                        label: Text(isGuest ? 'Guest' : 'Registered'),
                      ),
                    ),
                    if (totalPoints != null) ...[
                      SizedBox(height: context.spacing.lg),
                      Card(
                        margin: EdgeInsets.zero,
                        color: colors.primaryContainer,
                        child: ListTile(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: context.spacing.lg,
                            vertical: context.spacing.xs,
                          ),
                          leading: Icon(
                            Icons.stars_outlined,
                            color: colors.onPrimaryContainer,
                          ),
                          title: Text(
                            localizations.formatDecimal(totalPoints),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          subtitle: Text(
                            'Total earned points',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (!isGuest && (_pendingPoints ?? 0) > 0)
                      Text(
                        '${localizations.formatDecimal(_pendingPoints!)} points pending sync',
                        textAlign: TextAlign.center,
                      ),
                    if (!isGuest && (email.isNotEmpty || joinedAt != null)) ...[
                      SizedBox(height: context.spacing.md),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            if (email.isNotEmpty)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.email_outlined),
                                title: const Text('Email'),
                                subtitle: Text(email),
                              ),
                            if (email.isNotEmpty && joinedAt != null)
                              const Divider(height: 1),
                            if (joinedAt != null)
                              ListTile(
                                dense: true,
                                leading: const Icon(
                                  Icons.calendar_today_outlined,
                                ),
                                title: const Text('Member since'),
                                subtitle: Text(
                                  localizations.formatShortDate(
                                    joinedAt.toLocal(),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: context.spacing.lg),
                    if (profile.isLoading)
                      const Center(child: CircularProgressIndicator()),
                    if (message != null || _pointsError != null) ...[
                      if (message != null)
                        Text(message, textAlign: TextAlign.center),
                      if (_pointsError != null)
                        Text(_pointsError!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: _refreshProfile,
                        child: const Text('Try again'),
                      ),
                    ],
                    if (isGuest)
                      FilledButton(
                        onPressed: isLoading
                            ? null
                            : () => _openGuestUpgrade(context),
                        child: const Text('Create Account'),
                      )
                    else if (auth.currentUser != null &&
                        player?.isComplete == true)
                      FilledButton(
                        onPressed: isLoading
                            ? null
                            : () => _editProfile(context, nickname, email),
                        child: const Text('Edit Profile'),
                      ),
                    SizedBox(height: context.spacing.md),
                    OutlinedButton(
                      onPressed: isLoading
                          ? null
                          : () => _confirmLogout(context),
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Logging out',
                              ),
                            )
                          : const Text('Logout'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
