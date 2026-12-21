import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/question_pack.dart';
import '../../providers/shared_packs_provider.dart';
import '../../services/pack_repository.dart';
import '../../services/pack_sharing.dart';
import 'pack_list_screen.dart';
import '../../theme/app_spacing.dart';

class SharedPacksScreen extends StatelessWidget {
  const SharedPacksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SharedPacksProvider(
        context.read<PackSharing>(),
        context.read<PackRepository>(),
        uid: signedInUid(context),
        ownerUid: currentUid(context),
      )..load(),
      child: const _SharedPacksView(),
    );
  }
}

class _SharedPacksView extends StatelessWidget {
  const _SharedPacksView();

  String _subtitle(QuestionPack pack) {
    String count = pack.questionCount == 1
        ? '1 question'
        : '${pack.questionCount} questions';
    String author = pack.authorNickname ?? 'another player';
    String details = '$count · by $author';
    String? description = pack.description;
    return description == null ? details : '$details\n$description';
  }

  Future<void> _download(BuildContext context, QuestionPack pack) async {
    SharedPacksProvider shared = context.read<SharedPacksProvider>();
    ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    String message = await shared.download(pack);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    SharedPacksProvider shared = context.watch<SharedPacksProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Shared Packs')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: _buildBody(context, shared),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, SharedPacksProvider shared) {
    TextTheme textTheme = Theme.of(context).textTheme;

    if (shared.isLoading && shared.packs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (shared.error != null && shared.packs.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(context.spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(shared.error!, textAlign: TextAlign.center),
              SizedBox(height: context.spacing.md),
              OutlinedButton(
                onPressed: shared.load,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    if (shared.packs.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(context.spacing.xl),
          child: Text(
            'No other players have shared packs yet.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: shared.load,
      child: ListView.builder(
        padding: EdgeInsets.all(context.spacing.lg),
        itemCount: shared.packs.length,
        itemBuilder: (context, index) {
          QuestionPack pack = shared.packs[index];
          bool downloaded = shared.isDownloaded(pack);
          return Card(
            child: ListTile(
              leading: const Icon(Icons.public),
              title: Text(pack.title),
              subtitle: Text(_subtitle(pack)),
              isThreeLine: pack.description != null,
              trailing: shared.isBusy(pack)
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : FilledButton.tonal(
                      // The theme makes buttons full width, which a list
                      // tile has no room for.
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: () => _download(context, pack),
                      child: Text(downloaded ? 'Update' : 'Download'),
                    ),
            ),
          );
        },
      ),
    );
  }
}
