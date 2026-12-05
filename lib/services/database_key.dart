import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class SecretStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class SecureSecretStore implements SecretStore {
  final FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) {
    return _storage.write(key: key, value: value);
  }
}

class DatabaseKey {
  static const String storageKey = 'local_database_key';
  static const int lengthInBytes = 32;

  final SecretStore _store;
  Future<String>? _key;

  DatabaseKey(this._store);

  Future<String> get value {
    return _key ??= _loadOrCreate();
  }

  Future<String> _loadOrCreate() async {
    try {
      String? saved = await _store.read(storageKey);
      if (saved != null && saved.isNotEmpty) {
        return saved;
      }
      String created = generate();
      await _store.write(storageKey, created);
      return created;
    } catch (e) {
      _key = null;
      rethrow;
    }
  }

  static String generate() {
    Random random = Random.secure();
    List<int> bytes = List<int>.generate(
      lengthInBytes,
      (_) => random.nextInt(256),
    );
    return base64Url.encode(bytes);
  }
}
