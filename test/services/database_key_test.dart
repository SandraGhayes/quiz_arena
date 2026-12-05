import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/database_key.dart';

class FakeSecretStore implements SecretStore {
  final Map<String, String> values = {};
  int writes = 0;
  int failuresLeft = 0;

  @override
  Future<String?> read(String key) async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw Exception('Secure storage is not available');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writes++;
    values[key] = value;
  }
}

void main() {
  late FakeSecretStore store;

  setUp(() {
    store = FakeSecretStore();
  });

  test('creates and saves a key on first use', () async {
    String key = await DatabaseKey(store).value;

    expect(key, isNotEmpty);
    expect(store.values[DatabaseKey.storageKey], key);
    expect(store.writes, 1);
  });

  test('returns the same key every time without saving again', () async {
    DatabaseKey databaseKey = DatabaseKey(store);

    String first = await databaseKey.value;
    String second = await databaseKey.value;

    expect(second, first);
    expect(store.writes, 1);
  });

  test('uses the saved key after the app restarts', () async {
    String beforeRestart = await DatabaseKey(store).value;

    String afterRestart = await DatabaseKey(store).value;

    expect(afterRestart, beforeRestart);
    expect(store.writes, 1);
  });

  test('generates random 32 byte keys', () {
    String first = DatabaseKey.generate();
    String second = DatabaseKey.generate();

    expect(base64Url.decode(first), hasLength(DatabaseKey.lengthInBytes));
    expect(second, isNot(first));
  });

  test('tries again after a storage error', () async {
    store.failuresLeft = 1;
    DatabaseKey databaseKey = DatabaseKey(store);

    await expectLater(databaseKey.value, throwsException);
    String key = await databaseKey.value;

    expect(key, isNotEmpty);
  });
}
