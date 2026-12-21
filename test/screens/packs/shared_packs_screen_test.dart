import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/screens/packs/shared_packs_screen.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/fake_shared_pack_store.dart';
import '../../helpers/pack_test_data.dart';

/// Lists nothing on the phone, so no database is needed.
class _EmptyRepository extends PackRepository {
  _EmptyRepository() : super(() => throw UnimplementedError());

  @override
  Future<List<Never>> listPacks({String? ownerUid}) async => const [];
}

void main() {
  testWidgets('a shared pack is shown with its Download button', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _EmptyRepository();
    final store = FakeSharedPackStore();
    await store.upload(
      makePack(
        title: 'From a friend',
      ).sharedBy(uid: 'friend', nickname: 'sara'),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<PackRepository>.value(value: repository),
          Provider<PackSharing>.value(
            value: PackSharing(
              packs: repository,
              store: store,
              nicknameOf: (uid) async => null,
            ),
          ),
        ],
        // The real theme: it decides how wide the buttons are.
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SharedPacksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('From a friend'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
  });
}
