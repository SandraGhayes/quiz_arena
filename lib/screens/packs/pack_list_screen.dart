import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/question_pack.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pack_list_provider.dart';
import '../../services/pack_repository.dart';
import 'pack_editor_screen.dart';

enum _PackAction { edit, delete }

class PackListScreen extends StatelessWidget {
  const PackListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          PackListProvider(context.read<PackRepository>())..load(),
      child: const _PackListView(),
    );
  }
}

class _PackListView extends StatelessWidget {
  const _PackListView();

  Future<void> _openEditor(BuildContext context, QuestionPack? pack) async {
    PackListProvider list = context.read<PackListProvider>();
    AuthViewModel? auth = Provider.of<AuthViewModel?>(context, listen: false);
    var user = auth?.currentUser;
    String? authorUid = (user == null || user.isAnonymous) ? null : user.uid;

    bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => PackEditorScreen(pack: pack, authorUid: authorUid),
      ),
    );
    if (saved == true) {
      await list.load();
    }
  }

  Future<void> _confirmDelete(BuildContext context, QuestionPack pack) async {
    PackListProvider list = context.read<PackListProvider>();
    ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete pack?'),
        content: Text(
          '"${pack.title}" and its questions will be deleted from this phone.',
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
    if (confirmed != true) {
      return;
    }
    bool deleted = await list.deletePack(pack.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          deleted ? 'Deleted "${pack.title}".' : 'Could not delete the pack.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    PackListProvider list = context.watch<PackListProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Question Packs')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, null),
        icon: const Icon(Icons.add),
        label: const Text('New pack'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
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
            const SizedBox(height: 12),
            OutlinedButton(onPressed: list.load, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (list.packs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'You have no question packs yet.\n'
            'Tap "New pack" to write your own quiz.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: list.load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: list.packs.length,
        itemBuilder: (context, index) {
          QuestionPack pack = list.packs[index];
          return Card(
            child: ListTile(
              leading: Icon(
                pack.isDownloaded ? Icons.download_done : Icons.quiz_outlined,
              ),
              title: Text(pack.title),
              subtitle: Text(_subtitle(pack)),
              onTap: pack.canEdit ? () => _openEditor(context, pack) : null,
              trailing: PopupMenuButton<_PackAction>(
                tooltip: 'Pack options',
                onSelected: (action) {
                  if (action == _PackAction.edit) {
                    _openEditor(context, pack);
                  } else {
                    _confirmDelete(context, pack);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _PackAction.edit,
                    enabled: pack.canEdit,
                    child: const Text('Edit'),
                  ),
                  const PopupMenuItem(
                    value: _PackAction.delete,
                    child: Text('Delete'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _subtitle(QuestionPack pack) {
    String count = pack.questionCount == 1
        ? '1 question'
        : '${pack.questionCount} questions';
    List<String> parts = [count];
    if (pack.isDownloaded) {
      String author = pack.authorNickname ?? 'another player';
      parts.add('by $author');
    }
    if (pack.isShared) {
      parts.add('shared');
    }
    String? description = pack.description;
    String details = parts.join(' · ');
    return description == null ? details : '$details\n$description';
  }
}
