import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/question_pack.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pack_list_provider.dart';
import '../../providers/solo_game.dart';
import '../../services/pack_question_source.dart';
import '../../services/pack_repository.dart';
import '../../services/pack_sharing.dart';
import '../../services/sound_service.dart';
import '../solo/solo_game_screen.dart';
import 'pack_editor_screen.dart';
import 'shared_packs_screen.dart';
import '../../theme/app_spacing.dart';

enum _PackAction { edit, share, unshare, delete }

String? signedInUid(BuildContext context) {
  AuthViewModel? auth = Provider.of<AuthViewModel?>(context, listen: false);
  var user = auth?.currentUser;
  return (user == null || user.isAnonymous) ? null : user.uid;
}

/// The account or guest whose packs are shown, or null when signed out.
String? currentUid(BuildContext context) =>
    Provider.of<AuthViewModel?>(context, listen: false)?.currentUser?.uid;

class PackListScreen extends StatelessWidget {
  const PackListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PackListProvider(
        context.read<PackRepository>(),
        sharing: Provider.of<PackSharing?>(context, listen: false),
        uid: signedInUid(context),
        ownerUid: currentUid(context),
      )..load(),
      child: const _PackListView(),
    );
  }
}

class _PackListView extends StatelessWidget {
  const _PackListView();

  Future<void> _openEditor(BuildContext context, QuestionPack? pack) async {
    PackListProvider list = context.read<PackListProvider>();
    bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => PackEditorScreen(
          pack: pack,
          authorUid: signedInUid(context),
          ownerUid: currentUid(context),
        ),
      ),
    );
    if (saved == true) {
      await list.load();
    }
  }

  Future<void> _openSharedPacks(BuildContext context) async {
    PackListProvider list = context.read<PackListProvider>();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (context) => const SharedPacksScreen()),
    );
    await list.load();
  }

  void _play(BuildContext context, QuestionPack pack) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => SoloGame(
            questionSource: PackQuestionSource(pack),
            questionCount: pack.questionCount,
            category: pack.title,
            difficulty: PackQuestionSource.difficultyLabel,
            unsavedMessage:
                'Custom pack games do not count on the leaderboards.',
            sounds: Provider.of<SoundService?>(context, listen: false),
          )..start(),
          child: const SoloGameScreen(),
        ),
      ),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    Future<String> Function() action,
  ) async {
    ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    String message = await action();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(BuildContext context, QuestionPack pack) async {
    PackListProvider list = context.read<PackListProvider>();
    String extra = pack.isShared
        ? ' The shared copy will also be removed for other players.'
        : '';
    bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete pack?'),
        content: Text(
          '"${pack.title}" and its questions will be deleted from this phone.'
          '$extra',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _runAction(context, () => list.deletePack(pack));
    }
  }

  void _onAction(BuildContext context, QuestionPack pack, _PackAction action) {
    PackListProvider list = context.read<PackListProvider>();
    switch (action) {
      case _PackAction.edit:
        _openEditor(context, pack);
      case _PackAction.share:
        _runAction(context, () => list.share(pack));
      case _PackAction.unshare:
        _runAction(context, () => list.unshare(pack));
      case _PackAction.delete:
        _confirmDelete(context, pack);
    }
  }

  @override
  Widget build(BuildContext context) {
    PackListProvider list = context.watch<PackListProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Question Packs'),
        actions: [
          if (list.canBrowse)
            IconButton(
              icon: const Icon(Icons.public),
              tooltip: 'Browse shared packs',
              onPressed: () => _openSharedPacks(context),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, null),
        icon: const Icon(Icons.add),
        label: const Text('New pack'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: _buildBody(context, list),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PackListProvider list) {
    TextTheme textTheme = Theme.of(context).textTheme;

    if (list.isLoading && list.packs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (list.error != null && list.packs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(list.error!, textAlign: TextAlign.center),
            SizedBox(height: context.spacing.md),
            OutlinedButton(
              onPressed: list.load,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (list.packs.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(context.spacing.xl),
          child: Text(
            'You have no question packs yet.\n'
            'Tap "New pack" to write your own quiz, or browse packs '
            'shared by other players.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: list.load,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          context.spacing.lg,
          context.spacing.lg,
          context.spacing.lg,
          context.spacing.xxl * 3,
        ),
        itemCount: list.packs.length,
        itemBuilder: (context, index) {
          QuestionPack pack = list.packs[index];
          return Card(
            child: ListTile(
              leading: Icon(
                pack.isDownloaded ? Icons.download_done : Icons.quiz_outlined,
              ),
              title: Text(pack.title),
              subtitle: Text(packSubtitle(pack)),
              isThreeLine: pack.description != null,
              onTap: pack.canEdit
                  ? () => _openEditor(context, pack)
                  : () => _play(context, pack),
              trailing: list.isBusy(pack)
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.play_arrow),
                          tooltip: 'Play',
                          onPressed: () => _play(context, pack),
                        ),
                        _buildMenu(context, pack),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMenu(BuildContext context, QuestionPack pack) {
    return PopupMenuButton<_PackAction>(
      tooltip: 'Pack options',
      onSelected: (action) => _onAction(context, pack, action),
      itemBuilder: (context) => [
        if (pack.canEdit)
          const PopupMenuItem(value: _PackAction.edit, child: Text('Edit')),
        if (pack.canEdit)
          PopupMenuItem(
            value: _PackAction.share,
            child: Text(pack.isShared ? 'Update shared copy' : 'Share'),
          ),
        if (pack.canEdit && pack.isShared)
          const PopupMenuItem(
            value: _PackAction.unshare,
            child: Text('Stop sharing'),
          ),
        const PopupMenuItem(value: _PackAction.delete, child: Text('Delete')),
      ],
    );
  }
}

String packSubtitle(QuestionPack pack) {
  String count = pack.questionCount == 1
      ? '1 question'
      : '${pack.questionCount} questions';
  List<String> parts = [count];
  if (pack.isDownloaded) {
    parts.add('by ${pack.authorNickname ?? 'another player'}');
  }
  if (pack.isShared && !pack.isDownloaded) {
    parts.add('shared');
  }
  String? description = pack.description;
  String details = parts.join(' · ');
  return description == null ? details : '$details\n$description';
}
