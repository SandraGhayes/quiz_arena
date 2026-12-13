import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_shared_pack_store.dart';
import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PackRepository repository;
  late FakeSharedPackStore store;
  late PackSharing sharing;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
    store = FakeSharedPackStore();
    sharing = PackSharing(
      packs: repository,
      store: store,
      nicknameOf: (uid) async => uid == 'me' ? 'Ahmed' : null,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<QuestionPack> createMyPack({String? authorUid}) {
    return repository.createPack(
      title: 'Flutter Basics',
      authorUid: authorUid,
      questions: [makePackQuestion('What is Flutter?')],
    );
  }

  group('sharing', () {
    test('uploads the pack and marks it shared on the phone', () async {
      QuestionPack pack = await createMyPack(authorUid: 'me');

      QuestionPack shared = await sharing.share(pack, uid: 'me');

      expect(shared.isShared, isTrue);
      expect(store.remote[pack.id]!.authorNickname, 'Ahmed');
      QuestionPack local = (await repository.getPack(pack.id))!;
      expect(local.isShared, isTrue);
      expect(local.authorNickname, 'Ahmed');
    });

    test('a pack made as a guest gets the sharing user as author', () async {
      QuestionPack pack = await createMyPack();

      await sharing.share(pack, uid: 'me');

      expect(store.remote[pack.id]!.authorUid, 'me');
      expect((await repository.getPack(pack.id))!.authorUid, 'me');
    });

    test('only the author can share a pack', () async {
      QuestionPack pack = await createMyPack(authorUid: 'someone-else');

      await expectLater(
        sharing.share(pack, uid: 'me'),
        throwsA(isA<PackSharingException>()),
      );
      expect(store.remote, isEmpty);
    });

    test('a downloaded pack cannot be shared', () async {
      QuestionPack downloaded = await sharing.download(makeSharedPack('p1'));

      await expectLater(
        sharing.share(downloaded, uid: 'me'),
        throwsA(isA<PackSharingException>()),
      );
    });

    test('a failed upload leaves the pack not shared', () async {
      QuestionPack pack = await createMyPack(authorUid: 'me');
      store.offline = true;

      await expectLater(sharing.share(pack, uid: 'me'), throwsException);

      expect((await repository.getPack(pack.id))!.isShared, isFalse);
    });
  });

  group('stop sharing', () {
    test('removes the online copy and the shared mark', () async {
      QuestionPack pack = await createMyPack(authorUid: 'me');
      QuestionPack shared = await sharing.share(pack, uid: 'me');

      QuestionPack local = await sharing.unshare(shared, uid: 'me');

      expect(local.isShared, isFalse);
      expect(store.remote, isEmpty);
      expect((await repository.getPack(pack.id))!.isShared, isFalse);
    });

    test('only the author can stop sharing', () async {
      QuestionPack pack = await createMyPack(authorUid: 'me');
      QuestionPack shared = await sharing.share(pack, uid: 'me');

      await expectLater(
        sharing.unshare(shared, uid: 'someone-else'),
        throwsA(isA<PackSharingException>()),
      );
      expect(store.remote, hasLength(1));
    });
  });

  group('browsing and downloading', () {
    test('lists other players packs but not my own or invalid ones', () async {
      store.remote['mine'] = makeSharedPack('mine', authorUid: 'me');
      store.remote['theirs'] = makeSharedPack('theirs');
      store.remote['broken'] = makeSharedPack('broken', questions: []);

      List<QuestionPack> packs = await sharing.browse(uid: 'me');

      expect(packs.map((p) => p.id), ['theirs']);
    });

    test('a downloaded pack is saved on the phone and cannot be edited',
        () async {
      await sharing.download(makeSharedPack('p1'));

      QuestionPack local = (await repository.getPack('p1'))!;
      expect(local.isDownloaded, isTrue);
      expect(local.isShared, isFalse);
      expect(local.canEdit, isFalse);
      expect(local.authorNickname, 'Sara');
      expect(local.questionCount, 1);
    });

    test('downloading again replaces the old copy', () async {
      await sharing.download(makeSharedPack('p1'));

      await sharing.download(
        makeSharedPack(
          'p1',
          title: 'World Capitals 2',
          questions: [makePackQuestion('A'), makePackQuestion('B')],
        ),
      );

      QuestionPack local = (await repository.getPack('p1'))!;
      expect(local.title, 'World Capitals 2');
      expect(local.questionCount, 2);
      expect(await repository.listPacks(), hasLength(1));
    });

    test('a download never overwrites my own pack', () async {
      QuestionPack mine = await createMyPack(authorUid: 'me');

      await expectLater(
        sharing.download(makeSharedPack(mine.id)),
        throwsStateError,
      );
      expect((await repository.getPack(mine.id))!.isDownloaded, isFalse);
    });
  });
}
