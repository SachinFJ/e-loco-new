import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'tsd.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.code);
  final int status;
  final String code;
}

class Account {
  const Account(this.id, this.email, this.name, this.cmsId);

  factory Account.fromJson(Map<String, dynamic> data) => Account(
    data['id'] as String,
    data['email'] as String,
    data['name'] as String,
    data['cmsId'] as String,
  );

  final String id, email, name, cmsId;

  Map<String, String> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'cmsId': cmsId,
  };
}

class Session {
  const Session(this.account, this.token, this.expiresAt);

  factory Session.fromJson(Map<String, dynamic> data) => Session(
    Account.fromJson(data['user'] as Map<String, dynamic>),
    data['token'] as String,
    data['expiresAt'] == null
        ? DateTime.now().add(const Duration(days: 30))
        : DateTime.parse(data['expiresAt'] as String),
  );

  final Account account;
  final String token;
  final DateTime expiresAt;

  bool get expired => !expiresAt.isAfter(DateTime.now());

  Map<String, dynamic> toJson() => {
    'user': account.toJson(),
    'token': token,
    'expiresAt': expiresAt.toIso8601String(),
  };
}

class AppApi {
  static const _configured = String.fromEnvironment('API_BASE_URL');
  final _client = http.Client();

  Uri _uri(String route) {
    final base = _configured.isNotEmpty
        ? _configured
        : (kDebugMode
              ? 'http://127.0.0.1:8100'
            : 'https://locotsd.shikshaksaathi.in');
    final url = Uri.tryParse(base);
    if (url == null ||
        !url.hasAuthority ||
        (!kDebugMode && url.scheme != 'https')) {
      throw const ApiFailure(0, 'api_not_configured');
    }
    return url.resolve(route);
  }

  Future<http.Response> _send(
    String method,
    String route, {
    String? token,
    Map<String, String>? body,
  }) async {
    final request = http.Request(method, _uri(route));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode >= 400) {
      String code = 'network_error';
      try {
        code =
            (jsonDecode(utf8.decode(response.bodyBytes))
                    as Map<String, dynamic>)['error']
                as String;
      } catch (_) {
        // A proxy can return plain text or HTML for connection failures.
      }
      throw ApiFailure(response.statusCode, code);
    }
    return response;
  }

  Map<String, dynamic> _json(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

  Future<Session> signIn(String email, String password) async =>
      Session.fromJson(
        _json(
          await _send(
            'POST',
            '/api/auth/login',
            body: {'email': email, 'password': password},
          ),
        ),
      );

  Future<Account> profile(String token, String name, String cmsId) async =>
      Account.fromJson(
        _json(
              await _send(
                'PATCH',
                '/api/auth/profile',
                token: token,
                body: {'name': name, 'cmsId': cmsId},
              ),
            )['user']
            as Map<String, dynamic>,
      );

  Future<void> logout(String token) =>
      _send('POST', '/api/auth/logout', token: token);

  Future<Map<String, dynamic>?> snapshot(String token, int revision) async {
    final response = await _send(
      'GET',
      '/api/tsd/snapshot?since=$revision',
      token: token,
    );
    return response.statusCode == 304
        ? null
        : compute(_decodeSnapshot, response.bodyBytes);
  }

  Future<Uint8List> media(String token, String id) async =>
      (await _send('GET', '/api/tsd/media/$id', token: token)).bodyBytes;

  static Map<String, dynamic> _decodeSnapshot(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

  void close() => _client.close();
}

class LocalSession {
  static const _storage = FlutterSecureStorage();
  static const _key = 'tsd.session';

  Future<Session?> load() async {
    final data = await _storage.read(key: _key);
    if (data == null) return null;
    try {
      final session = Session.fromJson(
        jsonDecode(data) as Map<String, dynamic>,
      );
      if (!session.expired) return session;
    } on FormatException {
      // Older or invalid persisted data requires a fresh sign-in.
    } on TypeError {
      // The stored account schema is invalid.
    }
    await clear();
    return null;
  }

  Future<void> save(Session session) =>
      _storage.write(key: _key, value: jsonEncode(session));
  Future<void> clear() => _storage.delete(key: _key);
}

class TsdRepository {
  TsdRepository(this.api);

  final AppApi api;
  Future<Database>? _database;
  Future<Database> get _db => _database ??= _open();

  Future<Database> _open() async => openDatabase(
    path.join(await getDatabasesPath(), 'tsd.sqlite'),
    version: 1,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE catalog_meta (id INTEGER PRIMARY KEY, revision INTEGER NOT NULL)',
      );
      await db.execute(
        'CREATE TABLE entries (id TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      await db.execute(
        'CREATE TABLE media (id TEXT PRIMARY KEY, bytes BLOB NOT NULL)',
      );
    },
  );

  Future<({List<TsdEntry> entries, TsdSearch search})> catalog() async {
    final rows = await (await _db).query('entries', columns: ['value']);
    return compute(_decodeEntries, rows);
  }

  static ({List<TsdEntry> entries, TsdSearch search}) _decodeEntries(
    List<Map<String, Object?>> rows,
  ) {
    final entries = rows
        .map(
          (row) => TsdEntry.fromJson(
            jsonDecode(row['value']! as String) as Map<String, dynamic>,
          ),
        )
        .toList(growable: false);
    return (entries: entries, search: TsdSearch(entries));
  }

  Future<Uint8List?> media(String id) async {
    final rows = await (await _db).query(
      'media',
      columns: ['bytes'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['bytes'] as Uint8List;
  }

  Future<bool> sync(String token) async {
    final db = await _db;
    final meta = await db.query(
      'catalog_meta',
      columns: ['revision'],
      limit: 1,
    );
    final revision = meta.isEmpty ? -1 : meta.first['revision']! as int;
    final snapshot = await api.snapshot(token, revision);
    if (snapshot == null) return false;

    final mediaIds = (snapshot['media'] as List<dynamic>).cast<String>();
    final localMedia = (await db.query(
      'media',
      columns: ['id'],
    )).map((row) => row['id']).toSet();
    final missing = mediaIds.where((id) => !localMedia.contains(id)).iterator;
    await Future.wait(
      List.generate(6, (_) async {
        while (missing.moveNext()) {
          final id = missing.current;
          final bytes = await api.media(token, id);
          await db.insert('media', {
            'id': id,
            'bytes': bytes,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }),
    );

    await db.transaction((transaction) async {
      final batch = transaction.batch();
      batch.delete('entries');
      for (final data in snapshot['entries'] as List<dynamic>) {
        final entry = data as Map<String, dynamic>;
        batch.insert('entries', {
          'id': entry['id'],
          'value': jsonEncode(entry),
        });
      }
      final current = mediaIds.toSet();
      for (final oldId in localMedia.difference(current)) {
        batch.delete('media', where: 'id = ?', whereArgs: [oldId]);
      }
      batch.insert('catalog_meta', {
        'id': 1,
        'revision': snapshot['revision'],
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
    return true;
  }

  Future<void> close() async => (await _database)?.close();
}
